class_name NetClient
extends NetSession
## The client's side of an online run (netcode spike S2, docs/milestones/netcode-spike.md): it
## plays the host's run as a live replay (`Frames.play_live`, fed by its `feed`) and sends its
## own seats' frames to the host.
##
## - **Before the run:** whoever holds the session calls `pump` each physics step. It pings the
##   host, and when the host's header arrives it starts the live replay (`started`), unless the
##   frames service refuses it (another build, other content): then the link closes and
##   `problem` says why. (Which seats are this machine's is the host's lobby's to say, not the
##   header's: a run joined a while in seated it later.) From then on the frames service
##   calls the feed.
## - **Every physics step** (the feed): the ticks that arrived are added to the replay, each
##   checked by the replay's decoder, and each of this machine's seats' frames is sent (a FRAME
##   each, all for one host tick) for the host's tick `tick + delay`, `tick` being the next this
##   machine plays. The host gone, the feed is `closed` and the replay ends once played out.
## - **The input delay `delay`** (`D`, in ticks) is `NetDelay`'s: given, and then never moved,
##   or following the ping through the run. This tells it each ping answered and each frame
##   sent. A frame is never for an earlier host tick than the one before it (the host refuses
##   that): while the delay falls and this machine waits for ticks, its frames keep the last's.
## - **`after_tick`**, called after every tick has stepped, hashes the tick's part of the state
##   and sends each whole check to the host, which compares and says when one failed
##   (`NetSession`: `parted_tick`).
##
## - **Seats** (online lobby L2, docs/milestones/online-lobby.md): with an input layer given,
##   the host gives this machine's players their seats. `seat_devices` takes over the layer's
##   joining (`join_asker`): a device that would join is given the lowest of this machine's
##   player numbers and asked for (SEAT_ASK); the host's LOBBY says which seat each player
##   holds, and the device is seated there (`join_as`) as soon as the seat is free here (while
##   this machine still catches up, somebody who left since may sit on it). A seat is this
##   machine's (the feed's `local_seats`) while its device sits on it. A player who leaves (the
##   device's LEAVE, in its frame) is taken off by the host, whose next LOBBY frees the number.
##   With no input layer (Host and Join by code's tests, the measured grid) the seats it is made
##   with are its own, as the host's lobby then says too.
## - **The host's run begun anew** (a party back in its hub): a second header is the next
##   recording's. It and the ticks that follow are kept until this machine has played the one
##   before to its end (its game then asked for the same start, between the same two ticks);
##   then the next is played (`Frames.play_live` again) and the host is told (RUN), so what was
##   sent before is known to be of the recording before.
## - **A run under way** (docs/milestones/online-runs.md, step 4): the host first says where its recording stood and
##   sends the state it had there (`NetArrival`), then the header and the ticks since. It is read a slice a step, takes
##   the place of the run this machine starts (`Frames.play_from`), and the ticks since are caught up on.
## - **It is there** (`is_here`) once it has caught up, or its run began at its first tick: only then are its players
##   asked for, so no wizard of its stands in a fight with nobody at it. `is_coming_in` until one of them is seated.
## - **Catching up** on a run joined a while in: while more than FAR ticks wait, each step runs
##   as many as fit the time a step has (`pace`), not the usual three.
##
## What the host sends is untrusted: only a host's kinds are taken (one header, the ticks in
## order), at most MAX_READ messages a step, and anything else closes the link.
##
##     var client := NetClient.new(Frames, link, Tick.state_areas)
##     ...  # each physics step until client.started: client.pump()
##     ...  # after every tick: client.after_tick()

## The most messages read in one physics step (a client that fell behind takes ten seconds of
## ticks a step).
const MAX_READ: int = 600
## A ping every this many physics steps.
const PING_EVERY: int = 30
## The input delay when none is given and no ping came back in time, and the most it is set to.
const DEFAULT_DELAY: int = NetDelay.DEFAULT
const MAX_DELAY: int = NetDelay.MOST
## A ping that takes longer is not counted.
const MAX_RTT_MS: int = 10000
## No tick of the host's for this long in a run: it stands (it lays a run's rooms) and answers no ping, so one that
## waited for it says nothing of the link and is not counted.
const STANDS_MS: int = 500
## More ticks than this waiting: this machine catches up (it joined a run a while in).
const FAR: int = 120
## A machine that comes into a run is there, and its players are asked for, once it is no more ticks behind than this;
## one that is within FAR and does not get this near in NEAR_MS is let in all the same.
const NEAR: int = 20
const NEAR_MS: int = 4000
## Catching up: the ticks a step starts with, the most it runs, and the time a step's ticks may
## take (microseconds) before fewer are run, or more.
const BURST_START: int = 8
const BURST_MOST: int = 480
const BURST_USEC: int = 9000
## The same while its loading screen is down over the run it comes into: only its bar moves.
const COMING_USEC: int = 40000
## The time a step may take to read the state of the run joined.
const READ_USEC: int = 12000
## A machine that has not caught up on the run it joined after this long is too slow for it, and lets it go.
const HERE_MS: int = 60000
## Unless it still gains on the run: as many ticks fewer to go as LEAST_GAIN every GAIN_MS, and for LATEST_MS at most.
const GAIN_MS: int = 10000
const LEAST_GAIN: int = 60
const LATEST_MS: int = 180000
## The most recordings of the host's that wait to be played (it began its run anew while this
## machine was still behind).
const MAX_NEXTS: int = 4

const InputManagerScript := preload("res://core/input/input_manager.gd")
const _NO_DEVICE: int = InputManagerScript.NO_DEVICE


## The live replay's feed: the session itself, held weakly (the frames service holds the feed,
## the session holds the frames service).
class Feed:
	extends LiveFeed
	var client: WeakRef = null

	func pump() -> void:
		var session: NetClient = client.get_ref() as NetClient if client != null else null
		if session != null:
			session.pump()

	func send(tick: int, frame: InputFrame) -> void:
		var session: NetClient = client.get_ref() as NetClient if client != null else null
		if session != null:
			session.send_frame(tick, frame)

	func ticks_to_run(ahead: int) -> int:
		var run: int = super(ahead)
		var session: NetClient = client.get_ref() as NetClient if client != null else null
		if session != null:
			run = session.pace(ahead, run)
			session.stats.most_ahead = maxi(session.stats.most_ahead, ahead)
			session.stats.ticks_run += run
		return run


## One of this machine's players: a device the host is asked to seat.
class Player:
	extends RefCounted
	var device: int = 0
	## The seat the host gave (-1: none yet), and whether the device was seated on it here.
	var seat: int = -1
	var sat: bool = false
	## Its device left while the host moved it to another seat: it only has to leave that one too.
	var left: bool = false
	## Which ask it was (0 to 255, then round again).
	var asked: int = 0
	## The spot of the host's start screen it stands on (-1: none), its device on that seat meanwhile.
	var spot: int = -1
	## Whether the party started with it: its seat is kept for it, somebody of the replay's sits there until it is here.
	var kept: bool = false


## The live replay's feed: its pacing (`cushion`), and `closed` once the host is gone.
var feed: Feed
## Catching up: the time a step's ticks may take, in microseconds (a test's own; BURST_USEC).
var burst_usec: int = BURST_USEC
## This machine's seats (a bit each): the ones it was made with, or those its devices sit on by
## the host's word.
var seats: int:
	get:
		return feed.local_seats
## The input layer whose devices the host seats (null: the one seat it was made with is its own).
var input: InputManagerScript = null
## The input delay in ticks; below 0 until it is worked out from the ping.
var delay: int:
	get:
		return _delay.ticks
## True once the host's header was taken and the live replay started.
var started: bool = false
## Puts a state read (`Snapshot`) in the place of this game's run, and returns the problems.
var restorer: Callable = Callable()
## Whether this machine's game was begun for a run whose state then would not take its place.
var left_over: bool = false
## Called as the run joined is about to take the place of what this machine plays (invalid: nothing is to be done).
var make_way: Callable = Callable()
## The proof of this machine's number at this host from before (`NetReturn.proof`; 0: it was never here), said first of all.
var again: int = 0
var _proved: bool = false
## How it comes back when the link is lost, as the host said last: its number, a room's code ("": it said none).
var back_key: int = 0
var back_code: String = ""
## Whether the host left by choice.
var host_left: bool = false
## The host's start screen as last told (null: none was), and whether that came since whoever holds the session looked.
var party: PartyTold = null
var party_changed: bool = false
var _content: int = 0
## Whether the host's word came since it was last asked for (`told_to_wait`).
var _told: bool = false
## The time reading the state may take of a step.
var read_usec: int = READ_USEC

## The state of the run joined, on its way in or being read (null: none, or done), and the run it is of.
var _arrival: NetArrival = null
var _arriving: Replay = null
## Whether this machine is there, how far it came at the last look, and when its run started.
var _here: bool = false
var _came: float = 0.0
var _began_at: float = 0.0
## How many ticks it had to go when last looked at for its gain, and when that was.
var _behind_then: int = 0
## How many ticks the host's recording had as its header was sent: they come after it, and until then it is behind by
## them all the same.
var _host_had: int = 0
## A ping sent as its run began here was answered: whatever the host had sent by then, while this machine loaded and
## read nothing, came before the answer (a link keeps the order), so it knows how far behind it is.
var _knows_behind: bool = false
var _asked_at: int = 0
## When it came within FAR (-1: it is not).
var _within_at: float = -1.0
var _behind_at: float = 0.0
## Whether one of its players has sat in the run, or none of them could.
var _was_in: bool = false
## Whether it came into a run under way.
var _from_state: bool = false
## Physics steps pumped, and when `stay_heard` last sent a ping.
var _pumps: int = 0
var _pinged_at: float = 0.0
## By seat, the presses made while the host stood, not sent yet.
var _kept_presses: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By player's number, the device that had it last.
var _last_device: PackedInt32Array = PackedInt32Array([_NO_DEVICE, _NO_DEVICE, _NO_DEVICE, _NO_DEVICE])
## When the host's newest tick came, and until when it last stood (STANDS_MS).
var _ticked_at: float = -1.0
var _stood_until: float = -1.0
## The replay's next tick when the last frame was sent (-1: none sent).
var _sent_at: int = -1
## The host's tick the last frame was sent for (they never go back).
var _last_for: int = 0
var _delay: NetDelay
## One probe a seat this machine has played (null for the others).
var _presses: Array[NetPressProbe] = [null, null, null, null]
## The physics step the frames' tick was last worked out in (once a step, for all its seats).
var _framed_at: int = -1
## This machine's players, by their number (0 to 3; null: no such player).
var _players: Array[Player] = [null, null, null, null]
## The asks sent (0 to 255, then round again).
var _asks: int = 0
## The host's recordings that follow the one played, in order (the run began anew): each is
## played once the one before is played out. And the headers taken.
var _nexts: Array[Replay] = []
## As `_host_had`, for each of them.
var _nexts_had: PackedInt32Array = PackedInt32Array()
var _headers: int = 0
## Catching up: the ticks a step runs now (0: not catching up), when its ticks began, and how
## many of them are still to step.
var _burst: int = 0
var _burst_began: int = 0
var _burst_left: int = 0
var _burst_took: int = 0


## `on_seats`: this machine's seats, a bit each (seat 0 is the host's: never one of them), when
## no input layer is given. `input_layer`: the layer whose devices the host seats (see the top);
## with it `on_seats` is not used.
func _init(frames_service: FramesScript, over: NetLink, state_areas: Callable = Callable(), on_seats: int = 1 << NetHost.SEAT, cushion: int = 2, input_delay: int = -1, input_layer: InputManagerScript = null) -> void:
	super(frames_service, over, state_areas)
	max_read = MAX_READ
	input = input_layer
	_delay = NetDelay.new(input_delay, cushion)
	feed = Feed.new(on_seats & 0x0e if input == null else 0, cushion)
	feed.client = weakref(self)


## Take over the seating of this machine's devices (see the top): every device that sits on a
## seat (a bot's virtual one too) leaves it and is asked for, as is every real one that joins
## from now on; with none, the keyboard is asked for (a menu may be worked with the mouse by nobody who has joined). Call it
## once the link is open, in a menu (nobody plays yet).
func seat_devices() -> void:
	if input == null or input.join_asker.is_valid():
		return
	var seated: Array[int] = []
	for player in InputManagerScript.MAX_PLAYERS:
		var device: int = input.device_of(player)
		if device != _NO_DEVICE:
			seated.append(device)
			input.leave(player)
	input.join_asker = ask
	input.device_replaced.connect(_on_device_replaced)
	if seated.is_empty():
		seated.append(InputManagerScript.KEYBOARD)
	for device in seated:
		ask(device)


## Give the seating back to the input layer: whoever holds the session calls it when the session
## is over (its run ended, the link was refused, it was given up). Its devices stay where they
## sit. With `rejoin` (no run came of it), those this session took off their seats, or asked
## for, join again as they would by themselves.
func release_devices(rejoin: bool = false) -> void:
	if input == null or input.join_asker != Callable(self, &"ask"):
		return
	input.join_asker = Callable()
	input.device_replaced.disconnect(_on_device_replaced)
	if not rejoin:
		return
	for player in _players:
		# The host's spots were never this machine's seats.
		if player != null and player.spot >= 0 and input.device_of(player.spot) == player.device:
			input.leave(player.spot)
	for player in _players:
		if player == null or input.player_of(player.device) != InputManagerScript.NO_PLAYER:
			continue
		if InputManagerScript.is_virtual(player.device):
			input.add_virtual_device(player.device - InputManagerScript.VIRTUAL_BASE)
		else:
			input.join(player.device)


## The devices this machine's players had, by their number: another session with the same host numbers them so again.
func devices() -> PackedInt32Array:
	return _last_device.duplicate()


func number_as(had: PackedInt32Array) -> void:
	_last_device = had.duplicate()


## The device `device` wants to play: it becomes one of this machine's players and the host is
## asked for a seat. Nothing happens for one that asks or plays already, or with four players.
func ask(device: int) -> void:
	for number in _players.size():
		if _players[number] != null and _players[number].device == device:
			if _is_choosing() and _players[number].spot < 0:
				# The spots were full as it asked: once more.
				_say_ask(number)
			return
	var free: int = _number_for(device)
	if free < 0:
		return
	_last_device[free] = device
	var player := Player.new()
	player.device = device
	_asks = (_asks + 1) & 0xff
	player.asked = _asks
	_players[free] = player
	_say_ask(free)


## A player whose gamepad was unplugged plays on with another device: the player is that device's from here.
func _on_device_replaced(was: int, now: int) -> void:
	for number in _players.size():
		if _players[number] != null and _players[number].device == was:
			_players[number].device = now
			_last_device[number] = now


## The number a player on `device` gets: the one it had last, as the host knows a player's last seat by it
## (`NetGuest`), else one nobody has had, else the lowest free; -1 with four players.
func _number_for(device: int) -> int:
	for wanted: int in [device, _NO_DEVICE]:
		for number in _players.size():
			if _players[number] == null and _last_device[number] == wanted:
				return number
	return _players.find(null)


## The ask of this machine's player `number` goes out. With the host gone it reaches nobody; the player is still
## this session's to give back.
func _say_ask(number: int) -> void:
	if problem != "" or not link.is_open():
		return
	if _is_choosing():
		_send(NetMessage.of_party_act(number, PartyTold.Act.JOIN))
	elif _here:
		# Until this machine is there it asks for nobody (`_look_here` does then).
		_send(NetMessage.of_seat_ask(number))


## Whether the host's party still chooses on its start screen, this machine's players with it.
func _is_choosing() -> bool:
	return party != null and not party.starting and not started and _arrival == null


## The player of this machine on spot `spot` of the host's start screen does `what` (`PartyTold.Act`), with wizard `wizard`.
func act_on(spot: int, what: int, wizard: int) -> void:
	if _is_choosing() and spot >= 0 and spot < PartyTold.SPOTS and party.holders[spot] != NetMessage.NOBODY and problem == "" and link.is_open():
		_send(NetMessage.of_party_act(party.holders[spot], what, wizard))


## The host's start screen came.
func _take_party(bytes: PackedByteArray) -> String:
	var told := PartyTold.new()
	if _content == 0:
		_content = Replay.content_of(frames.registry)
	var why: String = told.decode(bytes, Replay.build_of(), _content)
	if why != "":
		return why
	if not told.is_of(Replay.build_of(), _content):
		var other: String = "the host's game is not this one's (its build is %s)" % told.build
		_refuse(other, OnlineWhy.OTHER_BUILD)
		return other
	var first: bool = party == null
	party = told
	party_changed = true
	_told = true
	_stand_on_spots()
	if first and input != null:
		for number in _players.size():
			if _players[number] != null:
				_say_ask(number)
	return ""


## This machine's devices sit on the seats their players' spots are, while they choose; as the party starts they leave
## them, and their seats are kept.
func _stand_on_spots() -> void:
	if input == null:
		return
	# Who is off its spot first: another of this machine's may stand there now.
	for number in _players.size():
		var player: Player = _players[number]
		if player == null:
			continue
		var spot: int = party.holders.find(number)
		player.kept = party.starting and spot >= 0
		if player.spot < 0 or (spot == player.spot and not party.starting):
			continue
		if input.device_of(player.spot) == player.device:
			input.leave(player.spot)
		player.spot = -1
		if not party.starting:
			# It went back: it may press to join again.
			_players[number] = null
	for number in _players.size():
		var player: Player = _players[number]
		var spot: int = party.holders.find(number)
		if player == null or spot < 0 or player.spot == spot or party.starting:
			continue
		if InputManagerScript.is_virtual(player.device):
			# A bot's: its virtual device is the seat's own.
			input.add_virtual_device(spot)
			player.device = InputManagerScript.virtual_device_id(spot)
		else:
			input.join_as(player.device, spot)
		player.spot = spot


## How many ticks this step, with `ahead` there and `usual` what the feed would run: `usual`,
## but while this machine is far behind (it joined a run a while in) as many as fit a step's
## time, found by doubling while the last step's ticks were done early and halving when late, and never fewer than
## `usual`: at the host's own speed it would stay as far behind for good.
func pace(ahead: int, usual: int) -> int:
	if ahead <= FAR:
		_burst = 0
		return usual
	var usec: int = maxi(burst_usec, COMING_USEC) if _from_state and not _here else burst_usec
	if _burst == 0:
		_burst = BURST_START
	elif _burst_left > 0:
		pass  # The last step's ticks did not all run (the game stood): as before.
	elif _burst_took < usec:
		_burst = mini(_burst * 2, BURST_MOST)
	elif _burst_took > usec * 2:
		_burst = maxi(_burst / 2, 1)
	var run: int = mini(maxi(_burst, usual), ahead - feed.cushion)
	_burst_left = run
	_burst_began = Time.get_ticks_usec()
	return run


## True while this machine catches up on a run it joined a while in.
func is_catching_up() -> bool:
	return _burst > 0


## True while the host's run plays here.
func is_playing() -> bool:
	return started and frames.is_live()


## Whether this machine has caught up on the run it joined.
func is_here() -> bool:
	return _here


## Whether it was in the run: one of its players has sat there, or there was no seat for any and it looks on.
func was_in() -> bool:
	return _was_in


## Whether this machine is on its way into a run under way: from the first word of its state until one of its players is
## seated there (or none can be).
func is_coming_in() -> bool:
	if problem != "" or not link.is_open():
		return false
	if _arrival != null or (party != null and party.starting and not started):
		return true
	if not _from_state or not is_playing():
		return false
	if not _here:
		return true
	for player in _players:
		if player != null and player.sat:
			return false
	return _players.any(func(player: Player) -> bool: return player != null)


## Whether the host said since the last look that it is there, though no run has come: its party still chooses.
func told_to_wait() -> bool:
	var was: bool = _told
	_told = false
	return was


## How far it has come (0 to 1).
func come_in_share() -> float:
	if _arrival != null:
		return _arrival.share() * 0.8
	_came = maxf(_came, 0.8)
	if not _here and _knows_behind and is_playing():
		var left: float = float(behind()) / float(maxi(behind() + frames.play_tick() - replay.first, 1))
		_came = maxf(_came, 0.8 + 0.2 * (1.0 - left))
	return _came if not _here else 1.0


## The state that came in is read a slice; read whole, it takes its place and the run goes on from there.
func _step_arrival() -> void:
	if _arriving == null or problem != "" or not _arrival.read(areas.call(), read_usec):
		return
	var from: NetArrival = _arrival
	var run: Replay = _arriving
	_arrival = null
	_arriving = null
	var why: String = from.problem
	if why == "":
		if make_way.is_valid():
			make_way.call()
		feed.replay = run
		why = frames.play_from(feed, from.point, func() -> PackedStringArray: return restorer.call(from.snapshot, from.point.tick))
	if why != "":
		left_over = feed.replay != null
		_refuse("the state of the host's run: %s" % why, OnlineWhy.NOT_LET_IN)
		return
	started = true
	_begun()


## The host's run plays here from now on.
func _begun() -> void:
	_headers = 1
	_began_at = _now_ms()
	_behind_then = behind()
	_behind_at = _began_at
	_asked_at = _now()
	_send(NetMessage.of_ping(_asked_at))
	_delay.start()
	_count_delay()
	_host_ticks()
	_look_here()


## This machine is there once it has nearly caught up: its players are asked for.
func _look_here() -> void:
	if _here or not is_playing():
		return
	if _from_state and (not _knows_behind or behind() > FAR):
		_within_at = -1.0
		if _is_too_slow(behind()):
			_refuse("still %d ticks behind after %d seconds" % [behind(), roundi((_now_ms() - _began_at) / 1000.0)], OnlineWhy.TOO_SLOW)
		return
	if _from_state and behind() > NEAR:
		if _within_at < 0.0:
			_within_at = _now_ms()
		if _now_ms() - _within_at < NEAR_MS:
			return
	_here = true
	_asks = 0
	for number in _players.size():
		if _players[number] != null:
			_asks += 1
			_players[number].asked = _asks
			_say_ask(number)


## How many ticks this machine has to go, those on their way too, and those of the recordings that wait.
func behind() -> int:
	var ticks: int = maxi(replay.tick_count(), _host_had) - frames.play_tick()
	for i in _nexts.size():
		ticks += maxi(_nexts[i].tick_count(), _nexts_had[i])
	return ticks


## Whether this machine, `behind` ticks behind, will not catch up in a bearable time.
func _is_too_slow(behind: int) -> bool:
	var now: float = _now_ms()
	if now - _began_at >= LATEST_MS:
		return true
	if now - _behind_at < GAIN_MS:
		return false
	var gains: bool = _behind_then - behind >= LEAST_GAIN
	_behind_then = behind
	_behind_at = now
	return now - _began_at >= HERE_MS and not gains


## Says it was here before (`again`), once and before anything else: before this machine loads what a room needs, too, as
## the host turns one away that says nothing (`NetPlay.PROVE_S`), and a first load can take longer.
func prove() -> void:
	if _proved or again == 0 or problem != "" or not link.is_open():
		return
	_proved = true
	_send(NetMessage.of_again(again))


func pump() -> bool:
	prove()
	if problem == "" and link.is_open() and _pumps % PING_EVERY == 0:
		_send(NetMessage.of_ping(_now()))
	_pumps += 1
	var drained: bool = super()
	_step_arrival()
	_play_next()
	_look_here()
	_seat_players()
	_was_in = _was_in or (_here and (_players.count(null) == _players.size() or _players.any(func(player: Player) -> bool: return player != null and player.sat)))
	# The host gone and everything it sent read: no more ticks will come.
	if drained and not link.is_open():
		feed.closed = true
	return drained


## While this machine reads nothing for a while (its game lays a run's rooms, and its frames service rests) the host
## would hear nothing of it and take it for gone (`SILENT_MS`): it is sent a ping, stamped as too old for its answer
## to count (`MAX_RTT_MS`), as the wait is this machine's own. Whoever holds the session calls it every physics step.
func stay_heard() -> void:
	var now: float = _now_ms()
	if not started or problem != "" or not link.is_open() or now - maxf(_pumped_at, _pinged_at) < STAY_HEARD_MS:
		return
	_pinged_at = now
	_send(NetMessage.of_ping((_now() - MAX_RTT_MS - 1) & 0xffffffff))


## A seat's frame of this physics step goes to the host (the feed calls it once a seat of this
## machine's, in a step), for the host's tick `tick + delay` (never an earlier one than the frames
## before); `tick` is the next this machine plays. The step's first works out the host's tick for
## all of them.
func send_frame(tick: int, frame: InputFrame) -> void:
	var seat: int = frame.seat
	if seat < 0 or seat >= Replay.SEATS or feed.local_seats & (1 << seat) == 0:
		return
	if _presses[seat] == null:
		_presses[seat] = NetPressProbe.new(stats, seat)
	# Once a step, whatever seats this machine holds: the step's counters, and the host's tick
	# its frames are for.
	var first: bool = _framed_at != _pumps
	if first:
		_framed_at = _pumps
		stats.steps += 1
		# The step before ran no tick when the next to play is still the same.
		if tick == _sent_at:
			stats.steps_waited += 1
		_sent_at = tick
	_presses[seat].played(replay, tick, _pumps)
	if problem != "" or not link.is_open():
		return
	var began: int = Time.get_ticks_usec()
	if first:
		_last_for = maxi(tick + _delay.step(), _last_for)
		_count_delay()
	# While the host stands (it lays a run's rooms) it uses none of them, and they would pile up there. Only a
	# command goes out; the presses wait for the next frame sent, as the game's own do through a tick that stands.
	frame.pressed_bits |= _kept_presses[seat]
	if _host_stood(0) and frame.commands.is_empty():
		_kept_presses[seat] = frame.pressed_bits
		return
	_kept_presses[seat] = 0
	_presses[seat].sent(frame, _pumps)
	_send(NetMessage.of_frame(_last_for, frame.to_bytes()))
	stats.net_usec += Time.get_ticks_usec() - began


func after_tick() -> void:
	if _burst_left > 0:
		_burst_left -= 1
		if _burst_left == 0:
			_burst_took = Time.get_ticks_usec() - _burst_began
	if not is_playing() or not areas.is_valid():
		return
	var tick: int = frames.play_tick() - 1
	var check: Dictionary[String, int] = _check(tick)
	if check.is_empty() or problem != "" or not link.is_open():
		return
	_send(NetMessage.of_hashes(tick, check))
	stats.checks += 1


func _take(message: NetMessage) -> String:
	match message.kind:
		NetMessage.HEADER:
			return _take_header(message)
		NetMessage.TICK:
			if replay == null:
				return "a tick before the header"
			# Of the newest recording there is: the one played, or the last that follows it.
			var into: Replay = replay if _nexts.is_empty() else _nexts.back()
			if message.tick != into.tick_count():
				return "tick %d, not %d" % [message.tick, into.tick_count()]
			_host_ticks()
			return into.add_tick_bytes(message.body)
		NetMessage.PONG:
			_knows_behind = _knows_behind or (started and ((message.stamp - _asked_at) & 0xffffffff) < 0x80000000)
			var took: int = (_now() - message.stamp) & 0xffffffff
			if took <= MAX_RTT_MS and not _host_stood(took):
				stats.add_rtt(float(took))
				_delay.add_rtt(float(took))
				if started:
					_delay.retune()
				_count_delay()
			return ""
		NetMessage.PARTED:
			_part(message.tick, message.names, message.written_after)
			return ""
		NetMessage.JOIN:
			if replay != null or _arrival != null:
				return "a state in a run"
			_arrival = NetArrival.new()
			_from_state = true
			return _arrival.take_join(message)
		NetMessage.STATE:
			if _arrival == null or replay != null:
				return "a part of no state"
			return _arrival.take_part(message.body)
		NetMessage.BACK:
			back_key = message.key
			back_code = message.code
			return ""
		NetMessage.BYE:
			host_left = true
			link.close()
			return ""
		NetMessage.PARTY:
			if replay != null or _arrival != null:
				return "a start screen in a run"
			return _take_party(message.body)
		NetMessage.LOBBY:
			_take_lobby(message)
			return ""
	return "kind %d is not a host's to send" % message.kind


## A tick of the host's came.
func _host_ticks() -> void:
	var now: float = _now_ms()
	if _ticked_at >= 0.0 and now - _ticked_at > STANDS_MS:
		_stood_until = now
	_ticked_at = now


## Whether the host stood at any time in the last `took` milliseconds.
func _host_stood(took: int) -> bool:
	var now: float = _now_ms()
	return _ticked_at >= 0.0 and (now - _ticked_at > STANDS_MS or now - took <= _stood_until)


func _take_header(message: NetMessage) -> String:
	var run := Replay.new()
	var why: String = run.decode(message.body)
	if why != "":
		return "the header: " + why
	if run.tick_count() != 0:
		return "a header with ticks"
	if replay != null:
		# The host's run began anew: played once the one before is played out.
		if _nexts.size() >= MAX_NEXTS:
			return "%d recordings waiting" % _nexts.size()
		_nexts.append(run)
		_nexts_had.append(message.tick)
		return ""
	_host_had = message.tick
	# The frames service refuses a run of another build or other content.
	var plays: bool = frames.is_this_build(run)
	if plays and _arrival != null:
		if not _arrival.is_whole():
			return "a header before the whole state"
		run.first = _arrival.point.tick
		replay = run
		_arriving = run
		return ""
	feed.replay = run
	if not plays or not frames.play_live(feed):
		feed.replay = null
		var other: String = "the host's run is not this game's (its build is %s)" % run.build
		_refuse(other, OnlineWhy.OTHER_BUILD)
		return other
	replay = run
	started = true
	_begun()
	return ""


## The recording played is played out and the host's next one is here: it is played from its
## first tick, and the host told. (This machine's game asked for that start itself, at the last
## tick of the one before, and has waited since.)
func _play_next() -> void:
	if _nexts.is_empty() or not started or problem != "" or not frames.is_live() or frames.play_tick() < replay.tick_count():
		return
	var run: Replay = _nexts.pop_front()
	var had: int = _nexts_had[0]
	_nexts_had.remove_at(0)
	feed.replay = run
	if not frames.play_live(feed):
		feed.replay = replay
		_refuse("the host's next run is not this game's (its build is %s)" % run.build, OnlineWhy.OTHER_BUILD)
		return
	replay = run
	_host_had = had
	_headers += 1
	checks = NetChecks.new(checks.every)
	# The ticks are counted anew: the frames' tags and the presses timed start over.
	_last_for = 0
	_sent_at = -1
	for seat in Replay.SEATS:
		_presses[seat] = null
		_kept_presses[seat] = 0
	_send(NetMessage.of_run(_headers))


## The host's word on the seats: which of this machine's players holds which. A player with a
## seat keeps its number; one whose ask was answered with none, or whose seat was taken back,
## is no player any more (its device may ask again).
func _take_lobby(message: NetMessage) -> void:
	_told = true
	if input == null:
		# The seats it was made with: the host's word on them is all there is to take.
		feed.local_seats = 0
		for at in Replay.SEATS:
			if message.holders[at] != NetMessage.NOBODY:
				feed.local_seats |= 1 << at
		return
	var movers: Array[Player] = []
	for number in _players.size():
		var player: Player = _players[number]
		if player == null:
			continue
		var given: int = message.holders.find(number)
		if given >= 0 and player.seat >= 0 and player.seat != given and not player.left:
			movers.append(player)
		elif given >= 0:
			player.seat = given
		elif player.seat >= 0 or ((message.answered - player.asked) & 0xff) < 128:
			# Its seat was taken back, or its ask was answered with none.
			_let_go(number)
	_move(movers, message.holders)
	_seat_players()


## The players `movers` picked wizards of other seats, and the host moved them there (`holders`): each one's device
## leaves its seat (if it sat on it yet), and the seat it goes to is made free for it. `_seat_players` then seats them. Each is asked for
## again, which tells the host that its frames are its new seat's from here (`NetGuest.hold_moved`); one whose device
## has left meanwhile is not: the leave is said once more for the seat it left.
func _move(movers: Array[Player], holders: PackedByteArray) -> void:
	if movers.is_empty():
		return
	var coming: int = 0
	for player in movers:
		# One not seated here yet (somebody still sat there) has nothing to leave.
		if player.sat:
			# No longer this machine's before its device leaves: nobody left the game.
			feed.local_seats &= ~(1 << player.seat)
			_kept_presses[player.seat] = 0
			player.left = input.device_of(player.seat) != player.device
			if player.left:
				_say_left(player.seat)
			else:
				input.leave(player.seat)
		player.seat = holders.find(_players.find(player))
		player.sat = false
		coming |= 1 << player.seat
	frames.mirror_seats(coming)
	for player in movers:
		if not player.left:
			_asks = (_asks + 1) & 0xff
			player.asked = _asks
			_say_ask(_players.find(player))


## The player of seat `seat`, whom the host has moved, had left it before: the host is told, whatever it heard.
func _say_left(seat: int) -> void:
	if problem != "" or not link.is_open():
		return
	var frame := InputFrame.new()
	frame.seat = seat
	frame.add_command(InputFrame.LEAVE, [])
	_send(NetMessage.of_frame(_last_for, frame.to_bytes()))


## This machine's player `number` is none any more: its seat is not this machine's, and its
## device, if it still sits there, leaves.
func _let_go(number: int) -> void:
	var player: Player = _players[number]
	_players[number] = null
	if player == null or not player.sat:
		return
	feed.local_seats &= ~(1 << player.seat)
	_kept_presses[player.seat] = 0
	if input.device_of(player.seat) == player.device:
		input.leave(player.seat)


## Each player the host gave a seat is seated on it, once the seat is free here; a seat is this
## machine's while its device sits on it.
func _seat_players() -> void:
	# Seats kept for players who chose on the start screen are known long before this machine is there.
	if input == null or (not _here and (party != null or _from_state)):
		return
	for player in _players:
		# Seated once, the seat stays this machine's until the host takes it back: a player's
		# leave is built into a frame while it still is.
		if player == null or player.seat < 0 or player.sat or player.left:
			continue
		# The seat is this machine's before its device joins: the join is heard and sent. While
		# somebody still sits on it here the join is refused, and tried again the next step.
		var bit: int = 1 << player.seat
		if player.kept:
			player.kept = false
			frames.mirror_seats(bit)
		feed.local_seats |= bit
		var joined: bool
		if InputManagerScript.is_virtual(player.device):
			# A bot's: its virtual device is the seat's own.
			joined = input.add_virtual_device(player.seat) != _NO_DEVICE
			if joined:
				player.device = InputManagerScript.virtual_device_id(player.seat)
		else:
			joined = input.join_as(player.device, player.seat) != InputManagerScript.NO_PLAYER
		if not joined:
			feed.local_seats &= ~bit
			continue
		player.sat = true


## The delay's numbers into the counters.
func _count_delay() -> void:
	stats.delay = _delay.ticks
	stats.retunes = _delay.retunes
	stats.rtt_mid_ms = _delay.rtt_ms()


func _refuse(why: String, named: StringName = OnlineWhy.LINK_REFUSED) -> void:
	super(why, named)
	feed.closed = true


func _now() -> int:
	return int(_now_ms()) & 0xffffffff
