extends Node
## Two game processes on one machine, linked as two players would link them (netcode spike S4,
## docs/milestones/netcode-spike.md): the real game, its main menu's requests, the real WebRTC
## handshake and link (no STUN server: one machine), a hub run on both, each seat played by a
## script. What the unit tests cannot cover (the autoloads wired together: NetPlay, the frames
## service, the Tick, Flow, Coop) plays here, and the sessions' own hash checks say whether the
## two processes agreed. `tools/online_pair.sh` starts both and reads their lines.
##
## The main menu adds this node on the user argument `--online`, in a build or checkout that has
## tests/ (as it adds the stress run on `--stress`):
##
##     godot --headless --path . -- --online --online-role=host --ticks=600
##     godot --headless --path . -- --online --online-role=join
##
## The codes go from one process to the other through files under `user://net/` (the two share
## it), which stand for the players' copy and paste. The host plays `--ticks` ticks and leaves; the
## joining process plays until the host is gone. The lines:
##
##     ONLINE <role> <phase> <reason>        (every `online_changed`; the reason by its name)
##     ONLINE <role> ROW <the counters, JSON>   (the host's, as it leaves)
##     ONLINE <role> LINE <the counters' last line on the screen>
##     ONLINE <role> OK | FAILED: <why>      (then the process quits)
##
## **A room** (online lobby L2, docs/milestones/online-lobby.md; `tools/online_room.sh`): with
## `--signal=<the room server's address>` the two go the players' other way. The host presses
## Play (the hub, two players of its own), opens the room in the pause menu (Online) and hands over the room's
## code; the joining process, with two players of its own, joins by it through the room server
## and is put into the host's hub. The four walk onto the teleporter stone, the host's first
## player starts the run with A, and they fight it; back in the hub they do it again. The host
## passes when every hash check agreed, the joining machine held two seats and a run was started
## from the stone.
##
## **Back to the menu and in again** (`--rejoin`, both processes): the joining process goes back to
## the main menu a while into the hub, as the pause menu's "Main menu" does (`main_menu_requested`),
## and once the main menu shows joins the same room again; the host keeps its room open and starts
## no run until the machine is back. The joining process passes only when it played twice.
##
## **Leaving a run and coming back** (`--picks`, both processes): each machine's second player leaves the run under way,
## presses to join again on a pad and picks the wizard it had, which is another seat's by then. Each process passes
## only when that player plays that wizard.
##
## **Into a run under way** (`--late`, both processes): the host starts its run with its own players, fights a while, and
## only then hands its room's code over. It passes only when the joining machine's players came into that run; its
## longest frame while they came is printed. The joining machine prints how many ticks it is behind the host as it is
## seated and LATER_S seconds after (`BEHIND`), and fails when it is far behind then and not near within as long again.
##
## **A lost link** (`--drop`, with `--late`): the joining process loses its link a while into the run, without a word, and
## finds back by itself. Each process passes only when its players came into the run a second time.
##
## **At a door** (`--door`, with `--drop`): once everybody is in, the party walks to a door of the run's first room, and
## the link is lost as the party goes through it. The host passes only when the party did.
##
##     godot --headless --path . -- --online --online-role=host --signal=ws://127.0.0.1:8787/room --ticks=1500
##     godot --headless --path . -- --online --online-role=join --signal=ws://127.0.0.1:8787/room

const TickScript := preload("res://core/sim/tick.gd")
const NetPlayScript := preload("res://net/net_play.gd")
const EventsScript := preload("res://core/events/events.gd")
const PauseMenuScript := preload("res://hud/menus/pause/pause_menu.gd")
const FramesScript := preload("res://core/sim/frames.gd")

const HANDOFF: String = "user://net/"
const HOST_CODE: String = "online_runner_host.code"
const ROOM_CODE: String = "online_runner_room.code"
## A room: the players each machine brings unless told (`--players=`).
const OWN_PLAYERS: int = 2
const HUB_ROOM: String = "res://content/rooms/hub/hub.tres"
## Frames from the hub to the Online page and a moment on it.
const READ: int = 40
const JOIN_CODE: String = "online_runner_join.code"
## The host's run, in ticks, and the longest the whole thing may take, in seconds.
const TICKS: int = 600
const PATIENCE: float = 300.0
## Told to lose its runs: the host gives one up after this many of its frames in it.
const LOSE_AFTER: int = 1500
## `--picks` (each machine's second player): the pad it comes back with, and the frames of the run in which it leaves,
## presses to join again and picks its wizard.
const PICKER_PAD: int = 9
const PICKS_LEAVE: int = 200
const PICKS_JOIN: int = 400
const PICKS_PICK: int = 700
const PICK_FAILED: String = "the second player left the run, came back and did not get the wizard it picked"
## `--late`: the host's frames of its run before it hands the code over.
const LATE_AFTER: int = 600
const LATER_S: float = 10.0
## `--drop`: the joining machine's frames in the run before its link is lost.
const DROP_AFTER: int = 300
## `--door`: a run of rooms, one door after another.
const DOOR_RUN: StringName = &"chambers_long"
## `--rejoin`: the joining machine's physics frames in the hub before it goes back to the menu, and
## the menu it must be shown.
const REJOIN_AFTER: int = 120
const MAIN_MENU: String = "res://hud/menus/main_menu/main_menu.tscn"


## A player that reads nothing of the game: it walks a square, sweeps its aim and casts.
class Scripted:
	extends FrameSource
	var steps: int = 0

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		steps += 1
		frame.set_move([Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][(steps / 30) % 4] * 0.5)
		frame.aim = posmod(steps * 300, InputFrame.AIM_STEPS)
		if steps % 40 == 5:
			frame.press(0)
		frame.hold(0, steps % 90 >= 60)


## A player in a room: it walks onto the hub's stone and waits there, casting now and then; in a
## run it walks a square and fights as `Scripted` does. It reads where its wizard stands (the
## game's own copy of it here), and nothing else of the game.
class Walker:
	extends FrameSource
	var runner: Node = null
	var seat: int = 0
	var steps: int = 0

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		steps += 1
		frame.aim = posmod(steps * 300 + seat * 2000, InputFrame.AIM_STEPS)
		var wizard: Node2D = runner.call(&"wizard_of", seat) as Node2D
		if bool(runner.get(&"in_hub")) and wizard != null:
			var to: Vector2 = (runner.get(&"stone") as Vector2) + Vector2(-24.0 + 16.0 * seat, 8.0) - wizard.position
			if to.length() > 6.0:
				frame.set_move(to.normalized())
			if steps % 120 == 30 + seat * 11:
				frame.press(1)
			return
		var door: Vector2 = runner.call(&"door_ahead")
		if door != Vector2.INF and wizard != null:
			if door.distance_to(wizard.position) > 6.0:
				frame.set_move((door - wizard.position).normalized())
			return
		frame.set_move([Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][(steps / 30) % 4] * 0.5)
		if steps % 40 == 5:
			frame.press(1)
		frame.hold(1, steps % 90 >= 60)


## A room: true while the party is in the hub, and its stone's middle.
var in_hub: bool = false
var stone: Vector2 = Vector2.ZERO
## A room: true when the host gives its runs up, so the party comes back to the hub and starts the
## next (`--runs=N`: the host passes only with N runs started from the stone, each after the
## first in a recording begun anew).
var loses_runs: bool = false
var _runs_wanted: int = 1

var _hosting: bool = true
## The room server's address ("": by hand, the codes through files).
var _signal: String = ""
var _input: Node = null
var _flow: Node = null
var _opened: bool = false
var _handed_room: bool = false
## The host's frames through the pause menu to the code (`_step_menu`).
var _reading: int = 0
## A room: the runs started from the stone, the most seats the joining machine held at once, and
## the wizards last counted in the hub.
var _runs: int = 0
var _most_seats: int = 0
var _hub_wizards: int = 0
var _walkers: Array[Walker] = [null, null, null, null]
var _played: int = 0
## A room: this machine's players, and (the host's) the wizards of the whole party: its own and
## every joining machine's (`--party=`; twice its own unless told).
var _players: int = OWN_PLAYERS
var _party: int = 0
var _ticks: int = TICKS
## `--rejoin` (see the top): asked; the joining machine's way through it (0 not yet, 1 gone to the
## menu, 2 joined again), its physics frames played and the times it played; the host's: the
## machine left, and came back.
var _rejoin: bool = false
var _rejoin_state: int = 0
var _playing_frames: int = 0
var _plays: int = 0
var _guest_left: bool = false
var _guest_back: bool = false
## `--picks`: asked, this machine's frames in the run, and whether its second player plays its own wizard again.
var _picks: bool = false
var _run_frames: int = 0
var _picked_own: bool = false
## `--late`: asked, the frames of the host's run so far, and the longest frame since it handed the code over (ms).
var _late: bool = false
var _late_frames: int = 0
var _drop: bool = false
## `--door`: asked, everybody was in the run, and the party went through.
var _door: bool = false
var _all_in: bool = false
var _went: bool = false
## The seats whose players were offered their own wizard as they came back.
var _picked_back: int = 0
var _dropped: bool = false
var _longest_ms: float = 0.0
var _framed_at: int = 0
## The joining machine: the session it was seated in, how long ago, and what is said of it if it fell behind.
var _seated_in: NetClient = null
var _seated_s: float = 0.0
var _fell_behind: String = ""
var _is_far: bool = false
var _play: NetPlayScript
var _events: EventsScript
var _frames: FramesScript
var _waited: float = 0.0
var _answered: bool = false
var _joined: bool = false
var _done: bool = false
var _last_line: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--online-role="):
			_hosting = arg.trim_prefix("--online-role=") != "join"
		elif arg.begins_with("--ticks="):
			_ticks = maxi(arg.trim_prefix("--ticks=").to_int(), 1)
		elif arg.begins_with("--signal="):
			_signal = arg.trim_prefix("--signal=")
		elif arg.begins_with("--runs="):
			_runs_wanted = maxi(arg.trim_prefix("--runs=").to_int(), 1)
			loses_runs = _runs_wanted > 1
		elif arg.begins_with("--players="):
			_players = clampi(arg.trim_prefix("--players=").to_int(), 1, Replay.SEATS)
		elif arg.begins_with("--party="):
			_party = clampi(arg.trim_prefix("--party=").to_int(), 2, Replay.SEATS)
		elif arg == "--rejoin":
			_rejoin = true
		elif arg == "--late":
			_late = true
		elif arg == "--drop":
			_drop = true
		elif arg == "--door":
			_door = true
		elif arg == "--picks":
			_picks = true
	if _party == 0:
		_party = mini(_players * 2, Replay.SEATS)
	_play = get_node_or_null(^"/root/NetPlay") as NetPlayScript
	_events = EventBus.of(self)
	_frames = get_node_or_null(^"/root/Frames") as FramesScript
	if _play == null or _events == null or _frames == null:
		_finish("the NetPlay, Events or Frames autoload is missing")
		return
	# One machine: no STUN server is asked.
	_play.handshake_maker = func() -> NetHandshake: return NetRtc.new(PackedStringArray())
	_events.online_changed.connect(_on_online_changed)
	# The last counters there were: the line is cleared when the run is over.
	_events.online_line_changed.connect(func(_facts: Dictionary, counters: String) -> void: _last_line = counters if counters != "" else _last_line)
	DirAccess.make_dir_recursive_absolute(HANDOFF)
	if _signal != "":
		_ready_room()
	elif _hosting:
		DirAccess.remove_absolute(HANDOFF + HOST_CODE)
		DirAccess.remove_absolute(HANDOFF + JOIN_CODE)
		_events.online_host_requested.emit.call_deferred(0)


## A room: the handshake goes through the room server at `_signal` (one machine: no STUN server),
## this machine's players are seated, and the host presses Play.
func _ready_room() -> void:
	_input = get_node_or_null(^"/root/PlayerInput")
	_flow = get_node_or_null(^"/root/Flow")
	var room: RoomBase = load(HUB_ROOM) as RoomBase
	if _input == null or _flow == null or room == null:
		_finish("the PlayerInput or Flow autoload, or the hub, is missing")
		return
	stone = HubRules.area_of(room.places(), HubRules.ROLE_RUN_START).get_center()
	_play.room_handshake_maker = func() -> NetHandshake:
		var through := NetSignalHandshake.new(_signal)
		through.rtc_maker = func(relay: NetRelay) -> NetHandshake: return NetRtc.new(PackedStringArray(), relay)
		return through
	_events.start_stone_changed.connect(_on_stone)
	for player in _players:
		_input.call(&"add_virtual_device", player)
	if _drop:
		_events.wizard_choice_told.connect(_on_wizard_choice)
	if _hosting:
		DirAccess.remove_absolute(HANDOFF + ROOM_CODE)
		_events.room_entered.connect(_on_room_entered)
		_events.hub_requested.emit.call_deferred(0)


## The host is in its hub: its first player opens the room (once), the players' way (`_step_menu`).
func _on_room_entered(_room_id: StringName, _room: int) -> void:
	_opened = true


## The host's first player, once in the hub: Start, the pause menu's Online, and there they stay, reading the code
## aloud, until the first machine is in; then back to the game with B.
func _step_menu() -> void:
	if not _opened or _reading > READ:
		return
	var menu := get_node(^"/root/Hud").call(&"get_pause_menu") as PauseMenuScript
	if _reading == 0:
		_tap(&"pause")
	elif _reading == 20:
		get_node(^"/root/UIFocus").call(&"focus", 0, menu.button("Online"))
		_tap(&"accept")
	if _reading < READ:
		_reading += 1
	elif _play.phase == NetPlayScript.PLAYING or (_late and _play.phase == NetPlayScript.CODE):
		_reading += 1
		print("ONLINE host MENU %s" % ("open" if menu.is_open() else "shut"))
		if menu.is_open():
			_tap(&"back")
			_tap(&"pause")


func _tap(action: StringName) -> void:
	_input.call(&"send_virtual", 0, action, 1.0)
	_input.call(&"send_virtual", 0, action, 0.0)


## Where the party is; and with all four on the lit stone, the host's first player presses A.
func _on_stone(_standing: int, wizards: int, lit: bool) -> void:
	in_hub = wizards > 0
	_hub_wizards = wizards
	# With `--rejoin` no run starts until the joining machine has left and come back.
	if _rejoin and not _guest_back:
		return
	if _hosting and _late and lit and wizards == _players and _runs == 0:
		_runs += 1
		if _door:
			_events.dev_run_requested.emit(0, DOOR_RUN)
		else:
			_events.run_requested.emit(0)
	elif _hosting and lit and wizards == _party and _play.phase == NetPlayScript.PLAYING:
		_runs += 1
		_events.run_requested.emit(0)


## Back in a run, each player of the machine that lost its link picks its own wizard, waiting for it.
func _on_wizard_choice(seat: int, wizards: Array[KeptWizard]) -> void:
	if _dropped and wizards.size() > seat and wizards[seat] != null and not wizards[seat].is_kept:
		_picked_back |= 1 << seat
		_events.wizard_pick_requested.emit.call_deferred(seat, seat)


## This machine's wizard on `seat`, or null (a `Walker` asks).
func wizard_of(seat: int) -> Node2D:
	return _flow.call(&"get_wizard", seat) as Node2D


## A room: each seat this machine plays gets its scripted player (the host's own two; the seats
## the host gave the joining machine).
func _seat_walkers() -> void:
	var mine: int = 0
	if _hosting:
		mine = (1 << _players) - 1
	elif _play.session is NetClient:
		mine = (_play.session as NetClient).feed.local_seats
		var held: int = 0
		for seat in Replay.SEATS:
			held += 1 if mine & (1 << seat) != 0 else 0
		_most_seats = maxi(_most_seats, held)
	for seat in Replay.SEATS:
		if mine & (1 << seat) != 0 and _walkers[seat] == null and _input.call(&"device_of", seat) != PICKER_PAD:
			_walkers[seat] = Walker.new()
			_walkers[seat].runner = self
			_walkers[seat].seat = seat
			_frames.set_source(seat, _walkers[seat])


func _process(delta: float) -> void:
	if _done:
		return
	_waited += delta
	if _waited > PATIENCE * (4.0 if loses_runs else 1.0):
		_finish("it took longer than %d seconds (phase %s)" % [PATIENCE, _play.phase])
	elif _signal != "":
		_process_room()
		_step_behind(delta)
	elif _hosting and not _answered and _play.phase == NetPlayScript.CODE:
		var answer: String = _handed(JOIN_CODE)
		if answer != "":
			_answered = true
			_events.online_answer_requested.emit(0, answer)
	elif not _hosting and not _joined:
		var code: String = _handed(HOST_CODE)
		if code != "":
			_joined = true
			_events.online_join_requested.emit(0, code)
	elif _hosting and _play.phase == NetPlayScript.PLAYING and (_play.session as NetHost).stats.ticks >= _ticks:
		_host_leaves()


## A room: the code handed over, the joining machine joining by it, the seats played, and the
## host leaving once its ticks are played.
func _process_room() -> void:
	_seat_walkers()
	if _play.phase == NetPlayScript.PLAYING:
		_playing_frames += 1
	_step_in_run()
	if _hosting and _late and _play.phase != NetPlayScript.OFF:
		_step_late()
	if _hosting and _signal != "":
		_step_menu()
	if not _hosting and _rejoin and _rejoin_state == 0 and _play.phase == NetPlayScript.PLAYING and in_hub and _playing_frames >= REJOIN_AFTER:
		# As the pause menu's "Main menu" sends it.
		_rejoin_state = 1
		_events.main_menu_requested.emit(0)
	elif not _hosting and _rejoin_state == 1:
		var shown: Node = get_tree().current_scene
		if _play.phase == NetPlayScript.OFF and shown != null and shown.scene_file_path == MAIN_MENU:
			# Back in the main menu: the same room's code, typed again.
			_rejoin_state = 2
			_events.online_join_requested.emit(0, _handed(ROOM_CODE))
	elif not _hosting and not _joined:
		var room_code: String = _handed(ROOM_CODE)
		if room_code != "":
			_joined = true
			_events.online_join_requested.emit(0, room_code)
	elif _hosting and _play.phase == NetPlayScript.PLAYING and _room_done():
		_most_seats = 0
		var theirs: int = (_play.session as NetHost).guest_seats()
		for seat in Replay.SEATS:
			_most_seats += 1 if theirs & (1 << seat) != 0 else 0
		_host_leaves()


## `--late`: the code goes out once the run was fought a while, and the host's frames are timed from there.
func _step_late() -> void:
	var now: int = Time.get_ticks_usec()
	if _handed_room:
		_longest_ms = maxf(_longest_ms, (now - _framed_at) / 1000.0)
	_framed_at = now
	if _handed_room or in_hub or _runs == 0 or wizard_of(0) == null:
		return
	_late_frames += 1
	if _late_frames == LATE_AFTER:
		_handed_room = true
		_hand(ROOM_CODE, _play.code)


## The joining machine: how far behind the host it is as it is seated, and a while later.
func _step_behind(delta: float) -> void:
	var client: NetClient = _play.session as NetClient
	if client == null or not client.is_here() or not client.is_playing():
		return
	if client != _seated_in:
		_seated_in = client
		_seated_s = 0.0
		_is_far = false
		print("ONLINE join BEHIND %d ticks as it is seated" % client.behind())
		return
	var before: float = _seated_s
	_seated_s += delta
	if before < LATER_S and _seated_s >= LATER_S:
		print("ONLINE join BEHIND %d ticks %d s later" % [client.behind(), roundi(LATER_S)])
		_is_far = client.behind() > NetClient.FAR
	if not _is_far:
		return
	# A run set off for just then: its world is made here later than there, and what that cost is caught up on.
	if client.behind() <= NetClient.NEAR:
		_is_far = false
		print("ONLINE join BEHIND %d ticks %d s after it was seated: caught up" % [client.behind(), roundi(_seated_s)])
	elif _seated_s >= LATER_S * 2.0:
		_is_far = false
		_fell_behind = "it was still %d ticks behind %d s after it was seated" % [client.behind(), roundi(_seated_s)]


## A room's run under way, this machine's part in it: with `--runs` the host gives it up after a while; with `--picks`
## the second player leaves, presses to join again on a pad and picks the wizard it had.
func _step_in_run() -> void:
	if in_hub or _play.phase != NetPlayScript.PLAYING or wizard_of(0) == null:
		_run_frames = 0
		return
	_run_frames += 1
	if _door:
		_step_door()
	if _drop and not _hosting and not _dropped and (_doors().chosen != ChamberDoors.NONE if _door else _run_frames == DROP_AFTER):
		_dropped = true
		print("ONLINE join DROPS its link%s" % (" at the door" if _door else ""))
		_play.session.link.close()
	if _hosting and loses_runs and _runs < _runs_wanted and _run_frames == LOSE_AFTER:
		_events.run_give_up_requested.emit(0)
	if not _picks:
		return
	var had: int = _players - 1 if _hosting else _party - 1
	match _run_frames:
		PICKS_LEAVE:
			_frames.set_source(had, null)
			_walkers[had] = null
			_input.call(&"leave", had)
		PICKS_JOIN:
			var press := InputEventJoypadButton.new()
			press.device = PICKER_PAD
			press.button_index = JOY_BUTTON_A
			press.pressed = true
			_input.call(&"handle_event", press)
		PICKS_PICK:
			_events.wizard_pick_requested.emit(int(_input.call(&"player_of", PICKER_PAD)), had)
	if _run_frames > PICKS_PICK:
		_picked_own = _input.call(&"player_of", PICKER_PAD) == had and wizard_of(had) != null


## The run's doors, in this machine's game.
func _doors() -> ChamberDoors:
	return _flow.get(&"chamber_doors") as ChamberDoors


## The middle of the door the party is to walk to, or INF for none (a `Walker` asks).
func door_ahead() -> Vector2:
	var doors: ChamberDoors = _doors()
	if not _door or not _all_in or not doors.is_on() or doors.moved_on() or doors.doors_here().is_empty():
		return Vector2.INF
	return doors.zone_of(doors.doors_here()[0]).get_center()


func _step_door() -> void:
	var here: int = 0
	for seat in Replay.SEATS:
		here += 1 if wizard_of(seat) != null else 0
	_all_in = _all_in or here == _party
	if _all_in and not _went and _doors().moved_on():
		_went = true
		print("ONLINE %s WENT through the door into room %d, %d wizards along" % [_role(), _doors().room, here])


## A room's host is done: its ticks are played (counted through every recording), and with
## `--runs` the runs were started and the last has played a while.
func _room_done() -> bool:
	_played += 1
	if loses_runs:
		return _runs >= _runs_wanted and (_play.session as NetHost).stats.ticks >= 240 and in_hub == false
	return (_play.session as NetHost).stats.ticks >= _ticks


func _on_online_changed(phase: StringName, code: String, reason: StringName, facts: Dictionary) -> void:
	print("ONLINE %s %s %s%s" % [_role(), phase, reason, "" if facts.is_empty() else " %s" % facts])
	# Why it failed, for this script's last line.
	var note: String = String(reason) if reason != &"" else "it failed, with no reason given"
	if _signal != "":
		match phase:
			NetPlayScript.CODE:
				if _late and not _handed_room:
					pass  # `_step_late` hands it over.
				elif not _handed_room:
					_handed_room = true
					_hand(ROOM_CODE, code)
				elif _hosting:
					# The joining machine left; the room is open for it again.
					_guest_left = true
			NetPlayScript.PLAYING:
				_plays += 1
				_guest_back = _guest_back or _guest_left
			NetPlayScript.FAILED:
				_finish(note)
			NetPlayScript.ENDED, NetPlayScript.WAY_LOST:
				if not _hosting:
					_finish("")
		return
	match phase:
		NetPlayScript.CODE:
			if reason == &"":
				_hand(HOST_CODE if _hosting else JOIN_CODE, code)
		NetPlayScript.PLAYING:
			# This machine's seat plays by script from here.
			_frames.set_source(0 if _hosting else NetHost.SEAT, Scripted.new())
		NetPlayScript.FAILED:
			_finish(note)
		NetPlayScript.ENDED:
			if not _hosting:
				_finish("")


## The host played its ticks: its counters are judged, and the process ends (the link with it).
func _host_leaves() -> void:
	var host: NetHost = _play.session as NetHost
	var stats: NetStats = host.totals()
	print("ONLINE host ROW %s" % JSON.stringify(stats.row()))
	var why: String = ""
	# Told to lose its runs, each run is two recordings (the hub, the run), and each ends within a check's window.
	var lost: int = 2 * _runs_wanted if loses_runs else 0
	# Who came late has only checks of the ticks sent it (and its first window is cut).
	var checked: int = mini(_ticks, stats.sent) if _late else _ticks
	if _late:
		lost *= 2
	if host.parted_tick >= 0:
		why = "the two parted at tick %d in %s" % [host.parted_tick, ", ".join(host.parted_areas)]
	elif stats.checks < checked / NetChecks.EVERY - 2 - lost:
		why = "only %d hash checks came back in %d ticks" % [stats.checks, _ticks]
	elif stats.read_bytes == 0 or (not loses_runs and stats.stood_in >= stats.ticks * maxi(_most_seats, 1)):  # With `--runs` the ticks are the last recording's alone.
		why = "the client's frames never arrived"
	elif _signal != "" and _most_seats != _party - _players:
		why = "the joining machines hold %d seats, not %d" % [_most_seats, _party - _players]
	elif _rejoin and not _guest_back:
		why = "the joining machine never came back after it left for the main menu"
	elif _signal != "" and _runs < _runs_wanted:
		why = "%d run(s) started from the stone, not %d (%d wizards in the hub)" % [_runs, _runs_wanted, _hub_wizards]
	elif _picks and not _picked_own:
		why = PICK_FAILED
	elif _door and not _went:
		why = "the party never went through the door"
	elif _drop and host.joined < 2 and not _guest_left:
		why = "the joining machine never lost its link"
	if _signal != "":
		print("ONLINE host ROOM %d run(s) from the stone, %d seats on %d joining machine(s)" % [_runs, _most_seats, host.guests.size()])
	if _late:
		print("ONLINE host LONGEST %.1f ms, its longest frame while the others came in and since" % _longest_ms)
	for guest in host.guests:
		guest.say_bye()
		guest.link.close()
	_finish(why)


func _finish(why: String) -> void:
	if _done:
		return
	_done = true
	if not _hosting and _play != null and why == "":
		# The joining side: it must have played the host's run.
		if _frames.ticks < 60:
			why = "the client's game never ran"
		elif _signal != "" and _most_seats != _players:
			why = "this machine held %d seats, not %d" % [_most_seats, _players]
		elif _picks and not _picked_own:
			why = PICK_FAILED
		elif _fell_behind != "":
			why = _fell_behind
		elif _drop and _picked_back == 0:
			why = "its players were not offered their own wizards as they came back"
		elif _drop and _plays < 2:
			why = "it did not come back after its link was lost"
		elif _rejoin and (_rejoin_state < 2 or _plays < 2):
			why = "it did not play again after the main menu (step %d, played %d time(s))" % [_rejoin_state, _plays]
	print("ONLINE %s LINE %s" % [_role(), _last_line])
	print("ONLINE %s %s" % [_role(), "OK" if why == "" else "FAILED: " + why])
	# The tick's thread first, as whoever quits by code does: its steps may be open, and the tree goes with them.
	(get_node(^"/root/Tick") as TickScript).end_thread()
	get_tree().quit(0 if why == "" else 1)


func _role() -> String:
	return "host" if _hosting else "join"


func _hand(file_name: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(HANDOFF + file_name + ".part", FileAccess.WRITE)
	if file == null:
		_finish("user://net/ cannot be written")
		return
	file.store_string(text)
	file.close()
	# Whole or not there: the other process never reads half a code.
	DirAccess.rename_absolute(HANDOFF + file_name + ".part", HANDOFF + file_name)


func _handed(file_name: String) -> String:
	if not FileAccess.file_exists(HANDOFF + file_name):
		return ""
	return FileAccess.get_file_as_string(HANDOFF + file_name)
