extends Node
## Playing online (netcode spike S4, docs/milestones/netcode-spike.md; the room and the seats,
## online lobby L2, docs/milestones/online-lobby.md; the autoload "NetPlay"): what holds an online
## run together. It hears the requests on the bus, has a handshake find the other machine
## (`NetHandshake`: it never knows which kind beyond choosing one by the way in, in
## `_handshake_for`, and never reads a code: each handshake says whether a typed text is its own),
## makes the session once a link is there (`NetHost`, with a `NetGuest` for each guest machine, or
## `NetClient`), and says where things stand on the bus.
## Nothing outside net/ calls it, and it calls nothing of the game but `core/`: the bus, the
## frames service (itself and through the sessions), the input layer (whose devices a client's
## session has seated by the host) and the Tick's `ticked`.
##
## Which way the machines find each other (the handshake) and what they then play (a party's
## hub that machines come to and go from, or one run of two) are two things, kept apart: a
## platform's own lobbies would be another way into the same party.
##
## - **A party opened** (Online, in the pause menu or on the start screen: `online_open_requested`):
##   this machine's party is opened to other machines, through a room. MAKING, then CODE with the
##   room's code, for the others to type. The party plays on as it was; nothing of the game changes
##   until a machine joins. How the room itself stands is told apart from that (`online_room_changed`):
##   it runs out, is opened anew (`online_code_requested`) or closed (`online_close_requested`) while
##   the machines already in play on.
## - **By hand** (`online_host_requested`; no menu asks it any more, the owner, 2026-12-30: the developers' tools and
##   tests link two processes so, tools/online_pair.sh): CODE with this machine's code;
##   the code that comes back is given with `online_answer_requested`: LINKING.
## - **Joining** (`online_join_requested` with what the player typed or pasted): the first way
##   in whose handshake takes the text (a machine's code, by hand: CODE; anything else is for
##   the room's to take or refuse).
##
## Then, for each (`phase`, sent as `online_changed`):
##
## 1. **A link is there:** LINKED. Each machine first does what must be ready before a room
##    (`play_load_requested`: Flow's loading screen), since a load takes each its own time and
##    no machine may load inside a run another one plays. Only then is its session pumped: the
##    joining machine has its devices seated by the host (`NetClient.seat_devices`) and pings;
##    the host hears from READY_PINGS pings that it is ready.
## 2. **The run:** PLAYING. By hand, the host starts the hub, recorded, both machines from its
##    first tick. In a room, the joining machine is put into
##    what the party plays, the hub or a run: it gets the state as it stands (`NetHost.bring_in`),
##    plays the ticks since until it has caught up, then on, live. From the hub into a run and back is
##    the game's own doing, inside that recording. A machine that comes while the party still
##    chooses in the menus (`in_game`) is shown the host's start screen (`online_party_shown`), where
##    its players take spots and pick as the host's do; as the party starts, their seats are kept for
##    them (`NetHost.keep_seat`), their wizards there from the first tick, and it comes in as into any run.
## 3. **While it plays** the frames service drives the sessions; this only calls the run's
##    `after_tick` on the Tick's `ticked`, sends the line's facts and the counters about once a
##    second (`online_line_changed`) and logs them (`NetLog`), and when a hash check fails says so
##    once and has this side's run saved as a replay (`Frames.save_run`).
## 4. **A guest machine gone:** its seats leave, as unplugged pads' do, and the others play on.
##    With the last one gone a party's room stays open (CODE again; the recording ends, and the
##    next machine's is begun from where the party is then); by hand it is ENDED. The joining machine's replay ends once played out and its game
##    goes on alone, its devices where they sat: ENDED. **Given up** before the run
##    (`online_leave_requested`) or failed: OFF or FAILED.
## 5. **Back to the main menu** (`main_menu_requested`, from any phase): everything is let go, as if
##    this machine had gone: OFF, ready to host or join again.
##
## **Why, never in words** (online lobby L5b): whatever did not work, or ended, leaves here as a
## name of `OnlineWhy` and its few facts (`online_changed`'s `reason` and `facts`; the line's facts),
## taken from the handshake (`NetWhy`) or the session (`NetSession.reason`) unread. The HUD words
## them; the words net/ has for the same (`NetWhy.text`, a session's `problem`) go to the output
## and the log only. **A machine that is linked and never ready** (it sends nothing, or the host
## never starts it) is let go after READY_S seconds of this machine's own stepping, loads not
## counted: NOT_READY.
##
## **A party takes up to three guest machines** (`NetHost.GUESTS`; L3), each joined to the hub's
## run when it is ready, wherever the party is, the others playing on meanwhile; a link past that is closed. The
## run is recorded from where the first machine comes in (`Frames.record_on`), and each gets the state it has as it
## comes (`NetHost.bring_in`). By hand it is one guest machine.
##
## **A machine on its way into a run** says how far it is (`online_coming_in_changed`), and the HUD's loading screen stays
## down until its players are there.
##
## It steps in its own `_physics_process` (never the simulation's: it reads the link and the
## engine's clock, and writes nothing the simulation reads but through the frames service). Tests
## set the services and the handshake makers before adding the node, and may step it by hand
## (`step`).
##
## No `class_name` (it would hide the autoload).

const EventsScript := preload("res://core/events/events.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const TickScript := preload("res://core/sim/tick.gd")

## The phases, the bus's names for them (`online_changed`).
const OFF: StringName = EventsScript.ONLINE_OFF
const MAKING: StringName = EventsScript.ONLINE_MAKING
const CODE: StringName = EventsScript.ONLINE_CODE
const LINKING: StringName = EventsScript.ONLINE_LINKING
const LINKED: StringName = EventsScript.ONLINE_LINKED
const PLAYING: StringName = EventsScript.ONLINE_PLAYING
const ENDED: StringName = EventsScript.ONLINE_ENDED
const FAILED: StringName = EventsScript.ONLINE_FAILED
const RETURNING: StringName = EventsScript.ONLINE_RETURNING
const WAY_LOST: StringName = EventsScript.ONLINE_WAY_LOST

## How an online run starts (one of `Replay.STARTS`): the hub, by hand (both machines from its first
## tick) and through a room (a party's recording) alike.
const START: StringName = &"hub_requested"
## The ways machines find each other (`_handshake_for`).
const BY_HAND: StringName = &"hand"
const THROUGH_ROOM: StringName = &"room"
## The ways tried for what a joining player typed, in order; the last is given what no other takes
## (and says why it is not its own either).
const JOIN_WAYS: Array[StringName] = [BY_HAND, THROUGH_ROOM]
## The client's pings the host hears before it starts the run: the client is loaded and has
## measured its ping (it pings twice a second).
const READY_PINGS: int = 3
## The counters' line is sent, and their row logged, every this many physics steps of a run.
const LINE_EVERY: int = 60
const LOG_EVERY: int = 600
## A machine that is linked is ready to play within this many seconds (the host: its pings heard;
## the joining machine: the host's run begun), or it is let go. Far longer than any load: the
## first room's shaders take a slow machine a quarter of a minute.
const READY_S: int = 90
## While its link stands, the code a friend's machine was told last is good; that is noted every so many physics steps.
const STILL_GOOD_STEPS: int = 60 * 60
## Seconds in which a machine that may only come back must have proved that it was here.
const PROVE_S: int = 5
## A wizard is kept this long for its player whose machine was lost, in ticks at 60 a second.
const KEEP_TICKS: int = 60 * 60
## The least seconds between two copies of the run for machines that come in.
const COPY_S: int = 5

## The services. Only tests set these, before adding the node; otherwise the autoloads are used.
var events: EventsScript = null
var frames: FramesScript = null
var input: InputManagerScript = null
var tick: TickScript = null
## Make the handshake by hand, and the one through a room (each a `NetHandshake`); invalid:
## WebRTC's by pasted codes (`NetRtc`), and through the room server (`NetSignalHandshake`). Tests
## give their own.
var handshake_maker: Callable = Callable()
var room_handshake_maker: Callable = Callable()
## The game's areas by name, for the hash checks; invalid: the Tick's (`state_areas`).
var areas: Callable = Callable()
## The node the game's bodies are under (null: the tree's root), and what puts a state read in the place of the run here
## (a Callable: the snapshot, its tick, to its problems; invalid: `Snapshot.restore`).
var world: Node = null
var restorer: Callable = Callable()
## The physics steps a linked machine is given to be ready (READY_S of them; a test's own).
var ready_steps: int = READY_S * Engine.physics_ticks_per_second

## Where things stand (see the top), with this machine's code (a room's, or its own by hand) and
## why, as last said: a name of `OnlineWhy` (&"": nothing to say) and its facts. Read only.
var phase: StringName = OFF
var code: String = ""
var reason: StringName = &""
## How this party's room stands (`online_room_changed`'s states). Read only.
var room: StringName = EventsScript.ROOM_SHUT
var facts: Dictionary = {}
## The session, from the first link until the other machines are gone: the host's (`NetHost`,
## with its guest machines) or the client's (`NetClient`). Read only.
var session: NetRun:
	get:
		return _host if _host != null else _client

var _host: NetHost = null
var _client: NetClient = null
var _hosting: bool = false
## The host's: true for a party (its hub, joined a while in, open for the next machine when one
## leaves), false for one run two machines start together (a hub, by hand). Whatever the way in.
var _party: bool = false
var _handshake: NetHandshake = null
## The seconds the room's code still worked at the last look: more now means it was renewed.
var _left_s: int = -1
## The host's: the seat that asked, and the run it records (null: none).
var _starter: int = 0
var _replay: Replay = null
## True while the loading screen is up (`loading_started` to `loading_finished`).
var _loading: bool = false
## Whether a game is played here, the hub or a run: a machine that comes while the party still chooses in the menus
## waits for it (kept heard), its players choosing with it. Tests with no Flow set it.
var in_game: bool = false
## How friends' machines that were lost come back here (a host's), and how this one finds back to its host.
var way_back: NetWayBack = NetWayBack.new(_handshake_for.bind(THROUGH_ROOM))
var way_home: NetReturn = NetReturn.new()
## The room code this machine came in by, or tries to.
var _came_by: String = ""
## The seats whose players still choose a wizard (a bit each).
var _choosing: int = 0
## This machine's own copy of the run is being taken away for the host's.
var _making_way: bool = false
## The devices of the session before, by player.
var _numbered: PackedInt32Array = PackedInt32Array()
## This machine's start screen as it stands (null: it is not up), and whether another machine's shows here.
var _party_told: PartyTold = null
var _shows_party: bool = false
## The start screen changed since the machines there were told: they are once a step, whatever their players did in it.
var _party_news: bool = false
## The joining machine's devices were handed to the host's seating.
var _seated: bool = false
## The joining machine: the physics steps it has waited, linked and loaded, for the host's run.
var _waited: int = 0
## How far this machine is into a run under way, as last said (below 0: it is not on its way).
var _coming: float = -1.0
## Physics steps of the run played.
var _steps: int = 0
var _parting_told: bool = false
## Whether this machine has written its state down, for a parting (`_write_parted`).
var _state_written: bool = false
## Physics steps from one copy of the run for a machine that comes in to the next, whoever comes (tests set their own),
## and those still to go: the copy is felt by those who play, so a machine that comes and goes cannot ask for it again and again.
var copy_steps: int = COPY_S * 60
var _copy_wait: int = 0
## Why the last guest machine let go of was gone (null: its link just closed).
var _last_why: NetWhy = null
var _log: NetLog = NetLog.new()


func _init() -> void:
	# The link is read and the codes are swapped under a pause too.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if events == null:
		events = EventBus.of(self)
	if frames == null:
		frames = get_node_or_null(^"/root/Frames") as FramesScript
	if input == null:
		input = get_node_or_null(^"/root/PlayerInput") as InputManagerScript
	if tick == null:
		tick = get_node_or_null(^"/root/Tick") as TickScript
	if tick != null:
		tick.follow(after_tick, _follows)
		if not areas.is_valid():
			areas = tick.state_areas
	if world == null:
		world = get_tree().root
	if not restorer.is_valid():
		restorer = func(snapshot: Snapshot, _at: int) -> PackedStringArray: return snapshot.restore(areas.call(), world)
	if events == null or frames == null or input == null:
		push_warning("NetPlay: the Events, Frames or PlayerInput autoload is missing, so playing online does nothing.")
		return
	events.online_host_requested.connect(_on_host_requested)
	events.online_open_requested.connect(_on_open_requested)
	events.online_code_requested.connect(_on_code_requested)
	events.online_close_requested.connect(_on_close_requested)
	events.online_join_requested.connect(_on_join_requested)
	events.online_answer_requested.connect(_on_answer_requested)
	events.online_leave_requested.connect(_on_leave_requested)
	events.main_menu_requested.connect(_on_main_menu_requested)
	events.online_rejoin_requested.connect(_on_rejoin_requested)
	events.online_alone_requested.connect(_on_alone_requested)
	events.online_way_back_asked.connect(_on_way_back_asked)
	events.wizard_choice_told.connect(_on_wizard_choice_told)
	way_home.remember()
	events.online_party_told.connect(_on_party_told)
	events.online_party_act_requested.connect(_on_party_act_requested)
	# What the simulation tells is heard as a view hears it (`ViewLater`: after the tick's steps, on
	# the main thread, before `ticked`), never on the tick's thread (perf plan T4-11e).
	ViewLater.hear(events.hub_changed, func(in_hub: bool) -> void: in_game = in_game or in_hub)
	ViewLater.hear(events.run_begun, func(_run_id: StringName, _players: int) -> void: in_game = true)
	ViewLater.hear(events.run_restored, func(_run_id: StringName, _room_id: StringName) -> void: in_game = true)
	ViewLater.hear(events.loading_started, _on_loading_started)
	ViewLater.hear(events.loading_finished, _on_loading_finished)
	frames.recorded_anew.connect(_on_recorded_anew)


func _on_loading_started() -> void:
	_loading = true


func _on_loading_finished() -> void:
	_loading = false


func _physics_process(_delta: float) -> void:
	step()


## One physics step: the handshake moves on, the machines not in the run yet are heard until
## they are, and a run that plays is watched (see the top).
func step() -> void:
	_copy_wait = maxi(_copy_wait - 1, 0)
	if _handshake != null:
		_step_handshake()
	elif way_home.is_on and _client == null and way_home.step():
		_try_back()
	_step_way_back()
	if _host != null:
		_step_host()
	elif _client != null and phase == LINKED:
		_step_client_before_run()
	elif _client != null and phase == PLAYING:
		if _client.back_code != "" and (_client.back_code != way_home.code or _steps % STILL_GOOD_STEPS == 0):
			way_home.heard(_client.back_code, _client.back_key)
		way_home.write_down()
		_client.stay_heard()
		_step_run()
	_say_coming()


## How far this machine is into a run under way, when it changed.
func _say_coming() -> void:
	var now: float = snappedf(_client.come_in_share(), 0.01) if _client != null and _client.is_coming_in() else -1.0
	if now == _coming:
		return
	_coming = now
	events.online_coming_in_changed.emit(now >= 0.0, maxf(now, 0.0))


## A tick has stepped (the Tick's `ticked`; a test's own loop): the session sends and hashes.
func after_tick() -> void:
	if phase == PLAYING and session != null:
		session.after_tick()
		_write_parted()


## The machines parted: both write their state down after the same tick, the one the host named, once. Asked after each
## tick: a machine that catches up plays many in one step.
func _write_parted() -> void:
	var at: int = session.state_written_after()
	if at < 0 or _state_written:
		return
	var tick_now: int = (_replay.tick_count() if _hosting else frames.play_tick()) - 1
	if tick_now < at:
		return
	_state_written = true
	# Never past it, or the two would show different ticks.
	if tick_now == at:
		NetLog.leaves(_hosting, tick_now, areas.call())


## Whether a session is on, or being set up: the game is then followed tick by tick (`Tick.follow`).
func _follows() -> bool:
	return not [OFF, FAILED, ENDED, RETURNING, WAY_LOST].has(phase)


func is_hosting() -> bool:
	return _hosting


## The one place a way to find the other machine becomes a handshake.
func _handshake_for(way: StringName) -> NetHandshake:
	var maker: Callable = room_handshake_maker if way == THROUGH_ROOM else handshake_maker
	if maker.is_valid():
		return maker.call() as NetHandshake
	if way == THROUGH_ROOM:
		return NetSignalHandshake.new()
	return NetRtc.new()


func _on_host_requested(_player: int) -> void:
	if phase == OFF or phase == FAILED:
		_begin(true, false, _handshake_for(BY_HAND), "")


## What the player typed or pasted is given to the first way in whose handshake takes it; the
## last way is given what no other does, and says why it is not its own.
func _on_join_requested(_player: int, typed: String) -> void:
	if phase != OFF and phase != FAILED:
		return
	var found: NetHandshake = null
	for way in JOIN_WAYS:
		found = _handshake_for(way)
		if found.takes(typed):
			break
	way_back.close()
	_begin(false, false, found, typed)


## The game this machine was in last is joined again, from the main menu.
func _on_rejoin_requested(_player: int) -> void:
	if phase != OFF and phase != FAILED:
		return
	if not way_home.is_possible():
		_show(FAILED, NetWhy.new(OnlineWhy.CODE_RAN_OUT, "the code it knows is too old"))
		return
	way_back.close()
	_begin(false, false, _handshake_for(THROUGH_ROOM), way_home.code)


func _on_way_back_asked() -> void:
	events.online_way_back_told.emit(way_home.is_possible())


## This machine stops trying to come back and plays on in its own copy of the run.
func _on_alone_requested(_player: int) -> void:
	if not way_home.is_on and phase != WAY_LOST:
		return
	way_home.is_on = false
	_let_go()
	_say_line()
	_show(ENDED)


## One try to come back to the host whose link was lost, through the room it told last.
func _try_back() -> void:
	if not way_home.is_possible():
		_fail(NetWhy.new(OnlineWhy.CODE_RAN_OUT, "the code it knows is too old"))
		return
	_waited = 0
	_seated = false
	_handshake = _handshake_for(THROUGH_ROOM)
	_came_by = way_home.code
	var why: NetWhy = _handshake.take(way_home.code)
	if why != null:
		_fail(why)


## The host's game is about to stand here in the place of this machine's own copy: that goes, as to the main menu.
func _make_way() -> void:
	if not way_home.is_on:
		return
	way_home.is_on = false
	_making_way = true
	events.main_menu_requested.emit(0)
	_making_way = false
	_seated = true
	_client.seat_devices()


## A host's friends can come back: a room is kept for them, unseen, and their machines know its code.
func _step_way_back() -> void:
	if not _hosting or not _party:
		return
	way_back.step(_handshake)
	if _host != null:
		for guest in _host.guests:
			if guest.admitted:
				guest.send_back(way_back.code)
	var link: NetLink = way_back.next_link()
	if link != null:
		_take_in(link, way_back.came_by, true)


## A guest machine proves that it was here (`NetReturn.proof`): its players get their seats, their wizards kept until
## then. Returns why it cannot come in ("": it may; one nobody knows is new, where anybody new may come).
func _on_again(guest: NetGuest, proof: int) -> String:
	var key: int = way_back.key_of(proof, guest.room_code)
	if key == 0:
		return "a machine nobody here knows" if guest.only_back else ""
	var others: int = 0
	for one in _host.guests:
		others += 1 if one != guest and one.key != key else 0
	if others >= NetHost.GUESTS:
		return "as many machines are here as may be"
	for old in _host.guests:
		if old.key == key:
			# Its old link is not known to be lost yet. It is: the machine is here anew. Should somebody still play
			# there (the game is open twice), it is over for them, and that one does not try to come back.
			old.say_bye()
			_lose(old)
			old.key = 0
			old.link.close()
	guest.key = key
	var had: PackedInt32Array = way_back.had_by(key)
	guest.give_back(had)
	guest.before_seats = _keep_wizards.bind(had, 0)
	return ""


## Whether nobody plays wizard `seat`: a player of `guest`'s may sit there, but only to choose.
func _is_free_of_others(seat: int, guest: NetGuest) -> bool:
	return not input.is_joined(seat) or (_choosing & (1 << seat) != 0 and guest.held_seats().has(seat))


## The wizards of the seats `had` are their players' alone for `ticks` more (0: anybody's again).
func _keep_wizards(had: PackedInt32Array, ticks: int) -> void:
	# A command of a seat of this machine's: no guest's may send it.
	var guests: int = _host.guest_seats() if _host != null else 0
	for seat in Replay.SEATS:
		if input.is_joined(seat) and guests & (1 << seat) == 0:
			for wizard in had:
				if wizard >= 0:
					events.wizard_keep_requested.emit(seat, wizard, ticks)
			return


## The guest machine `guest`, let go of just now, may come back, unless it left by choice or was refused.
func _wait_for(guest: NetGuest) -> void:
	if guest.key == 0:
		return
	var lost: bool = guest.problem == "" or guest.reason == OnlineWhy.SILENT or guest.reason == OnlineWhy.FELL_BEHIND
	if guest.said_bye or not lost or (guest.told_code == "" and guest.again == 0):
		way_back.left(guest.key)
		return
	_lose(guest)


## Seat `player` chooses among `wizards`, or no more (none): until then it has no wizard. A seat that left as it chose is
## told of too, before its machine is known to be lost (`_lose`): it stays until `_step_run` has seen to that.
func _on_wizard_choice_told(player: int, wizards: Array[KeptWizard]) -> void:
	if not wizards.is_empty():
		_choosing |= 1 << player
	elif input.is_joined(player):
		_choosing &= ~(1 << player)


## The link of the guest machine `guest` was lost: its players' seats and wizards wait for it.
func _lose(guest: NetGuest) -> void:
	var had: PackedInt32Array = guest.held_seats().duplicate()
	var before: PackedInt32Array = way_back.had_by(guest.key)
	for local in had.size():
		if (had[local] >= 0 and _choosing & (1 << had[local]) != 0) or not guest.has_sat(local):
			# Lost before it had its wizard: that is the one from before, unless somebody plays it by now.
			had[local] = before[local] if before[local] >= 0 and _is_free_of_others(before[local], guest) else -1
	way_back.lost(guest.key, had, guest.told_code if guest.told_code != "" else guest.room_code)
	_keep_wizards(had, KEEP_TICKS)


## This party's room is opened; asked again while it is open, it is told again.
func _on_open_requested(player: int) -> void:
	if _has_room():
		_tell_room(room)
	else:
		_open_room(player)


## A new code: the room is closed and another opened. The machines in the run stay in it.
func _on_code_requested(player: int) -> void:
	if _has_room():
		_shut_room()
	_open_room(player)


func _on_close_requested(_player: int) -> void:
	if not _has_room():
		return
	_shut_room()
	if _host != null and not in_game:
		# The party still chooses: the friends' machines go with the room.
		for guest: NetGuest in _host.guests.duplicate():
			_turn_away(guest, NetWhy.new(OnlineWhy.ROOM_CLOSED, "the room was closed"))
	if _host == null and phase != OFF:
		_show(OFF)


## Whether this party's room is open, or being opened.
func _has_room() -> bool:
	return _hosting and _party and _handshake != null


func _open_room(player: int) -> void:
	# Not under a replay (one played back, or another machine's run): that party is not this one's.
	if frames.is_playing():
		return
	if _host != null:
		if not _party:
			return
		_handshake = _handshake_for(THROUGH_ROOM)
		var why: NetWhy = _handshake.offer()
		if why != null:
			_room_gone(why)
		else:
			_tell_room(EventsScript.ROOM_MAKING)
		return
	if phase == ENDED or (_hosting and _party):
		phase = OFF
	if phase != OFF and phase != FAILED:
		return
	_starter = player
	_begin(true, true, _handshake_for(THROUGH_ROOM), "")


## The room is closed; the machines already in stay.
func _shut_room() -> void:
	if code != "" and way_back.needs(code):
		# A machine that was lost knows no other: for it alone the room goes on.
		way_back.keep_room(_handshake, code)
	else:
		_handshake.close()
	_handshake = null
	code = ""
	_tell_room(EventsScript.ROOM_SHUT)
	if _host == null:
		_say_line()


## The room closed by itself, or never opened: `why`. The machines already in stay.
func _room_gone(why: NetWhy) -> void:
	_handshake = null
	code = ""
	_tell(why)
	_tell_room(EventsScript.ROOM_GONE, why.name)


## The room stands as `now`, said on the bus.
func _tell_room(now: StringName, why: StringName = &"") -> void:
	room = now
	_left_s = _handshake.left_s() if _handshake != null else -1
	events.online_room_changed.emit(room, code, _left_s, why)


## Hosting or joining was asked for, through `handshake`: it begins.
func _begin(hosting: bool, party: bool, handshake: NetHandshake, typed: String) -> void:
	# Not after a run by hand either (ENDED): that run may still play here, and no new one
	# starts under it.
	if phase != OFF and phase != FAILED:
		return
	_hosting = hosting
	_party = party
	_seated = false
	_waited = 0
	_replay = null
	_handshake = handshake
	_came_by = NetSignal.typed_room_code(typed)
	var why: NetWhy = _handshake.offer() if hosting else _handshake.take(typed)
	if why != null:
		_fail(why)
		return
	# A menu may be worked with the mouse by nobody who has joined: the keyboard plays, until a
	# gamepad wants the seat. (A joining machine's devices are seated by the host, once linked.)
	if hosting and input.joined_count() == 0:
		input.join(InputManagerScript.KEYBOARD, true)
	if party:
		_tell_room(EventsScript.ROOM_MAKING)
	_show(MAKING)


func _on_answer_requested(_player: int, answer: String) -> void:
	if not _hosting or _party or phase != CODE or _handshake == null:
		return
	var why: NetWhy = _handshake.take(answer)
	if _handshake.problem() != null:
		# WebRTC itself refused it: this machine's own code is spent too.
		_fail(_handshake.problem())
	elif why != null:
		# That code was not taken; the player may give another.
		_show(CODE, why)
	else:
		_show(LINKING)


func _on_leave_requested(_player: int) -> void:
	if phase == PLAYING or phase == ENDED or phase == OFF or way_home.is_on or phase == WAY_LOST:
		return
	way_back.close()
	if _client != null:
		_client.say_bye()
	_let_go()
	_show(OFF)


## This machine goes back to the main menu (`main_menu_requested`), whatever it plays: everything
## online is let go at once, so the other machines see it leave (its link closes: a guest's seats
## leave the host's game; a host's guests' replays end, and its room closes), and the machine may
## host or join again from the menu.
func _on_main_menu_requested(_player: int) -> void:
	in_game = false
	if _making_way:
		return
	way_home.is_on = false
	way_back.close()
	if phase == OFF:
		return
	if _host != null:
		for guest in _host.guests:
			guest.say_bye()
	if _client != null:
		_client.say_bye()
		if phase == PLAYING:
			way_home.forget()
	if phase == PLAYING and session != null:
		_log.row(session.counters().row())
	_log.close()
	_let_go()
	_last_why = null
	_say_line()
	_show(OFF)


func _step_handshake() -> void:
	_handshake.poll()
	if _handshake.problem() != null:
		if _host != null and not _host.guests.is_empty():
			# A room that closed under a run: the run plays on, and nobody else joins.
			_room_gone(_handshake.problem())
		elif _party and _handshake.problem().name == OnlineWhy.CODE_RAN_OUT:
			# Nobody came: nothing went wrong, and the game on the screen is not told of it.
			_room_gone(_handshake.problem())
			_say_line()
			_show(OFF)
		else:
			_fail(_handshake.problem())
		return
	if code == "" and _handshake.code() != "":
		code = _handshake.code()
		if phase == MAKING:
			_show(CODE)
		if _party:
			_tell_room(EventsScript.ROOM_OPEN)
			if _host == null:
				_say_room()
	elif _party and code != "":
		var left: int = _handshake.left_s()
		if left > _left_s:
			_tell_room(EventsScript.ROOM_OPEN)
		_left_s = left
	var link: NetLink = _handshake.next_link()
	if link != null:
		_take_in(link, code)


## The other machine on `link` is there: a guest of this host's, come by the room `room_code` (`only_back`: it must have
## been here before), or the host.
func _take_in(link: NetLink, room_code: String, only_back: bool = false) -> void:
	if _hosting:
		if _host == null:
			_host = NetHost.new(frames, input, areas)
			_host.world = world
		# By hand the other machine's first player has its seat beforehand; a party's are asked for.
		# One more than there is room for may be a machine that is here already, its old link not known to be lost yet.
		var is_full: bool = _host.guests.size() >= NetHost.GUESTS
		var guest: NetGuest = _host.add_guest(link, 0 if _party else 1 << NetHost.SEAT, NetHost.GUESTS + 1)
		if guest == null:
			# As many machines as the host takes.
			link.close()
			return
		guest.only_back = only_back or is_full
		guest.room_code = room_code
		guest.knows_again = _on_again
		if not _party:
			# Two machines found each other: that handshake is done. A party's goes on, for the next.
			_handshake = null
	else:
		_handshake = null
		_client = NetClient.new(frames, link, areas, 1 << NetHost.SEAT, 2, -1, input)
		_client.restorer = restorer
		_client.again = way_home.proof_for(_came_by)
		_client.make_way = _make_way
		if way_home.is_on:
			_client.number_as(_numbered)
	if phase != PLAYING:
		_show(LINKED)
	# Whatever must load before a room loads now, not inside a run.
	events.play_load_requested.emit()


## The host's step: the guest machines not in the run yet are turned away, or heard until they
## are ready and then joined to it; the run that plays is watched.
func _step_host() -> void:
	_host.stay_heard()
	# Not while this machine loads: the others hear nothing from it until it is ready.
	if _loading:
		return
	_host.pump()
	for guest: NetGuest in _host.guests.duplicate():
		if _host == null or guest.admitted:
			continue
		guest.waited += 1
		guest.unproved += 1 if guest.only_back and guest.again == 0 else 0
		if guest.problem != "":
			_turn_away(guest, _why_closed(guest))
		elif not guest.link.is_open():
			_turn_away(guest, NetWhy.new(OnlineWhy.LEFT, "the other player left"))
		elif guest.unproved >= PROVE_S * 60:
			# It would hold the place of one that was here.
			_turn_away(guest, _not_ready("the other machine"))
		elif _party and not in_game:
			guest.waited = 0
			_step_choosing(guest)
		elif guest.offer != null:
			# Loaded, and the run's state is being made ready for it, however long the host lays rooms meanwhile.
			guest.waited = 0
		elif guest.pings_heard >= READY_PINGS:
			# Before the run a guest sends only pings and its asks for seats: it is loaded.
			if _party and _copy_wait > 0 and not _host.shares_copy():
				guest.waited = 0
			else:
				_admit(guest)
		elif guest.waited >= ready_steps:
			_turn_away(guest, _not_ready("the other machine"))
	if _party_news and _party_told != null and _host != null:
		_send_party(_party_told)
	if _host != null and phase == PLAYING:
		_step_run()


## The party still chooses on its start screen, and the guest machine `guest` with it: it is shown the screen once it is
## ready, and what its players do there is told.
func _step_choosing(guest: NetGuest) -> void:
	if guest.pings_heard < READY_PINGS:
		return
	if _party_told != null and not guest.party_sent:
		guest.send_party(_party_told)
	while not guest.acts.is_empty():
		var did: Vector3i = guest.acts.pop_front()
		if _party_told != null:
			events.online_party_acted.emit(guest.number, did.x, did.y, did.z)


## This machine's start screen stands as `told` has it (null: it was left): the machines there are told. As it starts,
## the seats of their players are kept for them. Left, they are let go.
func _on_party_told(told: PartyTold) -> void:
	if told == null:
		_party_told = null
		if _hosting and _party and not in_game and (phase != OFF or _host != null):
			way_back.close()
			_let_go()
			_show(OFF)
		return
	if _party_told != told:
		told.build = Replay.build_of()
		told.content = Replay.content_of(frames.registry)
	_party_told = told
	_party_news = true
	if _host == null:
		return
	if told.starting:
		_send_party(told)
		_party_told = null
		for spot in PartyTold.SPOTS:
			if told.machines[spot] != PartyTold.HOST and told.picked[spot] != PartyTold.AWAY:
				_host.keep_seat(told.machines[spot], told.locals[spot], told.seats[spot])


## The start screen goes to every machine that was shown it and still chooses.
func _send_party(told: PartyTold) -> void:
	_party_news = false
	for guest in _host.guests:
		if guest.party_sent and guest.offer == null and not guest.admitted:
			guest.send_party(told)


## A player of this machine did `what` (`PartyTold.Act`) on spot `spot` of the host's start screen, shown here.
func _on_party_act_requested(spot: int, what: int, wizard: int) -> void:
	if _client != null and _shows_party:
		_client.act_on(spot, what, wizard)


## The host's start screen is shown here as it was last told.
func _show_party() -> void:
	if not _client.party_changed:
		return
	_client.party_changed = false
	_make_way()
	_shows_party = true
	events.online_party_shown.emit(_client.party)


## The host's start screen shows here no more.
func _hide_party() -> void:
	if _shows_party:
		_shows_party = false
		events.online_party_shown.emit(null)


## The run that is recorded began anew (the party is back in its hub; the frames service's
## `recorded_anew`): when it is the party's, every guest machine in it is sent the new recording.
func _on_recorded_anew(replay: Replay) -> void:
	if _host == null or not _party or _host.replay == null or _host.replay != _replay:
		return
	_replay = replay
	var before: Array[NetGuest] = _host.guests.duplicate()
	_host.rebegin(replay)
	for guest in before:
		if not _host.guests.has(guest) and guest.problem != "":
			# Let go by the host's session (too far behind the run before): kept here and told to
			# the output, as a machine turned away while the others play is.
			var why: NetWhy = _why_closed(guest)
			_tell(why)
			reason = why.name
			facts = why.facts
			_wait_for(guest)


## The guest machine `guest` is ready: it is joined to the run (by hand: the run starts).
func _admit(guest: NetGuest) -> void:
	if not _party:
		_replay = _host.start(START, 0)
		if _replay == null:
			_fail(NetWhy.new(OnlineWhy.SEAT_HELD, "seat %d is held by a device of this machine" % (NetHost.SEAT + 1), {OnlineWhy.SEAT: NetHost.SEAT + 1}))
			return
	else:
		if _host.replay == null:
			# What is played goes on, recorded from here.
			_replay = frames.record_on(_starter)
			_host.begin(_replay, false)
		if not _host.shares_copy():
			_copy_wait = copy_steps
		if not _host.bring_in(guest):
			_turn_away(guest, NetWhy.new(OnlineWhy.LEFT, "the other player left"))
			return
		if guest.key == 0:
			guest.key = way_back.new_key()
		way_back.joined(guest.key)
	if phase != PLAYING:
		_steps = 0
		_parting_told = false
		_state_written = false
		_log.open(true)
		_show(PLAYING)


## A guest machine that is not in the run is let go, and why is said: a party waits for the
## next (or plays on with the others); by hand it failed.
func _turn_away(guest: NetGuest, why: NetWhy) -> void:
	if not _party:
		_fail(why)
		return
	_host.remove_guest(guest)
	_wait_for(guest)
	_tell(why)
	if _party_told != null:
		events.online_party_acted.emit(guest.number, 0, PartyTold.Act.GONE, 0)
	if phase == PLAYING:
		# The others play on, and nothing changed for them: it is only kept here. With no others, the run's step
		# ends it and says so (`_end`).
		_last_why = why
		reason = why.name
		facts = why.facts
		return
	if _host.guests.is_empty():
		_host.stop(true)
		_host = null
	_show(CODE if _handshake != null else OFF, why)


## A joining machine before its run: its devices are handed to the host's seating, it pings, and
## plays once the host's header has started its live replay.
func _step_client_before_run() -> void:
	_client.prove()
	# Not while this machine loads: the host hears nothing from it until it is ready.
	if _loading:
		return
	if not _seated and not way_home.is_on:
		_seated = true
		_client.seat_devices()
	_client.pump()
	_waited = 0 if _client.told_to_wait() else _waited + 1
	if _client.problem == "":
		_show_party()
	# A client whose run has started is playing, whatever came after the header (a link refused
	# then ends the run as any closed link does).
	if _client.problem != "" and not _client.started:
		var why: NetWhy = _why_closed(_client)
		if _client.left_over:
			# The game begun for it is no run of anybody's: back to the menu, which says why.
			events.main_menu_requested.emit(0)
		_fail(why)
		return
	if not _client.started:
		if not _client.link.is_open():
			_fail(NetWhy.new(OnlineWhy.TURNED_AWAY, "the host left, or its party cannot be joined right now"))
		elif _waited >= ready_steps:
			_fail(_not_ready("the host"))
		return
	_steps = 0
	_parting_told = false
	_state_written = false
	_log.open(false)
	_hide_party()
	_show(PLAYING)


func _step_run() -> void:
	_steps += 1
	if _client != null and not _client.was_in() and (_client.problem != "" or not _client.link.is_open()):
		# Lost before anybody had a seat: nobody plays here, so there is no run to go on with. The main menu may
		# offer to join again.
		if not _is_lost_link():
			way_home.forget()
		var why: NetWhy = _why_closed(_client)
		if why == null:
			why = NetWhy.new(OnlineWhy.TURNED_AWAY, "the host left as this machine caught up")
		_making_way = true
		events.main_menu_requested.emit(0)
		_making_way = false
		_fail(why)
		return
	if session.parted_at() >= 0 and not _parting_told:
		_parting_told = true
		_tell_parting()
	var over: bool
	if _hosting:
		# A guest machine that is gone is let go (between ticks, as a pad is pulled out): its
		# seats leave. The others play on.
		for guest: NetGuest in _host.guests.duplicate():
			if guest.admitted and not guest.hears():
				# Its last words may say that it left by choice.
				guest.pump()
				_last_why = _why_closed(guest)
				_host.remove_guest(guest)
				_wait_for(guest)
		for seat in Replay.SEATS:
			if not input.is_joined(seat):
				_choosing &= ~(1 << seat)
		# Not while a machine still waits to be joined: it is joined to this run when ready.
		over = _host.guests.is_empty()
	else:
		over = not _client.is_playing()
	if over or _steps % LOG_EVERY == 0:
		_log.row(session.counters().row())
	if over:
		_end()
	elif _steps % LINE_EVERY == 0:
		_say_line(_line_facts(), session.counters().line())


## The guest machines in the run.
func _admitted() -> int:
	var count: int = 0
	for guest in _host.guests:
		count += 1 if guest.admitted else 0
	return count


## Whether this machine's link to a host it was in with was lost, and neither of them left or refused the other.
func _is_lost_link() -> bool:
	var after: NetWhy = _why_closed(_client)
	return _client.back_code != "" and not _client.host_left and (after == null or after.name == OnlineWhy.SILENT)


## Why `of` closed its link, from what the session says (null: it did not; the link just closed).
func _why_closed(of: NetSession) -> NetWhy:
	if of.problem == "":
		return null
	var named: StringName = of.reason if of.reason != &"" else OnlineWhy.LINK_REFUSED
	var with: Dictionary = {OnlineWhy.SECONDS: NetSession.SILENT_MS / 1000} if named == OnlineWhy.SILENT else {}
	return NetWhy.new(named, "the link was closed: %s" % of.problem, with)


func _not_ready(who: String) -> NetWhy:
	return NetWhy.new(OnlineWhy.NOT_READY, "%s was not ready to play within %d seconds" % [who, READY_S], {OnlineWhy.SECONDS: READY_S})


## The first hash check that failed: said once, and this side's run saved for the tools (the
## frames service holds the run and writes the file; a client whose replay ended in this very
## step has none on the deck any more, and the row then names no file).
func _tell_parting() -> void:
	var saved_as: String = "online_host_parted" if _hosting else "online_client_parted"
	var saved: bool = frames.save_run(saved_as) == OK
	var row: Dictionary = {"parted_tick": session.parted_at(), "parted_areas": session.parted_in(), "replay": saved_as if saved else ""}
	_log.row(row)
	print("NetPlay: the machines parted at tick %d in %s%s" % [session.parted_at(), ", ".join(session.parted_in()), "; this side's run is saved as the replay %s" % saved_as if saved else "; this side has no replay to save (a run come into under way has no beginning here)"])


## What the line says of the run beside its counters, as facts (`OnlineWhy`'s LINE_ keys).
func _line_facts() -> Dictionary:
	var said: Dictionary = {}
	if session.parted_at() >= 0:
		said[OnlineWhy.LINE_PARTED_TICK] = session.parted_at()
		if _hosting:
			# The host's names are its own. A joining machine's came off the wire (the host's
			# PARTED): they go to its log, never to its screen.
			said[OnlineWhy.LINE_PARTED_AREAS] = session.parted_in()
	if _client != null and _client.is_catching_up():
		said[OnlineWhy.LINE_CATCHING_UP] = true
	if _hosting and _party and code != "":
		said[OnlineWhy.LINE_ROOM] = code
		said[OnlineWhy.LINE_JOINED] = _admitted()
	return said


func _say_line(said: Dictionary = {}, counters: String = "") -> void:
	events.online_line_changed.emit(said, counters)


## What a room's host shows while nobody has joined: the room's code.
func _say_room() -> void:
	_say_line({OnlineWhy.LINE_ROOM: code})


## The other machines are gone from a run that played.
func _end() -> void:
	var after: NetWhy = _why_closed(_client) if _client != null else _last_why
	_last_why = null
	_log.close()
	if _hosting and _party:
		var nobody_came: bool = _host.joined == 0
		# Their seats left; the party plays on, unrecorded, until the next machine comes.
		_host.stop(true)
		_host = null
		if _replay != null and frames.recorded() == _replay:
			frames.stop_recording()
		_replay = null
		if _handshake != null:
			if nobody_came and after != null:
				# The one that was coming in was lost on its way.
				_show(CODE, after)
			else:
				_show(CODE, NetWhy.new(OnlineWhy.PARTY_LEFT_OPEN, "the other machines left; the room is still open"))
			_say_room()
		else:
			code = ""
			_show(ENDED, NetWhy.new(OnlineWhy.PARTY_LEFT_CLOSED, "the other machines left, and the room is closed"))
			_say_line()
		return
	if _hosting:
		# The client's seats leave and the recording ends; the run plays on.
		_host.stop()
		_host = null
		_replay = null
	else:
		# Its devices stay on the seats they play on, and seat themselves again from now on.
		_client.release_devices()
		_numbered = _client.devices()
		var lost: bool = _is_lost_link()
		_client = null
		if not lost:
			way_home.forget()
		elif way_home.is_possible():
			way_home.start()
			_say_line()
			_show(RETURNING)
			return
	# The counters of a run that is over say nothing true any more.
	_say_line()
	# Why their link closed goes along, with its own facts.
	var with: Dictionary = {}
	if after != null:
		with = after.facts.duplicate()
		with[OnlineWhy.AFTER] = after.name
		_tell(after)
	_show(ENDED, NetWhy.new(OnlineWhy.GUEST_LEFT if _hosting else OnlineWhy.HOST_LEFT, "the other machine left", with))


func _fail(why: NetWhy) -> void:
	if way_home.is_on:
		# A try to come back; this machine's own copy of the run still stands.
		_let_go()
		_tell(why)
		if way_home.failed(why.name):
			if phase != RETURNING:
				_show(RETURNING)
		else:
			way_home.is_on = false
			_show(WAY_LOST, why)
		return
	if _hosting and _party and code != "":
		# The room's line goes with the room.
		_say_line()
	_let_go()
	_tell(why)
	if _hosting and _party:
		_tell_room(EventsScript.ROOM_GONE, why.name)
	_show(FAILED, why)


## What net/ has in words for `why` goes to the output: never to the screen.
func _tell(why: NetWhy) -> void:
	print("NetPlay: %s (%s)" % [why.text, why.name])


## The handshake and the session are closed, the code and the run recorded forgotten, and a
## joining machine's devices seat themselves again.
func _let_go() -> void:
	code = ""
	_replay = null
	if _handshake != null:
		_handshake.close()
		_handshake = null
	if _host != null:
		_host.stop(_party)
		_host = null
	if _client != null:
		_client.link.close()
		_client.release_devices(true)
		_client = null
		_hide_party()
	if room != EventsScript.ROOM_SHUT:
		_tell_room(EventsScript.ROOM_SHUT)


## The phase is `now`, said on the bus with why (null: nothing to say).
func _show(now: StringName, why: NetWhy = null) -> void:
	phase = now
	reason = why.name if why != null else &""
	facts = why.facts if why != null else {}
	events.online_changed.emit(phase, code, reason, facts)
