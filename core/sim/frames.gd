extends Node
## The input frames (online-ready N2, docs/milestones/online-ready.md; the autoload "Frames"): the
## one input path. At the start of every tick it hands each seat 0-3 its `InputFrame`, and the
## simulation takes input from nothing else: a `PlayerController` builds its actor's intent from
## `frame_of(seat)`. Devices, bots and replays all produce frames, and later the network will;
## the game never knows which.
##
## - **The tick's start:** the Tick autoload (core/sim/tick.gd) calls `tick` first in every tick,
##   also while the game is stopped or held (a command still arrives then).
## - **A tick that stands still** (online-ready N4: the game stopped or held; the Tick calls
##   `stood`): its presses carry to the next tick that steps, ORed into its frames, so a tap during a
##   downed wizard's stop is not lost. The recording keeps each tick's own frames; a replay carries
##   them the same way, its stops being the game's state. A stop that wants none of them carried (a
##   boss's intro) drops them as it ends (`drop_presses`).
## - **Where a frame comes from**, per seat: the replay being played (`play`); else the seat's
##   source (`set_source`: a bot, a `FrameSource`); else its device through the local input layer
##   (`LocalInput`: the walk, the aim with the mouse turned into a direction from the seat's aim
##   pivot, the buttons, captured); else nothing (a cleared frame). The pivot (the hand the seat's
##   wizard aims from) is told by whoever drives the seat (`set_aim_pivot`: its PlayerController),
##   so the input layer knows no body.
## - **Commands:** the HUD's requests (core/events, `command_sink`) and the seat's device joining
##   or leaving go into the seat's next frame, and the frame's commands apply when its tick starts,
##   seat by seat, in the order they were sent (`EventsScript.apply_command`).
## - **Seats** (who plays: `seat_joined`, `seat_left`, heard by Coop; `joined_seats`, read by Flow
##   at a run's start): the simulation's, sent from here only, never from a device. Offline a seat
##   joins and leaves as its device does (and the frame tells a recording when); while a replay
##   plays, as the replay's frames say, at their tick's start, whatever this machine's devices do
##   meanwhile (a pad plugged in during a replay, or an online client's own seat leaving and
##   joining again, changes nothing until the replay says so). A replay's seats get virtual
##   devices for the HUD (given back when it ends), but a live replay's local seats keep this
##   machine's own. A source never seats: a JOIN or LEAVE it writes is dropped (`FrameSource`).
## - **Replays:** `record(start, starter)` starts a run and records every tick's frames (the seats
##   joined, or with a command) into a `Replay`, `stop_recording` hands it over; `play(replay)`
##   joins its seats, starts its run the same way and feeds its frames, one a tick, until they run
##   out (live input and commands are dropped meanwhile): the game's stops are part of its state
##   (N4), so it stands still where the recording did. The replay on the deck is a `ReplayTape`
##   (core/sim/replay_tape.gd). A source set while a replay plays is still asked each tick
##   and its frame dropped: a bot reads the game through queries that fill the services' caches
##   (the projectile manager's threat grid and target table), which count as state and change the
##   next step, so a bot's run replays exactly only with the bot watching again (docs/DECISIONS.md,
##   2026-11-05). A person's input reads nothing of the game but where the hand is.
## - **A live replay** (`play_live`; netcode spike S1, docs/milestones/netcode-spike.md): a replay
##   that grows while it plays, the online client's, fed by a `LiveFeed` (core/sim/live_feed.gd).
##   The Tick calls `begin_step` first in every physics step: the feed's `pump` adds the ticks that
##   arrived, the seats whose input is this machine's (the feed's `local_seats`) build their frame
##   from their source or device, with their commands, and hand it to the feed's `send` (one a
##   step, also while the replay waits: the other machine hears this one at its own pace), and the
##   step runs as many ticks as the feed paces (none while no tick is there: the picture holds).
##   The replay's frames are the game's: a local seat's frame is never used here. It ends once its
##   feed is closed and it is played out. Frames knows no network.
## - **A replay's end:** at the start of the step (or tick) after its last tick, so its last tick
##   steps with the replay's seats as every tick before.
## - **A run's start** (`next_run_seed`, `next_run_rules`; the Tick asks at `begin_run`): the seed
##   and rules of the replay on the deck, else a random seed and this machine's rules
##   (`SessionRules.machine()`, changed by the "Max shots" setting, `projectile_cap_changed`, and
##   the "Pause on big hits" setting, `hit_stop_changed`, the tick rate's switch, `sim_rate_changed`, and read
##   from the saved settings as the game starts,
##   `settings`, `SessionRules.take_saved`). Online
##   (later), the host's come in here too, beside its inputs. What the run takes along from the play
##   before it (`next_run_party`, core/sim/party_loadout.gd: each seat's player loadout) is the same: the
##   replay's, else what the game says it would take now (`set_party_source`); a recording begun
##   writes the game's into its header, so the machines that play it start with what only this one had.
##   The run's kind (the rule `run`, `next_run_kind`; chamber runs CH1c) is the game's to say
##   (`set_run_source`), never this machine's: into a recording's header as it begins, which the first
##   run it starts takes; a later run of it (from the hub's circle) takes what the game says then.
##   What lies on the ground (`next_run_ground`, core/sim/ground_loadout.gd: the room and its items;
##   items I6) goes the same way (`set_ground_source`), and so do the save flags the run plays by
##   (`next_run_unlocks`, core/sim/run_unlocks.gd: the host's unlocks, run generation RG6;
##   `set_unlocks_source`), which the Tick hands the run (`Sim.unlocks`). The meta progression the run
##   plays by (`next_run_meta`, core/sim/run_meta.gd, meta progression MP3a: the host's save's meta,
##   `set_meta_source`) goes the same way, into the header by its ids' places in the content's index
##   (`RunMeta.index_of`), with one more way in: the meta the hub's owner holds now (`hold_meta`,
##   Progression's after each change in the hub), which a run started meanwhile takes before the
##   header's, so what was bought a moment ago is in a run from the circle. A recording or a replay
##   begun drops what was held (its header is the hub's start again), and so do a run begun anew by
##   the game (`restart`: the hub again) and the main menu.
##
## - **A run begun anew by the game** (`restart`; online lobby, docs/milestones/online-lobby.md): the
##   game itself asks for a run's start (a party back in its hub after a run). It is sent at the
##   start of the next physics step, never inside a tick, so every machine starts it between the
##   same two ticks. With a run being recorded, a new recording begins there (`recorded_anew`):
##   a recording is one stretch from a run's start, and whoever sends it on (net/) sends the new
##   one. A replay played from a file ends there and the game goes on by itself; a live replay
##   waits for its feed to bring the next recording (`play_live` again, which `begin_step` takes
##   in its stride).
## - **Back to the main menu** (`main_menu_requested`): this machine's own leaving, never a command.
##   What is recorded or played ends there, and a run asked for by `restart` is forgotten.
##
## Nothing here allocates per tick, but a command (an array) and a recorded tick (its bytes).

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const SEATS: int = 4

## The run that is recorded began anew (`restart`): `replay` is the recording it goes into now.
signal recorded_anew(replay: Replay)

## How a machine that comes into a run starts its own game, before the run's state takes its place.
const JOINS_BY: StringName = &"hub_requested"
## `play_from`: the replay is another build's, or of other content.
const REFUSED: String = "another game's"

## The services. Only tests set these, before adding the node; otherwise the autoloads are used.
var events: EventsScript = null
var input: InputManagerScript = null
var registry: RegistryScript = null
## The machine's settings file whose rules it reads as it is made (`SessionRules.take_saved`): the
## game's own (`SettingsFile`) for the Frames autoload when null; a test's, or none for a test's
## frames service.
var settings: SettingsFile = null
## The Tick's `settle` (core/sim/tick.gd, perf plan T4-11j), handed by the Tick as it is ready:
## what this service does on the main thread that seats or unseats a player or starts or ends a run
## (a device joined or left, `record`, `play`, `stop_playing`, `stop_recording`, the main menu)
## first waits for a tick whose steps run beside the frame on the tick's own thread, and closes it,
## so its listeners (Coop, Flow) meet the game between ticks, as on one thread. Every such sender
## (a pad dropping in, the HUD's run requests through the input manager, the online host's guests)
## comes through here. Invalid with no Tick (a test's own service): nothing to wait for.
var settle_tick: Callable = Callable()
## Whether the Tick starts its tick (the game). A test that ticks it by hand (`tick`) turns it off.
var auto_tick: bool = true
## Ticks started since the game began.
var ticks: int = 0
## Only tests set this: the mouse's point in the world, instead of the viewport's (INF: the viewport's).
var mouse_world_override: Vector2 = Vector2.INF

## The frames of the tick in progress, by seat (four, reused).
var _frames: Array[InputFrame] = []
## While a live replay plays: the frames this machine's seats built this physics step, by seat
## (four, reused), handed to its feed.
var _built: Array[InputFrame] = []
## Per seat: the local input layer over its device.
var _local: Array[LocalInput] = []
## Per seat: what fills its frame instead of its device, or null.
var _sources: Array[FrameSource] = [null, null, null, null]
## Per seat: the commands sent since the last tick's start, each `[name, args...]`.
var _pending: Array[Array] = [[], [], [], []]
## The seats whose devices move as the next tick starts (`seat_move_requested`): from x to y.
var _moves: Array[Vector2i] = []
## Moves the player of one seat to another where another machine plays either (`seat_mover`: from, to), or
## invalid: nobody moves. Whoever fills those seats' frames knows whose they are (net/'s host).
var seat_mover: Callable = Callable()
## The replay being recorded or played, or null.
var _tape: ReplayTape = null
## While a replay plays: the seats whose virtual device it added (a bit each), to give back.
var _mirrored: int = 0
## Per seat: where the seat aims from (`set_aim_pivot`: a world point, INF for none), or invalid.
var _pivots: Array[Callable] = [Callable(), Callable(), Callable(), Callable()]
## The frame a source watching a replay fills, dropped.
var _watched: InputFrame = InputFrame.new()
## Per seat: the presses of the ticks that stood still since the last tick that stepped (`stood`).
var _carried: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## A run's start the game asked for (`restart`), sent at the next step's start: the start and
## the seat it is for (empty: none).
var _restart: Array = []
## The seats joined as the last tick recorded was built (a bit each), for the ticks that hold it on.
var _seats_held: int = 0
## Says what a run that starts now takes along (`set_party_source`: returns a PartyLoadout), or invalid:
## nothing.
var _party_source: Callable = Callable()
## Says which run the game would start now (`set_run_source`: returns a `SessionRules.run`), or invalid: 0.
var _run_source: Callable = Callable()
## Says what lies on the ground now (`set_ground_source`: returns a GroundLoadout), or invalid: nothing.
var _ground_source: Callable = Callable()
## Says which save flags are unlocked now (`set_unlocks_source`: returns a RunUnlocks), or invalid: none.
var _unlocks_source: Callable = Callable()
## Says what meta progression the save holds now (`set_meta_source`: returns a RunMeta), or invalid:
## `RunMeta.everything()`.
var _meta_source: Callable = Callable()
## The saved run chosen to go on (`run_checkpoint_chosen`), until its start takes it; null: none.
var _checkpoint: RunCheckpoint = null
## The meta the hub's owner holds now (`hold_meta`), which the next run takes first; null: none held.
var _held_meta: RunMeta = null
## The random seed dealt already for the run that starts next (`seed_ahead`); -1: none.
var _seed_ahead: int = -1


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for seat in SEATS:
		var frame := InputFrame.new()
		frame.seat = seat
		_frames.append(frame)
		var built := InputFrame.new()
		built.seat = seat
		_built.append(built)
		_local.append(LocalInput.new())


func _ready() -> void:
	if events == null:
		events = EventBus.of(self)
	if input == null:
		input = get_node_or_null("/root/PlayerInput") as InputManagerScript
	if registry == null:
		registry = get_node_or_null("/root/Registry") as RegistryScript
	if settings == null and get_node_or_null(^"/root/Frames") == self:
		settings = SettingsFile.new()
	if settings != null:
		# This machine's saved settings that are rules, read as the game starts, so the first run
		# plays by them whenever the pause menu is bound (the owner, 2026-12-14).
		SessionRules.take_saved(settings)
	if events == null:
		push_warning("Frames: the Events autoload is missing, so commands apply as they are sent.")
		return
	events.command_sink = _on_command
	events.device_joined.connect(_on_device_joined)
	events.device_left.connect(_on_device_left)
	events.projectile_cap_changed.connect(_on_machine_cap)
	events.hit_stop_changed.connect(_on_machine_hit_stop)
	events.sim_rate_changed.connect(_on_machine_sim_rate)
	events.main_menu_requested.connect(_on_main_menu_requested)
	events.run_checkpoint_chosen.connect(_on_run_checkpoint_chosen)
	events.seat_move_requested.connect(_on_seat_move_requested)


func _exit_tree() -> void:
	if events != null and is_instance_valid(events) and events.command_sink == Callable(self, &"_on_command"):
		events.command_sink = Callable()


## Seat `seat`'s frame for the tick in progress (null for a seat outside 0-3). Read only.
func frame_of(seat: int) -> InputFrame:
	return _frames[seat] if seat >= 0 and seat < SEATS else null


## Fill seat `seat`'s frames from `source` instead of its device (null: its device again).
func set_source(seat: int, source: FrameSource) -> void:
	if seat >= 0 and seat < SEATS:
		_sources[seat] = source


func source_of(seat: int) -> FrameSource:
	return _sources[seat] if seat >= 0 and seat < SEATS else null


## Seat `seat` aims its mouse from `pivot()` (a world point; INF for none): its wizard's hand. An
## invalid Callable: from nowhere (the mouse gives no aim).
func set_aim_pivot(seat: int, pivot: Callable) -> void:
	if seat >= 0 and seat < SEATS:
		_pivots[seat] = pivot


## The saved run that the start under way (`Replay.CONTINUES`) goes on from: the replay's on the deck (its
## header), else the one chosen, given once. Null: none.
func take_run_checkpoint() -> RunCheckpoint:
	var chosen: RunCheckpoint = _checkpoint
	_checkpoint = null
	if _tape == null:
		return chosen
	if _tape.replay.checkpoint_bytes.is_empty():
		return null
	var read := RunCheckpoint.new()
	return read if read.decode(_tape.replay.checkpoint_bytes) == "" else null


func _on_run_checkpoint_chosen(checkpoint: RunCheckpoint) -> void:
	_checkpoint = checkpoint


## The seed of the run that starts next (the Tick's `begin_run`): the replay's on the deck, else
## random.
func next_run_seed() -> int:
	if _tape != null:
		return _tape.next_run_seed()
	var dealt: int = _seed_ahead if _seed_ahead >= 0 else SimSeed.fresh()
	_seed_ahead = -1
	return dealt


## The seed `next_run_seed` will answer, asked before the run starts (what is made ahead for it): a random
## one is dealt now and kept for it.
func seed_ahead() -> int:
	if _tape != null:
		return _tape.seed_ahead()
	if _seed_ahead < 0:
		_seed_ahead = SimSeed.fresh()
	return _seed_ahead


## The rules of the run that starts next: the replay's on the deck, else this machine's (a copy).
## Its kind is `next_run_kind`'s, asked as the run starts (`next_run_seed` counted it already, so the
## tape's first run is the one starting).
func next_run_rules() -> SessionRules:
	if _tape == null:
		return _machine_rules()
	var rules: SessionRules = _tape.run_rules()
	if _tape.runs > 1:
		rules.run = _run_now()
	return rules


## The kind of the run that starts next (`SessionRules.run`), asked before it starts (Flow checks that
## the run can be made): the replay's on the deck for the first run it starts, else the game's now.
func next_run_kind() -> int:
	return _tape.replay.rules.run if _tape != null and _tape.first_run_ahead() else _run_now()


## Which run the game would start now, as it says it (`source()` returns a `SessionRules.run`; Flow
## gives it): read when a recording begins (its header) and as a run starts that no header speaks for.
## An invalid Callable: 0, none said.
func set_run_source(source: Callable) -> void:
	_run_source = source


func _run_now() -> int:
	return clampi(_run_source.call() as int, 0, SessionRules.MAX_RUN) if _run_source.is_valid() else 0


## This machine's rules for a run that starts now (a copy), with the game's kind of run.
func _machine_rules() -> SessionRules:
	var rules: SessionRules = SessionRules.machine().copy()
	rules.run = _run_now()
	return rules


## What a run that starts now takes along from the play before it, as the game says it
## (`source()` returns a PartyLoadout; Flow gives it): read when a recording begins (its header) and
## by `next_run_party` with no replay on the deck. An invalid Callable: nothing.
func set_party_source(source: Callable) -> void:
	_party_source = source


## What the run that starts next takes along (a copy): the replay's on the deck (its header), else
## what the game says it would take now.
func next_run_party() -> PartyLoadout:
	if _tape != null:
		return _tape.replay.party.copy()
	return _party_now()


## What lies on the ground now, as the game says it (`source()` returns a GroundLoadout; the Items
## area gives it): read when a recording begins (its header) and by `next_run_ground` with no replay
## on the deck. An invalid Callable: nothing.
func set_ground_source(source: Callable) -> void:
	_ground_source = source


## What lies on the ground as the run that starts next begins (a copy): the replay's on the deck
## (its header; only into the first run it starts: `ReplayTape.run_ground`), else what the game says
## lies there now.
func next_run_ground() -> GroundLoadout:
	if _tape != null:
		return _tape.run_ground()
	return _ground_now()


## Which save flags are unlocked now on this machine, as the game says it (`source()` returns a
## RunUnlocks; the Run area gives it, from this machine's save; run generation RG6): read when a
## recording begins (its header) and by `next_run_unlocks` with no replay on the deck. An invalid
## Callable: none.
func set_unlocks_source(source: Callable) -> void:
	_unlocks_source = source


## The save flags the run that starts next plays by (a copy): the replay's on the deck (its header:
## the host's save, never this machine's when it plays another's), else this machine's now.
func next_run_unlocks() -> RunUnlocks:
	if _tape != null:
		return _tape.replay.unlocks.copy()
	return _unlocks_now()


## What meta progression this machine's save holds now, as the game says it (`source()` returns a
## RunMeta; the Run area gives it, `meta_now`, with only the ids the content has; meta progression
## MP3a): read when a recording begins (its header) and by `next_run_meta` with nothing held and no
## replay on the deck. An invalid Callable: `RunMeta.everything()` (a game with no save: tests, bots).
func set_meta_source(source: Callable) -> void:
	_meta_source = source


## The meta the hub's owner holds now (`meta`, a copy taken; null: none): Progression's, after each
## change of the hub's ledger (a purchase, a pact, a perk), so a run that starts from the circle takes
## it (`next_run_meta`) as it takes the header's otherwise. The simulation calls it in its steps, so
## it is the same on every machine and in a replay. Not saved in a snapshot: the holder holds again
## after a restore (its `rebuild_derived`). Dropped as a recording or a replay begins.
func hold_meta(meta: RunMeta) -> void:
	_held_meta = meta.copy() if meta != null else null


## The meta progression the run that starts next plays by (a copy): what the hub's owner holds now
## (`hold_meta`), else the replay's on the deck (its header: the host's save as the hub took it, never
## this machine's when it plays another's), else this machine's now.
func next_run_meta() -> RunMeta:
	if _held_meta != null:
		return _held_meta.copy()
	if _tape != null:
		var replay: Replay = _tape.replay
		# The content's index is worked out only for a header not read yet.
		var header: RunMeta = replay.meta_of(PackedStringArray() if replay.meta_known() else RunMeta.index_of(registry))
		return header if header != null else RunMeta.new()
	return _meta_now()


func _meta_now() -> RunMeta:
	var made: RunMeta = _meta_source.call() as RunMeta if _meta_source.is_valid() else RunMeta.everything()
	return made.copy() if made != null else RunMeta.everything()


func _unlocks_now() -> RunUnlocks:
	var made: RunUnlocks = _unlocks_source.call() as RunUnlocks if _unlocks_source.is_valid() else null
	return made.copy() if made != null else RunUnlocks.new()


func _ground_now() -> GroundLoadout:
	var made: GroundLoadout = _ground_source.call() as GroundLoadout if _ground_source.is_valid() else null
	return made if made != null else GroundLoadout.new()


func _party_now() -> PartyLoadout:
	var made: PartyLoadout = _party_source.call() as PartyLoadout if _party_source.is_valid() else null
	return made if made != null else PartyLoadout.new()


## A tick starts: every seat's frame is built (or read from the replay played), recorded, and its
## commands applied. `delta` is the tick's length in seconds.
func tick(delta: float) -> void:
	# Whoever ticks by hand, with no `begin_step`: the run the game asked for starts here.
	if not _restart.is_empty():
		_begin_anew()
	ticks += 1
	# A replay played out ended with its last tick: this one is the game's own.
	if is_playing() and _tape.is_done():
		stop_playing()
	if is_playing():
		_read_replay(delta)
	else:
		_move_seats()
		_build(delta)
		if _tape != null:
			_tape.record_tick(_frames, _recorded_seats())
			_seats_held = _device_seats()
		_apply()
	for seat in SEATS:
		if _carried[seat] != 0:
			_frames[seat].pressed_bits |= _carried[seat]
			_carried[seat] = 0
	_mask_held_through()


## Whether a late frame's further ticks may hold on the frames of its first (`repeat_tick`): not while a
## replay plays (its frames say all), a run waits to begin, the frames are ticked by hand, or a seat's source
## is asked at each tick (`FrameSource.repeats`). The main thread's, between ticks.
func may_repeat() -> bool:
	if not auto_tick or is_playing() or not _restart.is_empty():
		return false
	for source: FrameSource in _sources:
		if source != null and not source.repeats():
			return false
	return true


## Whether the frames as they stand are the ones to hold on: not while a staff button is held through a stop
## (`_mask_held_through` took it out of them).
func may_go_on() -> bool:
	return Sim.found(self).held_through.count(0) == SEATS


## A further tick of a late frame (the Tick's row, on the tick's thread): the devices were last read as the
## frame began, so each seat's frame is the tick's before, held on: its walk, aim and held buttons, no press
## (it was the first tick's) and no command. A press or a command since is the next `tick`'s. Recorded as any
## tick, so a replay plays it as it was.
func repeat_tick(delta: float) -> void:
	ticks += 1
	for seat in SEATS:
		var frame: InputFrame = _frames[seat]
		frame.pressed_bits = 0
		if not frame.commands.is_empty():
			frame.commands.clear()
		_local[seat].held_on(delta)
	if _tape != null:
		_tape.record_tick(_frames, _seats_held)


## A physics step starts (the Tick, before any of its ticks; `delta` is a step's length): returns
## how many ticks it runs. 1, but while a live replay plays its feed is pumped, this machine's
## seats' frames are built and sent, and then none runs while no tick is there and the feed paces
## the rest (see the class doc). A replay played out (a live one: and closed) ends here. Call it
## once a step: it reads the feed.
func begin_step(delta: float) -> int:
	if not _restart.is_empty():
		_begin_anew()
	if not is_live():
		if is_playing() and _tape.is_done():
			stop_playing()
		return 1
	var tape: ReplayTape = _tape
	tape.feed.pump()
	if tape != _tape:
		# The feed stopped it (a link that closed), or began the next recording (the host's run
		# began anew): that one is played from here.
		if not is_live():
			return 1
		tape = _tape
	if tape.is_done():
		stop_playing()
		return 1
	for seat in SEATS:
		if tape.is_local(seat):
			_build_seat(seat, _built[seat], delta)
			tape.feed.send(tape.at, _built[seat])
			if tape != _tape:
				return 1
	return tape.ticks_due()


## This machine leaves what it plays for the main menu (`main_menu_requested`): what it records or
## plays ends, and a run the game asked for and not yet begun (`restart`) never begins. The seats'
## commands still waiting are kept: the pause menu's own closing is one, and the game must not stay
## stopped under the menu.
func _on_main_menu_requested(_player: int) -> void:
	_checkpoint = null
	# Before the owed tick's close, nothing of the run may stop (`after_tick`'s listeners read it).
	_settle()
	_restart = []
	_held_meta = null
	stop_recording()
	stop_playing()


## The game asks for a run's start itself (one of `Replay.STARTS`, for seat `starter`): sent at
## the start of the next physics step (see the top, "A run begun anew by the game"). Whoever asks
## has ended its run first (it is idle until then).
func restart(start: StringName, starter: int) -> void:
	_restart = [start, starter]


## The run the game asked for (`restart`) starts: recorded anew, after a replay from a file, or
## plainly; a live replay's next recording is its feed's to bring.
func _begin_anew() -> void:
	# A live replay's next recording is its feed's to bring (`play_live` then takes this start's
	# place). Kept meanwhile: with the feed gone before it came, the replay ends and the game
	# starts the run itself, as after any replay.
	if is_live():
		return
	var start: StringName = _restart[0]
	var starter: int = _restart[1]
	_restart = []
	# The hub begun anew takes the save again (its holder holds afresh from the new start).
	_held_meta = null
	if is_playing():
		stop_playing()
		_send_start(start, starter)
	elif is_recording():
		recorded_anew.emit(record(start, starter))
	else:
		_send_start(start, starter)


## The tick just started stands still (the Tick, N4): its frames' presses wait for the next tick
## that steps.
func stood() -> void:
	for seat in SEATS:
		_carried[seat] |= _frames[seat].pressed_bits


## The presses carried through the ticks that stood still (`stood`), and this tick's own, are dropped:
## a stop that ends by a command (a boss's intro, docs/milestones/boss-intro.md) lets the game go
## without a staff pressed meanwhile casting on the first tick that steps. Called by the simulation
## while a tick's commands apply (or in its steps), so it happens on the same tick on every machine and
## in a replay; the recording keeps the frames as they were built. A staff button still held is not
## held for the game until it is let go (`Sim.held_through`, the game's state).
func drop_presses() -> void:
	_carried.fill(0)
	var game: Sim = Sim.found(self)
	for seat in SEATS:
		_frames[seat].pressed_bits = 0
		# Taken out of the frames by `_mask_held_through`, at this tick's start's end or the next's.
		game.held_through[seat] |= _frames[seat].held_bits


## The staff buttons held through a stop's end stay out of the frames until each is let go
## (`Sim.held_through`).
func _mask_held_through() -> void:
	var game: Sim = Sim.found(self)
	for seat in SEATS:
		var masked: int = game.held_through[seat]
		if masked == 0:
			continue
		var frame: InputFrame = _frames[seat]
		var still: int = masked & frame.held_bits
		frame.held_bits &= ~still
		frame.pressed_bits &= ~still
		game.held_through[seat] = still


## Start a run by `start` (one of `Replay.STARTS`) for seat `starter` and record it from its first
## tick. Returns the replay it records into (it grows each tick until `stop_recording`). The run's
## seed is `run_seed`, or a random one when it is 0 (the platform runs, N2b, pick theirs, so every
## platform plays the same run).
func record(start: StringName, starter: int, run_seed: int = 0) -> Replay:
	_settle()
	stop_playing()
	var replay: Replay = _new_recording(start, starter, run_seed)
	if start == Replay.CONTINUES and _checkpoint != null:
		replay.checkpoint_bytes = _checkpoint.encode()
	_held_meta = null
	_checkpoint = null
	_tape = ReplayTape.recording(replay)
	_carried.fill(0)
	_send_start(start, starter)
	return replay


## Record the run under way from here on, and start nothing (a machine is to come into it: `join_point`). Returns the
## recording; the one there is while one is recorded; null while a replay plays. Between two ticks.
func record_on(starter: int = 0) -> Replay:
	_settle()
	if is_playing():
		return null
	if is_recording():
		return _tape.replay
	var replay: Replay = _new_recording(JOINS_BY, starter, 0)
	replay.from_state = true
	_tape = ReplayTape.recording(replay)
	# The run under way is its first: the next one's seed is the dealer's next.
	_tape.next_run_seed()
	return replay


## A recording of this machine's game with no tick yet, its header as `start` for seat `starter` has it.
func _new_recording(start: StringName, starter: int, run_seed: int) -> Replay:
	var replay := Replay.new()
	replay.build = Replay.build_of()
	replay.content = Replay.content_of(registry)
	replay.run_seed = run_seed if run_seed != 0 else SimSeed.pick()
	replay.start = start
	replay.starter = starter
	replay.seats = _device_seats()
	replay.rules = _machine_rules()
	replay.party = _party_now()
	replay.ground = _ground_now()
	replay.unlocks = _unlocks_now()
	var index: PackedStringArray = RunMeta.index_of(registry)
	# Only the ids the content has go into a header (the source drops the rest; again here for one
	# that did not).
	var meta: RunMeta = _meta_now().known_in(index)
	meta.host_seats = seats_here()
	var problem: String = replay.write_meta(meta, index)
	if problem != "":
		# Past the header's limits, never cut: the run plays by a meta of nothing, and says why.
		push_error("Frames: the save's meta does not fit a replay's header (%s), so the recording plays by none." % problem)
		replay.write_meta(RunMeta.new(), PackedStringArray())
	return replay


## Where the recording stands, for a machine that comes into it with the state as it is now (`play_from`); null with
## nothing recorded, or while a start or a change of seats waits for the next step. Between two ticks.
func join_point() -> JoinPoint:
	_settle()
	if not is_recording() or not _restart.is_empty() or not _moves.is_empty():
		return null
	var point := JoinPoint.new()
	point.tick = _tape.replay.tick_count()
	point.runs = _tape.runs
	point.seats = _seated_now()
	point.carried = PackedInt32Array(_carried)
	return point


## Play `feed`'s replay live (`play_live`) from `point` on: its run starts as its header says, `restore` (a Callable
## that takes nothing) puts the state of `point` in its place and returns the problems, and it goes on with the ticks
## from there. Returns why it does not ("": it plays); refused before anything started where `play_live` refuses.
func play_from(feed: LiveFeed, point: JoinPoint, restore: Callable) -> String:
	feed.replay.first = point.tick
	feed.replay.seats = point.seats
	feed.replay.from_state = true
	if not play_live(feed):
		return REFUSED
	var problems: PackedStringArray = restore.call()
	if not problems.is_empty():
		stop_playing()
		return problems[0]
	seek(point.tick)
	_tape.go_on_from(point)
	_carried = PackedInt32Array(point.carried)
	return ""


## Stop recording; returns the replay (null when none was recorded).
func stop_recording() -> Replay:
	_settle()
	if not is_recording():
		return null
	var replay: Replay = _tape.replay
	_tape = null
	return replay


func is_recording() -> bool:
	return _tape != null and not _tape.plays


## The replay being recorded into now, or null with none.
func recorded() -> Replay:
	return _tape.replay if is_recording() else null


## Save the run on the deck (the one recorded, or played, so far) as the replay file
## `user://replays/<name>.replay` (`Replay.save`: `name` of letters, digits and `_`). ERR_UNAVAILABLE
## with no run on the deck.
func save_run(name: String) -> Error:
	# The steps beside the frame may add a tick to it (`repeat_tick`).
	_settle()
	if _tape == null:
		return ERR_UNAVAILABLE
	return _tape.replay.save(name)


## Play `replay` from its first tick: its seats are seated (with virtual devices, where free), its
## run starts the way it started, and every tick takes its frames until they run out. False, and
## nothing happens, for a replay of other content.
func play(replay: Replay) -> bool:
	if replay == null or not _play(ReplayTape.playing(replay)):
		return false
	if replay.build != Replay.build_of():
		push_warning("Frames: the replay was recorded by %s, this is %s; it may play differently." % [replay.build, Replay.build_of()])
	return true


## Play `feed`'s replay live, as the feed adds its ticks (the online client; see the class doc): it
## starts as `play` does. The feed's local seats are this machine's: their frames are built each
## physics step and sent to the feed, and their commands are heard. False, and nothing happens, for
## no feed or replay, or a replay of another build or other content (online they would part).
func play_live(feed: LiveFeed) -> bool:
	if feed == null or feed.replay == null:
		return false
	if not is_this_build(feed.replay):
		push_warning("Frames: the live replay is of build %s, this is %s, so it is not played." % [feed.replay.build, Replay.build_of()])
		return false
	return _play(ReplayTape.playing(feed.replay, feed))


## Whether `replay` was recorded by a game of this build and content, as a run played live must be.
func is_this_build(replay: Replay) -> bool:
	return replay.build == Replay.build_of() and replay.content == Replay.content_of(registry)


## True while a live replay plays.
func is_live() -> bool:
	return is_playing() and _tape.is_live()


## Whether a command seat `seat` sends now reaches the game (in its frame): always but while a
## replay plays, whose frames say all (the pause menu then only stands the picture still), and
## then for a live replay's local seats (their commands come back in the replay's frames).
func hears_commands(seat: int) -> bool:
	return _builds(seat)


## A bit per seat played on this machine now, for the view only (whose wizards its camera holds,
## gameplay/feel/party_camera.gd; the game never asks): the seats a real device holds here, or a
## live replay's local seats (the online client's). Another machine's seat is a virtual device
## here, as a bot's is, so those are not this machine's; 0 while a recording plays.
func seats_here() -> int:
	var mask: int = 0
	for seat in SEATS:
		if is_playing():
			if _tape.is_local(seat):
				mask |= 1 << seat
		elif input != null and input.is_joined(seat) and not InputManagerScript.is_virtual(input.device_of(seat)):
			mask |= 1 << seat
	return mask


## A bit per seat this machine's screen speaks for (the HUD's loading screen tells a waiting world
## drawn for them, `world_shown_requested`): `seats_here`, or, when no device here plays a seat, the
## seats played here at all (bots' virtual devices: the Benchmark, a bot run started from the menu),
## so a machine whose every seat is a bot's still moves its world on (the owner, 2026-12-15: "the
## benchmark ... just shows a loading screen"). Another machine's seat (a source that says so,
## `FrameSource.is_remote`: a guest's on the host; a client plays a live replay) is never spoken for.
func screen_seats() -> int:
	var mask: int = seats_here()
	if mask != 0 or is_playing() or input == null:
		return mask
	for seat in SEATS:
		var source: FrameSource = _sources[seat]
		if input.is_joined(seat) and (source == null or not source.is_remote()):
			mask |= 1 << seat
	return mask


func _play(tape: ReplayTape) -> bool:
	_settle()
	var replay: Replay = tape.replay
	var here: int = Replay.content_of(registry)
	if replay.content != here:
		push_warning("Frames: the replay is of other content (%d, here %d), so it is not played." % [replay.content, here])
		return false
	if replay.meta_of(RunMeta.index_of(registry)) == null:
		push_warning("Frames: the replay's meta names ids this content has not, so it is not played.")
		return false
	_held_meta = null
	stop_recording()
	var seated_before: int = _seated_now()
	# The feed of a live replay playing the next recording of its run: its local seats' commands
	# sent in between (a leave pressed just then) are still theirs to send.
	var kept: int = tape.feed.local_seats if tape.feed != null and _tape != null and _tape.feed == tape.feed else 0
	# One playing before it gives its devices back first.
	_release_devices()
	_tape = tape
	# The run the game asked for, if it did, is this one.
	_restart = []
	_carried.fill(0)
	_mirror_devices(tape.seated)
	# The joins just made are the replay's own (a live replay's local seats hear them).
	for seat in SEATS:
		if kept & (1 << seat) == 0:
			_pending[seat].clear()
	_moves.clear()
	_seat_changes(seated_before, tape.seated)
	_send_start(replay.start, replay.starter)
	return true


## The replay played goes on from its tick `tick` (a snapshot of that tick restored: a player
## joining a run, a replay sought; online-ready N10). False, and nothing changes, when no replay
## plays or it has no such tick. Presses carried through ticks that stood still are dropped: they
## are input, which no snapshot holds (a snapshot taken while the game stands loses them).
func seek(tick: int) -> bool:
	if not is_playing() or tick < 0 or tick > _tape.replay.tick_count():
		return false
	_tape.at = tick
	# The snapshot restored the game's own seats (Coop's); these are the replay's at that tick.
	_tape.seated = _tape.replay.seats_at(tick)
	_mirror_devices(_tape.seated)
	_carried.fill(0)
	for seat in SEATS:
		_pending[seat].clear()
	return true


## Stop playing (by itself at the step after its last tick): the replay's virtual devices are given
## back, and the seats take their own input again, seated as their devices are.
func stop_playing() -> void:
	_settle()
	if not is_playing():
		return
	var seated_before: int = _tape.seated
	_release_devices()
	_tape = null
	_seat_changes(seated_before, _device_seats())


func is_playing() -> bool:
	return _tape != null and _tape.plays


## The tick of the replay played that comes next (0 before its first).
func play_tick() -> int:
	return _tape.at if is_playing() else 0


## Send the request `start` (one of `Replay.STARTS`, each an event with the seat that asks).
func _send_start(start: StringName, starter: int) -> void:
	if events == null:
		return
	if not Replay.STARTS.has(start):
		push_warning("Frames: %s does not start a run." % start)
		return
	events.emit_signal(start, starter)


func _build(delta: float) -> void:
	for seat in SEATS:
		_build_seat(seat, _frames[seat], delta)


## Seat `seat`'s frame for a tick of `delta` seconds into `frame`: from its source, else its device
## (else nothing), with the commands sent since its last frame.
func _build_seat(seat: int, frame: InputFrame, delta: float) -> void:
	frame.clear()
	var source: FrameSource = _sources[seat]
	if source != null:
		source.fill_frame(frame, delta)
		_drop_seating(frame)
		if input != null and input.is_captured(seat):
			frame.move = Vector2i.ZERO
			frame.aim = InputFrame.AIM_KEEP
			frame.held_bits = 0
			frame.pressed_bits = 0
			frame.captured = true
	elif input != null and input.is_joined(seat):
		var hand: Vector2 = _pivot(seat)
		_local[seat].fill(frame, input, seat, delta, hand, _mouse_world(seat) if hand != Vector2.INF else Vector2.INF)
	var pending: Array = _pending[seat]
	if pending.is_empty():
		return
	for command: Array in pending:
		if not frame.add_command(command[0], command.slice(1)):
			push_warning("Frames: seat %d's %s does not fit a frame (its arguments, or too many commands), so it is dropped." % [seat, command[0]])
	pending.clear()


## Where seat `seat` aims its mouse from (its pivot's point), INF while it aims otherwise or has
## no pivot.
func _pivot(seat: int) -> Vector2:
	if not input.is_mouse_aiming(seat) or not _pivots[seat].is_valid():
		return Vector2.INF
	return _pivots[seat].call() as Vector2


## The mouse in the world for seat `seat`: the viewport's mouse through its canvas transform (the
## world's camera); while the screen is split, through the seat's own view (so its aim stays its
## picture's, wherever the cursor crosses a divider), or the view under the mouse for a seat in none.
func _mouse_world(seat: int = -1) -> Vector2:
	if mouse_world_override != Vector2.INF:
		return mouse_world_override
	if not is_inside_tree():
		return Vector2.INF
	var viewport: Viewport = get_viewport()
	var mouse: Vector2 = viewport.get_mouse_position()
	# While the screen is split (connected biomes CB6): through the seat's own view.
	var views: ScreenViews = ScreenViews.on(viewport)
	if views != null and views.is_split():
		var view: int = views.view_of_seat(seat) if seat >= 0 else -1
		if view < 0:
			view = views.view_at(mouse)
		if view >= 0:
			return views.to_screen[view].affine_inverse() * mouse
	return viewport.get_canvas_transform().affine_inverse() * mouse


## The replay's next tick, read and applied: one a tick. Where the recording stood stopped or held,
## the game stands so too, its stops being state (N4); a pause of the player's while it plays (the
## pause menu) runs no tick, so the replay waits. A live replay's local seats built their frames
## at the step's start (`begin_step`); a live replay is ticked only for a tick it holds.
func _read_replay(delta: float) -> void:
	for seat in SEATS:
		if _sources[seat] != null and not _tape.is_local(seat):
			_watched.seat = seat
			_watched.clear()
			_sources[seat].fill_frame(_watched, delta)
	if _tape.has_tick():
		_read_tick()
		_apply()
		return
	if _tape.is_live():
		push_error("Frames: a live replay was ticked with no tick to play (tick %d); the Tick runs only what begin_step says." % _tape.at)
	for seat in SEATS:
		_frames[seat].clear()


## The next tick read, and its seats' joins and leaves made (before any command applies, as offline
## a device joins between ticks).
func _read_tick() -> void:
	_tape.read_tick(_frames)
	var seated_before: int = _tape.seated
	for seat in SEATS:
		for command: Array in _frames[seat].commands:
			if command[0] == InputFrame.JOIN:
				_tape.seated |= 1 << seat
			elif command[0] == InputFrame.LEAVE:
				_tape.seated &= ~(1 << seat)
	if _tape.seated != seated_before:
		_mirror_devices(_tape.seated)
		_seat_changes(seated_before, _tape.seated)


## The tick's commands apply, seat by seat, each seat's in the order sent.
func _apply() -> void:
	if events == null:
		return
	for seat in SEATS:
		var commands: Array[Array] = _frames[seat].commands
		if commands.is_empty():
			continue
		for command: Array in commands:
			var command_name: StringName = command[0]
			if command_name == InputFrame.JOIN or command_name == InputFrame.LEAVE:
				continue
			var args: Array = [seat]
			args.append_array(command.slice(1))
			events.apply_command(command_name, args)


## The seats joined now, in order: who plays a run that starts (Flow reads them here, never the
## devices). While a replay plays, the replay's.
func joined_seats() -> Array[int]:
	var out: Array[int] = []
	var mask: int = _seated_now()
	for seat in SEATS:
		if mask & (1 << seat) != 0:
			out.append(seat)
	return out


## A bit per seat seated now: the replay's while one plays, else each whose device is joined.
func _seated_now() -> int:
	return _tape.seated if is_playing() else _device_seats()


## A bit per seat whose device is joined now.
func _device_seats() -> int:
	var mask: int = 0
	if input != null:
		for seat in SEATS:
			if input.is_joined(seat):
				mask |= 1 << seat
	return mask


## The seats a recorded tick keeps: the joined ones and any with a command (a leave).
func _recorded_seats() -> int:
	var mask: int = _device_seats()
	for seat in SEATS:
		if not _frames[seat].commands.is_empty():
			mask |= 1 << seat
	return mask


## A command was sent (core/events): into its seat's next frame. Dropped while a replay plays, but
## a live replay's local seats' (they go into the frames handed to its `sent`).
func _on_command(command: StringName, args: Array) -> void:
	if args.is_empty() or typeof(args[0]) != TYPE_INT or int(args[0]) < 0 or int(args[0]) >= SEATS:
		if not is_playing():
			push_warning("Frames: %s for no seat is dropped." % command)
		return
	if not _builds(int(args[0])):
		return
	var entry: Array = [command]
	entry.append_array(args.slice(1))
	_pending[int(args[0])].append(entry)


## A device joined seat `player`: in its next frame, and offline the seat is seated at once.
func _on_device_joined(player: int, _device: int) -> void:
	if player < 0 or player >= SEATS or not _builds(player):
		return
	_settle()
	_pending[player].append([InputFrame.JOIN])
	if not is_playing() and events != null:
		events.seat_joined.emit(player)


## A device left seat `player`: in its next frame, and offline the seat leaves at once.
func _on_device_left(player: int, _device: int) -> void:
	if player < 0 or player >= SEATS or not _builds(player):
		return
	_settle()
	_pending[player].append([InputFrame.LEAVE])
	if not is_playing() and events != null:
		events.seat_left.emit(player)


## A player picked the wizard of another seat (`seat_move_requested`, sent as a tick's commands apply): its device
## moves as the next tick starts, before its frames, so the seats' LEAVE and JOIN are that tick's and a replay
## seats them at the same one. A seat another machine plays is moved by whoever seated it (`seat_mover`); never a
## bot's, nor while a recording plays (its frames say who sits where).
func _on_seat_move_requested(from: int, to: int) -> void:
	if not is_playing() and from >= 0 and from < SEATS and (_sources[from] == null or _is_remote(from)):
		_moves.append(Vector2i(from, to))


func _is_remote(seat: int) -> bool:
	var source: FrameSource = source_of(seat)
	return source != null and source.is_remote()


func _move_seats() -> void:
	if _moves.is_empty():
		return
	for move: Vector2i in _moves:
		if _is_remote(move.x) or _is_remote(move.y):
			if seat_mover.is_valid():
				seat_mover.call(move.x, move.y)
		elif input != null:
			input.move_seat(move.x, move.y)
		_forget_presses(1 << move.x | 1 << move.y)
	_moves.clear()


## Presses made on the seats `seats` (a bit each) and in no frame yet are dropped: another player sits there now.
func _forget_presses(seats: int) -> void:
	if input == null:
		return
	for seat in SEATS:
		if seats & (1 << seat) != 0:
			_local[seat].forget_presses(input, seat)


## The seats `from` became `to` (a bit each): each seat left, then each joined, sent.
func _seat_changes(from: int, to: int) -> void:
	if events == null or from == to:
		return
	_settle()
	for seat in SEATS:
		if from & (1 << seat) != 0 and to & (1 << seat) == 0:
			events.seat_left.emit(seat)
	for seat in SEATS:
		if from & (1 << seat) == 0 and to & (1 << seat) != 0:
			events.seat_joined.emit(seat)


## The Tick's open steps waited for and closed (`settle_tick`): nothing on one thread, in a step, or
## with none open.
func _settle() -> void:
	if settle_tick.is_valid():
		settle_tick.call()


## A source's frame seats nobody (core/sim/frame_source.gd): a JOIN or LEAVE it wrote is dropped.
func _drop_seating(frame: InputFrame) -> void:
	for at in range(frame.commands.size() - 1, -1, -1):
		var command: StringName = frame.commands[at][0]
		if command == InputFrame.JOIN or command == InputFrame.LEAVE:
			push_warning("Frames: seat %d's source wrote %s, which only the input layer does; it is dropped." % [frame.seat, command])
			frame.commands.remove_at(at)


## While a replay plays: each seat it seats gets a virtual device where it has none, and each it
## does not loses the one given it here, so the HUD shows the replay's players. Only the devices
## added here (`_mirrored`) are ever sent away: never a real one, a bot's, or a live replay's local
## seat's. The devices' join and leave events are dropped (a replay plays).
func _mirror_devices(seats: int) -> void:
	if input == null:
		return
	for seat in SEATS:
		if _tape.is_local(seat):
			continue
		var bit: int = 1 << seat
		if seats & bit != 0 and not input.is_joined(seat):
			input.add_virtual_device(seat)
			_mirrored |= bit
		elif seats & bit == 0 and _mirrored & bit != 0:
			input.leave(seat)
			_mirrored &= ~bit


## A live replay's local seats have moved (the host seated a player of this machine elsewhere): the seats that are no
## longer this machine's get the replay's virtual devices, and those of `coming` (a bit each: about to be this
## machine's) lose theirs, so its own can sit there. Call it before `coming` are the feed's `local_seats`.
func mirror_seats(coming: int) -> void:
	if not is_live() or input == null:
		return
	_settle()
	for seat in SEATS:
		if coming & _mirrored & (1 << seat) != 0 and not _tape.is_local(seat):
			input.leave(seat)
			_mirrored &= ~(1 << seat)
		# What its last player here still had to send was for that seat, not for the one who comes.
		if not _tape.is_local(seat):
			_pending[seat].clear()
	_mirror_devices(_tape.seated & ~coming)
	_forget_presses(coming)


## The virtual devices the replay played was given leave (while it still plays, so they seat and
## record nothing).
func _release_devices() -> void:
	if input != null:
		for seat in SEATS:
			if _mirrored & (1 << seat) != 0 and input.is_joined(seat):
				input.leave(seat)
	_mirrored = 0


## Whether seat `seat`'s frames are built here now (from its source or device): always but while a
## replay plays, and then only a live replay's local seats.
func _builds(seat: int) -> bool:
	return not is_playing() or _tape.is_local(seat)


## This machine's "Max shots" changed (the pause menu's setting, or the saved one loaded): the cap
## of the runs that start from now on with this machine's rules. A run playing now changes only by
## the command (`shot_cap_requested`).
func _on_machine_cap(cap: int) -> void:
	SessionRules.machine().shot_cap = cap


## This machine's "Pause on big hits" changed (the pause menu's switch, or the saved one loaded): the rule of
## the runs that start from now on with this machine's rules (`SessionRules.hit_stop`). A run playing
## changes only by the command (`hit_stop_requested`).
func _on_machine_hit_stop(on: bool) -> void:
	SessionRules.machine().hit_stop = HitStopSetting.rule_of(on)


## The "30 ticks a second (experimental)" switch flipped (`sim_rate_changed`): the tick rate of the
## runs that start from now on with this machine's rules (`SessionRules.sim_rate`). Never the run
## playing's.
func _on_machine_sim_rate(on_30: bool) -> void:
	SessionRules.machine().sim_rate = SimRateSetting.rate_of(on_30)
