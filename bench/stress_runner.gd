extends Node
## The stress scene as a node: 4 bots with built spells fight a crowd on the real game
## (Flow, Combat, the projectile manager, the spell runtime, Feel and the HUD), with
## enemies and shots kept at the numbers of the PLAN's stress scenario (docs/PLAN.md,
## "Performance budgets"):
##  - web: 100 enemies, shots at the web cap (`DEFAULT_CAP_WEB`: 500 from the first web run,
##    1,000 with the native kernel, as the PLAN first said),
##  - desktop: 200 enemies, shots at the desktop cap (`DEFAULT_CAP_DESKTOP`: 3,000, then 6,000),
## both with four players and full effects (every hit sends its particles, reactions
## and numbers). Between them run two diagnostic variants of the web scenario, to explain the
## web frame time (docs/DECISIONS.md, 2026-10-23): one with the render loop off (nothing is
## drawn, so the frame is game logic only) and one with the hit particles off. The four
## scenarios (web, web with the render loop off, web with hit particles off, desktop) run one
## after the other. A web build leaves out the hit particles off one unless it is named
## (`--only=web-hit-particles-off`): it explains a frame time and checks nothing the web scenario does not, and on a slow CI machine, where
## a drawn frame took 2.5 s, it alone took some 650 s and the run no longer ended in time (2026-12-28).
## It skips the desktop one always (`scenarios_for`): it is the desktop's
## budget, which the desktop export measures, and in CI's software renderer it alone took about
## seven of the web run's fourteen minutes (2026-10-28, when the run went past its timeout).
##
## How the numbers are held. The bots cast their built spells through the real input
## path (their brains play whatever staffs the wizard holds: RB's dash and the two built staffs). Their
## mana and health are kept full (so they keep casting), and enemies are added whenever
## fewer than the target stand, with more health than the game's imp, so fights go on.
## The shots the spells make are never enough for the caps, so each physics step
## the runner tops the projectile manager up to the target with plain shots owned by the
## players in turn (at most TOP_UP_PER_STEP a step, more for a larger target); the manager's cap is set to the
## target, so the oldest shot of the richest owner is dropped past it, as in play.
##
## Pass (`STRESS OK`): in each scenario the enemies and the shots averaged at least 90% of
## the target over the measured window, every bot cast during it, spell shots (not
## fillers) hit something, frames were measured, no build was refused and the log has no
## error. The fillers are load only; the hit and reaction paths are exercised by the
## bots' real spells. Frame time never fails the run: past 16.7 ms it prints a `BENCH WARNING:`
## with likely fixes and the costliest staffs (docs/PLAN.md, "Gates are sparse"; staffs D3, done-when
## 4 of docs/milestones/M2-staffs.md; `BENCH: stress <label>: staffs by cost`). A staff's cost is a
## proxy, both parts a tick over the measured window: the hits its spells landed (`impact_count`,
## each hit a merged shot hit stands for) and its shots alive in the projectile manager (each a step
## a tick). Carriers with no shot slot (beams, rays, sweeps, zones and totems) show only
## by their hits. `BENCH:` lines carry the numbers: the
## frame (probe.gd, with its parts: physics steps per frame, physics and process time, renderer
## time) and, timed here in the measured window, one pass over the crowd of the enemy step, of
## the combat lookups it makes and of Feel's step.
##
## Started by `stress.gd` (a SceneTree script run from the command line) or, shortened, by
## `test_stress.gd` (`build.sh --quick --tests`). Part 25 adds the exports. The node prints
## `STRESS OK` or `STRESS FAILED` and quits with 0 or 1.
##
## Reproducibility: the filler shots and the enemy places use a fixed seed, and so does the run
## itself (`RUN_SEED`: the run is started through the frames service's `record`, as the biome frames'
## is; started by the event alone it took a random seed, so no two runs' chances fell alike,
## 2026-12-02). The rest of the run varies only with frame timing, like the 4-bot test, unless the
## run is on the fixed clock (`fixed_frames`, fixed_steps.gd: one tick a drawn frame), where it plays
## the same every run (tests/benchmark/test_fixed_stress.gd plays one twice).
##
## **The Tick's threaded mode** (`--sim-thread`, the game's own argument: core/sim/tick.gd, perf plan
## T4-11j): the tick's steps run on a thread of their own while the frame is drawn, so the runner
## works on the game (the wizards kept up, the crowd and the shots topped up and counted, a scenario
## begun and ended, the crowd's timed pass) only with the steps parked: each frame's work, and each
## tick's, is done at the next tick's close (`Tick.ticked`, before the next tick opens), which is
## where it falls on one thread too (after the frame's ticks, before the next frame's); what it only
## times or draws stays in the frame. Its start waits for the steps (`Tick.settle`) and its end ends
## the Tick's thread before it quits (`Tick.end_thread`).

const HashLabel := preload("res://bench/hash_label.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const TimedBotScript := preload("res://bench/bots/timed_bot.gd")
const BotTimesScript := preload("res://bench/bots/bot_times.gd")
const ErrorLogScript := preload("res://bench/error_log.gd")
const ProbeScript := preload("res://bench/probe.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const TreeProfileScript := preload("res://bench/tree_profile.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const FixedStepsScript := preload("res://bench/fixed_steps.gd")
const WorldShownScript := preload("res://bench/world_shown.gd")
const RanOnScript := preload("res://bench/ran_on.gd")
## The room the fight is played in: the antechamber, pinned as a one-room biome at the world's origin
## (bench/pinned_run.gd; since connected biomes CB8 a crypt run starts on its start room).
const STRESS_ROOM: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")

const PLAYERS: int = 4
## The players a scenario: its row's "players" (1 to 4), else PLAYERS. A row may also set "fill" (the
## filler shots kept flying, else its "shots", the cap) and "idle" (the bots stand, casting nothing:
## the light load of a room walked through, against the crowd's).
var players: int = PLAYERS
## Whether the run is on a fixed clock (fixed_steps.gd: one tick a drawn frame, its windows counted
## in ticks, the shots topped up a tick at a time), so every run of a scenario plays the same; set
## before the runner is in the tree (the biome frames' and the play frames' are). Off, the Tick runs
## by the real clock, as in the game.
var fixed_frames: bool = false
## With the fixed clock: the frame's hash (the state and the view's place, `_frame_hash`) taken every
## this many measured frames (0: none), kept by scenario run in `frame_hashes` (a test's, to see a
## run played twice is the same).
var hash_every: int = 0
var frame_hashes: Array[PackedInt64Array] = []
var _fixed: Node = null
## The game's Tick (its threaded mode, the class doc), and the frames' work owed to its next close
## while it is threaded (the frames' seconds, summed).
var _tick: TickScript = null
var _frame_due: bool = false
var _due_delta: float = 0.0
## The frames measured so far this scenario.
var _measured_frames: int = 0
## The scenarios: label, enemies, shots, and (variants only) whether the scene is drawn and
## whether hit particles start. The web and desktop scenarios follow the caps on purpose (each
## budget is its cap). `desktop_only` scenarios are left out of a web build, `web_when_named` ones too
## unless `--only=` names them (`scenarios_for`).
const SCENARIOS: Array[Dictionary] = [
	{"label": "web", "enemies": 100, "shots": ProjectileManagerScript.DEFAULT_CAP_WEB},
	{"label": "desktop", "enemies": 200, "shots": ProjectileManagerScript.DEFAULT_CAP_DESKTOP, "desktop_only": true},
	{"label": "web, render loop off", "enemies": 100, "shots": ProjectileManagerScript.DEFAULT_CAP_WEB, "render": false},
	{"label": "web, hit particles off", "enemies": 100, "shots": ProjectileManagerScript.DEFAULT_CAP_WEB, "particles": false, "web_when_named": true},
]
## Game seconds a scenario takes to build up before frames are measured, and to measure.
const WARM_UP: float = 3.0
const MEASURE: float = 10.0
## Health of a stress enemy (the game's imp has 20), so the crowd lasts.
const ENEMY_HEALTH: float = 120.0
## The enemy the stress crowd is made of (the imp, with more health).
const STRESS_ENEMY: StringName = &"ember_imp"
## Enemies added per frame at most, and filler shots per physics step at most: TOP_UP_PER_STEP,
## or more for a larger target (one TOP_UP_SHARE of it a step). Sized for 3,000 shots; at the
## desktop's 6,000 more shots end on the crowd each step than 120 can replace, and the run fell
## short of its target (2026-11-02).
const SPAWN_PER_FRAME: int = 10
const TOP_UP_PER_STEP: int = 120
const TOP_UP_SHARE: int = 25
## Where enemies appear (inside the walls of the 640x360 room).
const ENEMY_AREA: Rect2 = Rect2(48.0, 48.0, 544.0, 264.0)
## The timing pass over the crowd (`_time_parts`) runs on every PARTS_EVERY-th drawn frame.
const PARTS_EVERY: int = 30
## The state hashes timed at a scenario's end (`_report_state_hash`).
const HASH_PASSES: int = 5
## The parts the spread hash is timed in (`SimHash.slice`): one a tick for a second.
const HASH_SLICES: int = 60
## Filler shots: speed range (px/s), life (s), radius and pierce.
const FILLER_SPEED_MIN: float = 80.0
const FILLER_SPEED_MAX: float = 260.0
const FILLER_LIFE: float = 4.0
const FILLER_RADIUS: float = 4.0
const FILLER_PIERCE: int = 2
const SEED: int = 24
## The run's seed (`Sim.run_seed`: every chance of the simulation, `sim.chance`), the same every run.
const RUN_SEED: int = 24
## A scenario passes at this share of its targets.
const REACH: float = 0.9
const FRAME_BUDGET_MS: float = 1000.0 / 60.0
## The projectile manager's step parts, by `PROF_*` index, as `_report_tick_parts` prints them.
## Hand-backs is a count (native `hits` calls a tick); the slots past budget (the last step's) are left out.
const PROJECTILE_PARTS: PackedStringArray = ["refresh", "common", "before hits", "hit pass", "of it kernel", "hand-backs a tick", "", "after hits"]
## The hot events whose listeners the tree profile times (`--profile-signals`).
const PROFILED_SIGNALS: Array[StringName] = [&"damage_dealt", &"projectile_hit", &"projectile_impact", &"projectile_expired", &"enemy_died", &"hit_landed", &"status_applied", &"reaction_triggered", &"spell_cast"]

## The build of each player: the cards of RT and LB (RB keeps its dash). A Play wizard holds two
## staffs (items I2), so the runner hands each wizard three (`Caster.replace_staffs`, every hand it
## is given held): Play's RB and RT and the moon staff on LB, as the wizards held before. Until the
## inventory puts a staff on a hand (items I7), that is the one call that does; the wizard's
## inventory does not hear of it, which the bench, building nothing, never minds.
## Heavy on purpose: splits, rings, orbits, triggers with payloads, all four elements.
const STAFFS: Array[Array] = [
	[
		[&"fire", &"plus_two", &"bigger", &"on_hit", &"nova", &"bolt", &"storm", &"bolt"],
		[&"frost", &"timer", &"orbit", &"fire", &"plus_two", &"bolt"],
	],
	[
		[&"storm", &"chain", &"pierce", &"beam"],
		[&"void", &"homing", &"plus_two", &"on_expire", &"bolt", &"fire", &"nova", &"bolt"],
	],
	[
		[&"frost", &"timer", &"rune", &"frost", &"nova", &"bolt"],
		[&"storm", &"plus_two", &"pierce", &"nova", &"bolt"],
	],
	[
		[&"fire", &"plus_two", &"homing", &"faster", &"on_hit", &"bolt", &"frost", &"plus_two", &"bolt"],
		[&"void", &"on_hit", &"nova", &"bolt", &"fire", &"nova", &"bolt"],
	],
]

## Game seconds a scenario's two phases last; a test sets them (before the node enters the
## tree) for a short run.
var warm_up: float = WARM_UP
var measure: float = MEASURE
## The builds the wizards hold, by seat (STAFFS here): a runner built on this one (the black holes',
## tests/benchmark/black_holes_runner.gd) sets its own in `_init`.
var staffs: Array[Array] = STAFFS
## The scenarios to run, in order (indexes into SCENARIOS); `_ready` keeps the ones for this
## build (`scenarios_for`).
var scenarios: Array[int] = [0, 2, 3, 1]
## The scenario rows `scenarios` indexes (SCENARIOS here). A runner built on this one (the split
## views, split_views_runner.gd) sets its own rows and order in `_init`, and takes the hooks
## `_scenario_started`, `_measuring_started`, `_report_more` and `_scenario_ending`.
var rows: Array[Dictionary] = SCENARIOS
## The word the result line starts with (`STRESS OK`, `STRESS FAILED`).
var result_word: String = "STRESS"

var _log: Logger = ErrorLogScript.new()
var _logging: bool = false
var _failures: Array[String] = []
var _events: EventBus
var _flow: Node
var _feel: Node
var _input: Node
var _projectiles: Node
var _bots: Array[BotScript] = []
## What the bots took of each measured frame (`_report_bot_times`).
var _bot_times := BotTimesScript.new()
var _probe: Node
var _rng := RandomNumberGenerator.new()
var _enemies: Array[Node2D] = []
var _enemy_data: EnemyBase = null
## The wizards of the scenario running and their Downed components, by seat.
var _wizards: Array[Actor] = []
var _downs: Array[Downed] = []
var _casts: Array[int] = [0, 0, 0, 0]
var _current: int = -1
var _target_enemies: int = 0
var _target_shots: int = 0
var _target_fill: int = 0
var _idle: bool = false
var _elapsed: float = 0.0
var _measuring: bool = false
var _active: bool = false
## The scenario whose run was asked for and whose world is not shown yet (`_await_shown`), and the
## watch that says when it is (world_shown.gd).
var _awaiting: Dictionary = {}
var _shown: WorldShownScript = null
var _default_cap: int = 0
var _peak_enemies: int = 0
var _peak_shots: int = 0
var _enemy_sum: int = 0
var _enemy_samples: int = 0
var _shot_sum: int = 0
var _shot_samples: int = 0
var _hits: int = 0
var _reactions: int = 0
## Over the measured window, by wizard staff (`_staff_key`): the hits its spells landed, and the
## sum of its live shots at each STAFF_SAMPLE_EVERY-th tick (with `_staff_samples`, their mean);
## `_staff_ticks`, the ticks the window ran.
var _staff_hits: Dictionary[Vector2i, int] = {}
var _staff_shots: Dictionary[Vector2i, int] = {}
var _staff_samples: int = 0
var _staff_ticks: int = 0
## Ticks between two counts of each staff's live shots: one pass over the shot slots in one tick,
## at most a frame in 60 (it can set a scenario's max frame, never its p95). Offset by half from
## the frames `_time_parts` times (PARTS_EVERY), so the two never land on one tick of the fixed clock.
const STAFF_SAMPLE_EVERY: int = 60
const STAFF_SAMPLE_AT: int = 15
## Staffs the warning names.
const COSTLIEST: int = 3
## Since the scenario's start (the ticks its tick parts count): every shot hit's merged hits (the
## fillers' too) and the hits they stand for (`impact_count`), and all the damage Combat dealt, for
## the `DAMAGE:` line.
var _merged_hits: int = 0
var _hits_counted: int = 0
var _damage: float = 0.0
## And Combat's answers asked by the merged hits (`hit_room_asked`, `hit_damage_asked`; hit batch A2).
var _asks: int = 0
var _refused: int = 0
## The projectile manager's `dropped` and the spell runtime's `fires_waited` when the measured
## window began: what the cap dropped and what the fire pacing held back while measured.
var _dropped_at: int = 0
var _waited_at: int = 0
## Microseconds spent in each timed part over the measured frames (see `_time_parts`).
var _enemy_step_usec: int = 0
var _lookup_usec: int = 0
var _feel_step_usec: int = 0
var _enemy_step_max_usec: int = 0
var _lookup_max_usec: int = 0
var _parts_frames: int = 0
var _process_frames: int = 0
## `--profile`: a tree profile (tree_profile.gd) rides along in the measured window (diagnostic: it
## changes the order nodes process in).
var profile: bool = false
var _tree_profile: Node = null
## The Tick's count when the step profile started (`_start_tick_profile`).
var _profile_ticks_at: int = 0
## The projectile manager's step parts summed over the measured window (`_add_projectile_parts`).
var _projectile_sums: PackedInt64Array = PackedInt64Array()
## The projectile manager's `merged_turns` when the profile started.
var _merged_turns_at: int = 0
## And its `merged_opens` (the merged hits the kernel opened itself).
var _merged_opens_at: int = 0


func _ready() -> void:
	OS.add_logger(_log)
	_logging = true
	var root: Node = get_tree().root
	_events = EventBus.of(root)
	_flow = root.get_node_or_null("Flow")
	_input = root.get_node_or_null("PlayerInput")
	_projectiles = root.get_node_or_null("Projectiles")
	_feel = root.get_node_or_null("Feel")
	_tick = root.get_node_or_null("Tick") as TickScript
	if _tick != null:
		# Set up between ticks (the class doc, "threaded mode"); each close then does the owed work.
		_tick.settle()
		_tick.ticked.connect(_on_closed)
	if _events == null or _flow == null or _input == null or _projectiles == null:
		_finish(["the Events, PlayerInput, Flow and Projectiles autoloads must exist"])
		return
	_default_cap = int(_projectiles.call("get_cap"))
	var args: PackedStringArray = OS.get_cmdline_user_args() + OS.get_cmdline_args()
	profile = profile or args.has("--profile")
	# `--only=desktop` (a scenario's label, or several, comma separated): those scenarios alone.
	var named: bool = false
	for arg in args:
		if arg.begins_with("--only="):
			named = true
			scenarios = scenarios_named(scenarios, arg.trim_prefix("--only=").split(","), rows)
	scenarios = scenarios_for(scenarios, OS.has_feature("web"), rows, named)
	# `--no-native` runs the projectile manager's and WallSlide's GDScript in place of the module
	# (native/README.md).
	if args.has("--no-native"):
		_projectiles.set(&"native", false)
		WallSlide.use_native(false)
	if not OS.has_feature("web"):
		print("BENCH: %s" % RanOnScript.line())
	print("BENCH: native module %s" % ("on" if _projectiles.call(&"is_native") else "off"))
	# The effects at a fixed row (the high one; play_frames_runner.gd's `--quality=` another): never
	# "Effects: Auto", whose row would follow how slow this run's frames are (the HUD's menu tells
	# Feel the saved setting when it binds at boot).
	if _feel != null and _feel.has_method(&"set_effects_mode"):
		_feel.call(&"set_effects_mode", EffectsSetting.HIGH)
	if fixed_frames:
		_fixed = FixedStepsScript.new()
		add_child(_fixed)
		_fixed.connect(&"stepped", _on_fixed_tick)
		print("BENCH: fixed clock: one tick a drawn frame, the windows in ticks (bench/fixed_steps.gd)")
	_events.connect("spell_cast", _on_spell_cast)
	_events.connect("build_refused", _on_build_refused)
	_events.connect("projectile_hit", _on_projectile_hit)
	_events.connect("reaction_triggered", _on_reaction_triggered)
	_events.connect("damage_dealt", _on_damage_dealt)
	_events.connect("hit_room_asked", _on_room_asked)
	_events.connect("hit_damage_asked", _on_damage_asked)
	_shown = WorldShownScript.new(_events)
	_next_scenario()


## `wanted` as a web build runs them (`web`; else all): without the desktop-only scenarios (it measures the
## web budget only), and without the `web_when_named` ones unless `named` (`--only=` chose `wanted`);
## `table` is the rows `wanted` indexes.
static func scenarios_for(wanted: Array[int], web: bool, table: Array[Dictionary] = SCENARIOS, named: bool = false) -> Array[int]:
	var out: Array[int] = []
	for index in wanted:
		var row: Dictionary = table[index]
		if not (web and (bool(row.get("desktop_only", false)) or (bool(row.get("web_when_named", false)) and not named))):
			out.append(index)
	return out


## `wanted` with only the scenarios whose label is in `labels` (of the rows `table`): as it is, or as one word
## ("web, render loop off" is web-render-loop-off, for a list is split at its commas).
static func scenarios_named(wanted: Array[int], labels: PackedStringArray, table: Array[Dictionary] = SCENARIOS) -> Array[int]:
	var out: Array[int] = []
	for index in wanted:
		var label: String = table[index]["label"]
		if labels.has(label) or labels.has(label.replace(",", "").replace(" ", "-")):
			out.append(index)
	return out


func _exit_tree() -> void:
	_stop_logging()
	if _shown != null:
		_shown.close()


func _stop_logging() -> void:
	if _logging:
		_logging = false
		OS.remove_logger(_log)


## Start the next scenario, or finish when there is none.
func _next_scenario() -> void:
	_current += 1
	if _current >= scenarios.size():
		_finish(_check_log())
		return
	var scenario: Dictionary = rows[scenarios[_current]]
	_target_enemies = scenario["enemies"]
	_target_shots = scenario["shots"]
	_target_fill = int(scenario.get("fill", _target_shots))
	players = int(scenario.get("players", PLAYERS))
	_idle = bool(scenario.get("idle", false))
	_rng.seed = SEED
	_casts = [0, 0, 0, 0]
	_peak_enemies = 0
	_peak_shots = 0
	_enemy_sum = 0
	_enemy_samples = 0
	_shot_sum = 0
	_shot_samples = 0
	_hits = 0
	_reactions = 0
	_merged_hits = 0
	_hits_counted = 0
	_damage = 0.0
	_asks = 0
	_elapsed = 0.0
	_measuring = false
	_enemy_step_usec = 0
	_lookup_usec = 0
	_feel_step_usec = 0
	_enemy_step_max_usec = 0
	_lookup_max_usec = 0
	_parts_frames = 0
	_enemies.clear()
	RenderingServer.render_loop_enabled = scenario.get("render", true)
	if _feel != null:
		_feel.set("particles_enabled", scenario.get("particles", true))
	# The run takes this machine's rules at its start (online-ready N11): the scenario's cap is this
	# machine's "Max shots" for its run.
	SessionRules.machine().shot_cap = _target_shots
	_projectiles.call("set_cap", _target_shots)
	for index in players:
		var bot := TimedBotScript.new()
		bot.times = _bot_times
		if not bot.join(index, BotScript.Mode.IDLER if _idle else BotScript.Mode.FIGHTER, _input, _flow):
			_finish(["bot %d could not take its virtual device" % (index + 1)])
			return
		_bots.append(bot)
	_shown.begin()
	_awaiting = scenario
	_start_play(scenario)
	_await_shown()


## Start the scenario's run, as a player presses Play: here the stress room pinned as a one-room
## biome. A runner built on this one plays another run (the biome frames, a generated biome).
## As a player starts: the first Play loads behind the loading screen (the shaders compile there,
## not while this run is measured); the scenario goes on when the room is up.
func _start_play(_scenario: Dictionary) -> void:
	var registry: Node = get_tree().root.get_node_or_null("Registry")
	if registry != null:
		_flow.set(&"run_id_to_play", PinnedRun.pin(registry, STRESS_ROOM))
	_record_run(RUN_SEED)


## Start the run as a player's Play does, with the run's seed `run_seed` instead of a random one: the
## frames service records it from its first tick (`Frames.record`; `_teardown_scenario` stops it).
## Without the service, the event alone (a random seed).
func _record_run(run_seed: int) -> void:
	var frames: Node = get_tree().root.get_node_or_null("Frames")
	if frames == null:
		_events.emit_signal("play_requested", 0)
		return
	frames.call(&"record", &"play_requested", 0, run_seed)


## Where the next stress enemy stands (world pixels): somewhere in the stress room's ENEMY_AREA.
## A runner built on this one spreads them over its own rooms.
func _enemy_spot() -> Vector2:
	return ENEMY_AREA.position + Vector2(_rng.randf() * ENEMY_AREA.size.x, _rng.randf() * ENEMY_AREA.size.y)


## The scenario starts once its world is shown as a player sees it (world_shown.gd): loaded behind
## the loading screen, gone on from its wait for the screens, its first looks drawn and the screen
## gone, so the warm-up and the measured window are the game's frames, never the settling's. Once a
## drawn frame while awaited (between ticks: `_process`, or `_on_closed` in the threaded mode).
func _await_shown() -> void:
	if _awaiting.is_empty():
		return
	var shown: bool = _shown.step(_flow, get_tree().root.get_node_or_null("Loading"))
	# On the fixed clock no tick runs while the looks settle (fixed_steps.gd's `held`): the scenario
	# starts from the same state, at the same tick, every run.
	if _fixed != null:
		_fixed.set(&"held", not shown and _shown.may_hold(_flow))
	if shown:
		var scenario: Dictionary = _awaiting
		_awaiting = {}
		_start_measuring(scenario)
	elif _shown.timed_out():
		_finish(["the run's world was not shown within %d frames (the loading screen held it)" % WorldShownScript.SHOWN_MOST])


## The room is up (or should be): give the wizards their stress staffs and start the scenario.
func _start_measuring(scenario: Dictionary) -> void:
	if _flow.get("world") == null:
		_finish(["the run did not start"])
		return
	_enemy_data = _stress_enemy_data()
	if _enemy_data == null:
		_finish(["the enemy data is missing"])
		return
	_wizards.clear()
	_downs.clear()
	for index in players:
		var wizard := _flow.call("get_wizard", index) as Actor
		if wizard == null:
			_finish(["the wizard of player %d is missing" % (index + 1)])
			return
		_wizards.append(wizard)
		_downs.append(Downed.of(wizard))
		var held: Array[StaffBase] = _stress_hands()
		if held.is_empty():
			_finish(["a basic staff is missing from the registry"])
			return
		var rows: Array = [wizard.caster.cards_of(0)]
		rows.append_array(staffs[index])
		wizard.caster.replace_staffs(held, rows)
		for at in 2:
			if not wizard.caster.has_staff(at + 1):
				_finish(["the stress staff %d of player %d was refused" % [at + 1, index + 1]])
				return
	print("BENCH: stress scenario %s: %d players, %d enemies, %d shots (cap %d), warm-up %.0f s, measured %.0f s" % [scenario["label"], players, _target_enemies, _target_shots, int(_projectiles.call("get_cap")), warm_up, measure])
	_start_tick_profile()
	_scenario_started(scenario)
	_active = true


## Hooks for a runner built on this one (they do nothing here): the scenario's wizards hold their
## staffs and it is about to run; its measured window starts; its report is printed (`label`); it
## ends, before the run is stopped.
func _scenario_started(_scenario: Dictionary) -> void:
	pass


func _measuring_started() -> void:
	pass


func _report_more(_label: String) -> void:
	pass


func _scenario_ending() -> void:
	pass


## The hands of a stress wizard: Play's two staffs and the moon staff on LB (empty when one is
## missing).
func _stress_hands() -> Array[StaffBase]:
	var out: Array[StaffBase] = []
	var registry: Node = get_tree().root.get_node_or_null("Registry")
	if registry == null:
		return out
	for id: StringName in [&"curl", &"star", &"moon"]:
		var held: StaffBase = registry.call("get_resource", &"wizard", id) as StaffBase
		if held == null:
			out.clear()
			return out
		out.append(held)
	return out


## The imp's data with more health, so the crowd is not killed within seconds.
func _stress_enemy_data() -> EnemyBase:
	var registry: Node = get_tree().root.get_node_or_null("Registry")
	if registry == null:
		return null
	var data: EnemyBase = registry.call("get_resource", &"enemies", STRESS_ENEMY) as EnemyBase
	if data == null:
		return null
	var copy: EnemyBase = data.duplicate() as EnemyBase
	copy.max_health = ENEMY_HEALTH
	return copy


func _process(delta: float) -> void:
	# Threaded, a held clock (fixed_steps.gd) closes no tick for `_on_closed` to wait in: no tick
	# runs, so the frame is between ticks.
	if not _awaiting.is_empty() and (not _threaded() or (_fixed != null and bool(_fixed.get(&"held")))):
		_await_shown()
	if _threaded():
		# Done at the next close, the steps parked (the class doc, "threaded mode").
		_frame_due = true
		_due_delta += delta
		return
	_frame_work(delta)


## True while the Tick runs its steps beside the frame (the class doc, "threaded mode").
func _threaded() -> bool:
	return _tick != null and _tick.threaded


## A tick closed: in the threaded mode, the tick's work (`_tick_work`) and the frame's owed since the
## last close (`_frame_work`), with the steps parked; on one thread nothing (each is done where it is).
func _on_closed() -> void:
	if not _threaded():
		return
	_await_shown()
	_tick_work()
	if _frame_due:
		_frame_due = false
		var delta: float = _due_delta
		_due_delta = 0.0
		_frame_work(delta)


## A drawn frame's work on the game: the windows counted, the wizards kept up, the crowd topped up,
## the measuring begun and the scenario ended at their times. `_process`'s on one thread.
func _frame_work(delta: float) -> void:
	if not _active:
		return
	# On the fixed clock a frame is a tick's time at 60 (fixed_steps.gd, at any tick rate), so the
	# windows are counted in those frames.
	_elapsed += FixedStepsScript.FRAME if fixed_frames else delta
	_keep_wizards_up()
	# The bots think at each tick's start, filling their seats' frames (the Frames autoload).
	_top_up_enemies()
	_process_frames += 1
	if _measuring:
		_measured_frames += 1
	# On the fixed clock by the frames measured, so a run played again times the same frames (the
	# timing pass steps the crowd with no time, which is not quite nothing).
	if _measuring and (_measured_frames if fixed_frames else _process_frames) % PARTS_EVERY == 0:
		_time_parts()
	if not _measuring and _elapsed >= warm_up:
		_measuring = true
		_casts = [0, 0, 0, 0]
		_staff_hits.clear()
		_staff_shots.clear()
		_staff_samples = 0
		_staff_ticks = 0
		_dropped_at = int(_projectiles.get("dropped"))
		_waited_at = _fires_waited()
		_probe = ProbeScript.new()
		add_child(_probe)
		if profile:
			_start_tree_profile()
		_bot_times.begin(Engine.get_process_frames())
		_measuring_started()
		frame_hashes.append(PackedInt64Array())
		_measured_frames = 0
	if _measuring and fixed_frames and hash_every > 0 and _measured_frames > 0 and _measured_frames % hash_every == 0:
		frame_hashes[frame_hashes.size() - 1].append(_frame_hash())
	if _elapsed >= warm_up + measure:
		_end_scenario()


## Time one pass over the crowd of each part the web frame might be spent on, apart from the
## engine's own work, which probe.gd reads from the monitors. It is an extra pass on top of
## the real steps (about 1.5 ms or more in WASM), so it adds to the frame it runs in; it runs
## on only every PARTS_EVERY-th frame to keep that out of the averages (a maximum or p95 can
## still contain it). A step with delta 0 is nearly a no-op, but not exactly: an enemy may
## retarget or start a windup, and the knockback and Feel's step move their own state. Per pass, not per physics step: the engine runs
## several steps in a late frame.
func _time_parts() -> void:
	var start: int = Time.get_ticks_usec()
	for enemy in _enemies:
		if is_instance_valid(enemy):
			enemy.call("step", 0.0)
	var stepped: int = Time.get_ticks_usec()
	# The two lookups an actor's step makes in Combat (its pace and its knockback).
	for enemy in _enemies:
		if is_instance_valid(enemy):
			var combat: Object = enemy.get("combat")
			if combat != null:
				combat.call("pace", enemy)
				combat.call("consume_knockback", enemy, 0.0)
	var looked: int = Time.get_ticks_usec()
	if _feel != null:
		_feel.call("step", 0.0)
	var done: int = Time.get_ticks_usec()
	var enemy_usec: int = stepped - start
	var lookup_usec: int = looked - stepped
	_enemy_step_usec += enemy_usec
	_lookup_usec += lookup_usec
	_feel_step_usec += done - looked
	_enemy_step_max_usec = maxi(_enemy_step_max_usec, enemy_usec)
	_lookup_max_usec = maxi(_lookup_max_usec, lookup_usec)
	_parts_frames += 1


func _physics_process(_delta: float) -> void:
	if not fixed_frames and not _threaded():
		_tick_work()


## On the fixed clock, right after each tick (fixed_steps.gd's `stepped`; threaded: `_on_closed`).
func _on_fixed_tick() -> void:
	if not _threaded():
		_tick_work()


## A physics step's work: the shots topped up and counted.
func _tick_work() -> void:
	if not _active:
		return
	_top_up_shots()
	var count: int = int(_projectiles.call("get_count"))
	_peak_shots = maxi(_peak_shots, count)
	if _measuring:
		_shot_sum += count
		_shot_samples += 1
		_staff_ticks += 1
		if _staff_ticks % STAFF_SAMPLE_EVERY == STAFF_SAMPLE_AT:
			_count_staff_shots()


## The tree profile (`--profile`); with `--profile-signals` the hot events' listeners are timed too.
func _start_tree_profile() -> void:
	_tree_profile = TreeProfileScript.new()
	add_child(_tree_profile)
	var names: Array[StringName] = []
	for signal_name in PROFILED_SIGNALS:
		if _events.has_signal(signal_name):
			names.append(signal_name)
	if (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--profile-signals"):
		_tree_profile.call(&"time_signals", _events, names)


## Nobody dies and nobody runs dry: this is a stress scene, not a balance test. Hits land on a wizard as in play and only
## take nothing (`Health.invincible`): protected (`Downed.protect`), each wore its ring all the time, which play shows
## for a second or two and which was two draw calls a wizard (until 2026-12-29).
func _keep_wizards_up() -> void:
	for index in _wizards.size():
		var wizard: Actor = _wizards[index]
		if not is_instance_valid(wizard):
			continue
		for at in wizard.caster.staff_count:
			wizard.caster.set_mana(at, wizard.caster.max_mana_of(at))
		_downs[index].revive(index)
		wizard.health.invincible = true


## The data of the next foe of the crowd (a runner with a crowd of many kinds says its own).
func _next_enemy_data() -> EnemyBase:
	return _enemy_data


func _top_up_enemies() -> void:
	var alive: int = 0
	for i in range(_enemies.size() - 1, -1, -1):
		var enemy: Node2D = _enemies[i]
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			alive += 1
		else:
			_enemies.remove_at(i)
	var world := _flow.get("world") as Node2D
	if world == null:
		return
	var add: int = mini(_target_enemies - alive, SPAWN_PER_FRAME)
	for i in add:
		var data: EnemyBase = _next_enemy_data()
		var enemy := data.scene.instantiate() as Actor
		if enemy == null:
			continue
		enemy.data = data
		enemy.position = _enemy_spot()
		world.add_child(enemy)
		_enemies.append(enemy)
		alive += 1
	_peak_enemies = maxi(_peak_enemies, alive)
	if _measuring:
		_enemy_sum += alive
		_enemy_samples += 1


## Fill the manager up to the target with plain shots, cast by the players' wizards in turn.
func _top_up_shots() -> void:
	var missing: int = _target_fill - int(_projectiles.call("get_count"))
	var count: int = mini(missing, maxi(TOP_UP_PER_STEP, _target_fill / TOP_UP_SHARE))
	for i in count:
		var owner_index: int = i % players
		var wizard := _flow.call("get_wizard", owner_index) as Actor
		if wizard == null:
			continue
		var angle: float = _rng.randf() * TAU
		var speed: float = _rng.randf_range(FILLER_SPEED_MIN, FILLER_SPEED_MAX)
		# A shot's caster is the wizard's actor id (actors G3b), not its seat.
		_projectiles.call("spawn", wizard.id, wizard.global_position, Vector2.from_angle(angle) * speed, FILLER_LIFE, FILLER_RADIUS, ProjectileManagerScript.LAYER_ENEMY, FILLER_PIERCE)


func _on_spell_cast(player: int, _spell_id: StringName, _origin: Vector2, _direction: Vector2) -> void:
	if player >= 0 and player < players:
		_casts[player] += 1


## Only shots made by spells have a tag; the fillers have tag 0.
func _on_projectile_hit(_caster: int, _target: Node, _position: Vector2, tag: int, _shot: int) -> void:
	if tag != 0:
		_hits += 1
		if _measuring:
			var key: Vector2i = _staff_key(tag)
			if key.x >= 0:
				_staff_hits[key] = _staff_hits.get(key, 0) + maxi(1, int(_projectiles.get(&"impact_count")))
	_merged_hits += 1
	_hits_counted += int(_projectiles.get(&"impact_count"))


func _on_damage_dealt(_caster: int, _target: Node, amount: float, _position: Vector2) -> void:
	_damage += amount


func _on_room_asked(_target: Node, _room: HitRoom) -> void:
	_asks += 1


func _on_damage_asked(_tag: int, _shot: int, _answer: HitDamage) -> void:
	_asks += 1


func _on_reaction_triggered(_caster: int, _reaction_id: StringName, _position: Vector2, _shot: int) -> void:
	_reactions += 1


func _on_build_refused(_player: int, _reason: String) -> void:
	_refused += 1


## Report the scenario, check it and go on to the next.
func _end_scenario() -> void:
	_active = false
	var scenario: Dictionary = rows[scenarios[_current]]
	var label: String = scenario["label"]
	if _probe != null:
		print("BENCH: stress %s results" % label)
		_probe.call("report")
		_warn_when_slow(label)
		_report_parts()
		_report_more(label)
		_report_damage(label)
		_report_tick_parts(label)
		_report_bot_times(label)
		_report_state_hash(label)
		if _tree_profile != null:
			_tree_profile.call(&"report")
			_tree_profile.queue_free()
			_tree_profile = null
	var mean_enemies: float = float(_enemy_sum) / maxf(1.0, float(_enemy_samples))
	var mean_shots: float = float(_shot_sum) / maxf(1.0, float(_shot_samples))
	print("BENCH: stress %s: enemies mean %.0f peak %d of %d, shots mean %.0f peak %d of %d, spell hits %d, reactions %d, casts per player (measured window) %s" % [label, mean_enemies, _peak_enemies, _target_enemies, mean_shots, _peak_shots, _target_shots, _hits, _reactions, str(_casts)])
	# The run holds the cap full on purpose, so `dropped` is how often shots pushed past it; the
	# fires that waited are the trigger fires the pacing moved to a later step (none is lost).
	print("BENCH: stress %s: shots dropped by the cap %d, trigger fires that waited for a later step %d (measured window)" % [label, int(_projectiles.get("dropped")) - _dropped_at, _fires_waited() - _waited_at])
	if mean_enemies < float(_target_enemies) * REACH:
		_failures.append("%s: on average only %.0f of %d enemies stood" % [label, mean_enemies, _target_enemies])
	if mean_shots < float(_target_fill) * REACH:
		_failures.append("%s: on average only %.0f of %d shots flew" % [label, mean_shots, _target_fill])
	if _hits == 0 and not _idle and _target_enemies > 0:
		_failures.append("%s: no spell shot hit anything" % label)
	for index in (0 if _idle else players):
		if _casts[index] == 0:
			_failures.append("%s: bot %d never cast a spell while measured" % [label, index + 1])
	if _probe == null or int(_probe.call("frame_count")) == 0:
		_failures.append("%s: no frames were measured" % label)
	_scenario_ending()
	_teardown_scenario()
	_next_scenario()


## The spell runtime's `fires_waited`, or 0 without the Spells autoload.
func _fires_waited() -> int:
	var spells: Node = get_tree().root.get_node_or_null("Spells")
	return int(spells.get("fires_waited")) if spells != null else 0


## One `BENCH:` line each for the timed parts: milliseconds for one pass over the crowd.
func _report_parts() -> void:
	var frames: float = maxf(1.0, float(_parts_frames))
	var crowd: float = maxf(1.0, float(_enemies.size()))
	print("BENCH: stress parts, enemy step: avg %.3f ms max %.3f ms for one pass over %d enemies (%.1f us each; includes the combat lookups)" % [float(_enemy_step_usec) / frames / 1000.0, float(_enemy_step_max_usec) / 1000.0, _enemies.size(), float(_enemy_step_usec) / frames / crowd])
	print("BENCH: stress parts, combat status lookups (speed factor and knockback): avg %.3f ms max %.3f ms per pass" % [float(_lookup_usec) / frames / 1000.0, float(_lookup_max_usec) / 1000.0])
	print("BENCH: stress parts, Feel step (hit particles, flashes, labels; the particles' own work is in the renderer and the particles-off run): avg %.3f ms per pass" % (float(_feel_step_usec) / frames / 1000.0))


## Times each of the Tick's steps and the projectile manager's parts over the measured window (the
## sims' own profiles, handed this clock; they read none themselves).
func _start_tick_profile() -> void:
	var tick: TickScript = get_tree().root.get_node_or_null("Tick") as TickScript
	if tick == null:
		return
	tick.profile_steps(Time.get_ticks_usec)
	_profile_ticks_at = tick.count
	var parts := PackedInt64Array()
	parts.resize(ProjectileManagerScript.PROF_PARTS)
	_projectiles.set(&"step_profile", parts)
	_projectiles.set(&"profile_clock", Time.get_ticks_usec)
	_projectile_sums = PackedInt64Array()
	_projectile_sums.resize(ProjectileManagerScript.PROF_PARTS)
	_merged_turns_at = int(_projectiles.get(&"merged_turns"))
	_merged_opens_at = int(_projectiles.get(&"merged_opens"))
	if not tick.ticked.is_connected(_add_projectile_parts):
		tick.ticked.connect(_add_projectile_parts)


## The manager's parts are its last step's: summed here after every tick.
func _add_projectile_parts() -> void:
	var prof: PackedInt64Array = _projectiles.get(&"step_profile")
	if prof.size() != _projectile_sums.size():
		return
	for i in prof.size():
		_projectile_sums[i] += prof[i]


## The `DAMAGE:` line (hit batch A0, docs/milestones/hit-batch.md): all the damage Combat dealt and
## all the hits the shots made (the fillers' too), a tick, since the scenario's start. The run follows frame timing, so it is a
## rate to compare versions by, not a fingerprint (shot scale's `DAMAGE:` lines are, to the bit).
func _report_damage(label: String) -> void:
	var tick: TickScript = get_tree().root.get_node_or_null("Tick") as TickScript
	if tick == null:
		return
	var ticks: float = maxf(1.0, float(tick.count - _profile_ticks_at))
	print("DAMAGE: stress %s: %.1f damage a tick, %.1f shot hits a tick (fillers too) in %.1f merged hits, %.1f asks of Combat a tick, over %d ticks" % [label, _damage / ticks, float(_hits_counted) / ticks, float(_merged_hits) / ticks, float(_asks) / ticks, int(ticks)])


## `--bot-times`: the bots' thinking in every measured frame, from the one the measuring began in to the one
## before this (the benchmark's own work, on the main thread: tools/web_budget.py takes it out).
func _report_bot_times(label: String) -> void:
	if not (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--bot-times"):
		return
	var frames: PackedInt64Array = _bot_times.until(Engine.get_process_frames())
	print("BENCH: stress %s bots thinking (us by drawn frame): %s" % [label, " ".join(Array(frames).map(func(usec: int) -> String: return str(usec)))])


## One `BENCH:` line for the Tick's steps (and the views' copies after them) and one for the manager's
## parts: milliseconds a tick, averaged over the measured window, the largest first; the profiles are then switched off.
func _report_tick_parts(label: String) -> void:
	var tick: TickScript = get_tree().root.get_node_or_null("Tick") as TickScript
	if tick == null or tick.step_profile.is_empty():
		return
	var ticks: float = maxf(1.0, float(tick.count - _profile_ticks_at))
	var names: PackedStringArray = tick.step_names()
	var rows: Array[Array] = []
	var total: int = 0
	for i in mini(names.size(), tick.step_profile.size()):
		rows.append([tick.step_profile[i], names[i]])
		total += tick.step_profile[i]
	# The threaded mode's copies for the views at the steps' end (`Tick._write_back_rows`): on the tick's
	# thread, after the last step, so in no step's time. With one thread there are none: the close writes them.
	rows.append([tick.back_rows_usec, "view copies"])
	total += tick.back_rows_usec
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var parts := PackedStringArray()
	for row in rows:
		if int(row[0]) > 0:
			parts.append("%s %.3f" % [row[1], float(row[0]) / ticks / 1000.0])
	print("BENCH: stress %s tick parts (ms a tick over %d ticks, total %.3f): %s" % [label, int(ticks), float(total) / ticks / 1000.0, ", ".join(parts)])
	# The close's hand-overs by part (perf plan T4-11i, gate 1): each area's, the bodies' rows, the
	# actor table's; their sum is the tick parts' `close.hand_overs`.
	var hand_names: PackedStringArray = tick.hand_names()
	var hands := PackedStringArray()
	var hand_total: int = 0
	for i in mini(hand_names.size(), tick.hand_profile.size()):
		hand_total += tick.hand_profile[i]
		hands.append("%s %.3f" % [hand_names[i], float(tick.hand_profile[i]) / ticks / 1000.0])
	print("BENCH: stress %s close hand-overs by part (ms a tick, total %.3f): %s" % [label, float(hand_total) / ticks / 1000.0, ", ".join(hands)])
	# The main thread's own parts of a tick (perf plan T4-11j): its open, and in the threaded mode its
	# wait for the steps that ran beside the frame (`--sim-thread`).
	var thread: TickThread = tick.thread
	print("BENCH: stress %s the main thread (ms a tick): open %.3f, wait for the steps %.3f; %s" % [label, float(tick.open_usec) / ticks / 1000.0, float(tick.wait_usec) / ticks / 1000.0, ("threaded: %d ticks handed, %d drawn frames beside open steps, %d asks served; the back views and rows %.3f on the tick's thread" % [thread.handed, tick.frames_beside, thread.asked, float(tick.back_rows_usec) / ticks / 1000.0]) if tick.threaded and thread != null else "one thread"])
	if tick.ticked.is_connected(_add_projectile_parts):
		tick.ticked.disconnect(_add_projectile_parts)
	var prof: PackedInt64Array = _projectile_sums
	if prof.size() == ProjectileManagerScript.PROF_PARTS:
		var shown := PackedStringArray()
		for i in PROJECTILE_PARTS.size():
			if i == ProjectileManagerScript.PROF_HANDBACKS:
				shown.append("%s %.1f" % [PROJECTILE_PARTS[i], float(prof[i]) / ticks])
			elif not PROJECTILE_PARTS[i].is_empty():
				shown.append("%s %.3f" % [PROJECTILE_PARTS[i], float(prof[i]) / ticks / 1000.0])
		shown.append("shots the kernel merged a tick %.1f" % (float(int(_projectiles.get(&"merged_turns")) - _merged_turns_at) / ticks))
		shown.append("merged hits it opened a tick %.1f" % (float(int(_projectiles.get(&"merged_opens")) - _merged_opens_at) / ticks))
		print("BENCH: stress %s projectile parts (ms a tick): %s" % [label, ", ".join(shown)])
	tick.step_profile = PackedInt64Array()
	tick.hand_profile = PackedInt64Array()
	_projectiles.set(&"step_profile", PackedInt64Array())


## The state hash's cost at the scenario's full load, online-ready N3c; core/sim/README.md, "The
## hash": HASH_PASSES hashes of every area the Tick names (`state_areas`), as the netcode would
## make them (no paths), after the measured window so they stay out of its frames; with the areas
## that cost most (the bodies together), and spread over a second, one part a tick
## (`SimHash.slice`), as a netcode checking once a second would.
func _report_state_hash(label: String) -> void:
	var tick: TickScript = get_tree().root.get_node_or_null("Tick") as TickScript
	if tick == null:
		return
	var total: int = 0
	var most: int = 0
	var named: Dictionary = {}
	var problems: PackedStringArray = PackedStringArray()
	var by_area: Dictionary[String, int] = {}
	for i in HASH_PASSES:
		var start: int = Time.get_ticks_usec()
		# An area with parts as its parts (Spells' casters, props W3), as `SimHash.areas` takes it.
		named = SimHash.split_by_actor(tick.state_areas())
		var walk := StateWalk.new()
		walk.with_paths = false
		var hashes: Dictionary[String, int] = {}
		for name: String in named:
			var area_start: int = Time.get_ticks_usec()
			hashes[name] = SimHash.area(walk, name, named[name] as Object)
			var key: String = "bodies" if name.begins_with(SimHash.BODY_PREFIX) else HashLabel.of(name, named[name] as Object)
			by_area[key] = by_area.get(key, 0) + Time.get_ticks_usec() - area_start
		SimHash.whole(hashes)
		problems = walk.problems
		var took: int = Time.get_ticks_usec() - start
		total += took
		most = maxi(most, took)
	var bodies: int = 0
	for name: String in named:
		if name.begins_with(SimHash.BODY_PREFIX):
			bodies += 1
	var parts: Array[String] = []
	var keys: Array = by_area.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return by_area[a] > by_area[b])
	for key: String in keys.slice(0, 4):
		parts.append("%s %.2f" % [key, float(by_area[key]) / float(HASH_PASSES) / 1000.0])
	print("BENCH: stress %s: state hash avg %.2f ms max %.2f ms over %d areas (%d bodies; most: %s ms), %d problems" % [label, float(total) / float(HASH_PASSES) / 1000.0, float(most) / 1000.0, named.size(), bodies, ", ".join(parts), problems.size()])
	for problem in problems.slice(0, 5):
		print("BENCH: stress %s: state hash problem: %s" % [label, problem])
	# Spread over a second, one part a tick (`SimHash.slice`): what a tick pays.
	var part_total: int = 0
	var part_most: int = 0
	for slice in HASH_SLICES:
		var part_start: int = Time.get_ticks_usec()
		var part_walk := StateWalk.new()
		part_walk.with_paths = false
		SimHash.areas(SimHash.slice(tick.state_areas(), slice, HASH_SLICES), part_walk)
		var part_took: int = Time.get_ticks_usec() - part_start
		part_total += part_took
		part_most = maxi(part_most, part_took)
	print("BENCH: stress %s: state hash spread over %d ticks: avg %.2f ms max %.2f ms a tick" % [label, HASH_SLICES, float(part_total) / float(HASH_SLICES) / 1000.0, float(part_most) / 1000.0])

## The frame's hash now: the game's state (every area the Tick names, as the netcode would make it)
## and where the view is (the camera's place and zoom: Feel's view is on the fixed clock too; its
## shake and its motes draw from generators seeded once a process, so they repeat from run to run of
## the benchmark, each a process of its own, but not within one).
func _frame_hash() -> int:
	var tick: TickScript = get_tree().root.get_node_or_null("Tick") as TickScript
	var state: int = SimHash.whole(SimHash.areas(tick.state_areas())) if tick != null else 0
	var camera: Camera2D = get_viewport().get_camera_2d()
	return hash([state, camera.position if camera != null else Vector2.ZERO, camera.zoom if camera != null else Vector2.ONE])


## A warning, never a failure, when the 95th percentile frame is over the 60 FPS budget; it names
## the costliest staffs. Every run prints each staff's cost too.
func _warn_when_slow(label: String) -> void:
	var ranked: Array[Dictionary] = staffs_by_cost(_staff_hits, _staff_shots, _staff_samples, _staff_ticks)
	var lines: PackedStringArray = PackedStringArray()
	for row: Dictionary in ranked:
		lines.append(_staff_words(row))
	print("BENCH: stress %s: staffs by cost (hits a tick + live shots a tick, measured window): %s" % [label, "; ".join(lines) if not lines.is_empty() else "none"])
	var p95: float = _probe.call("percentile_95")
	if p95 > FRAME_BUDGET_MS:
		var costliest: PackedStringArray = lines.slice(0, COSTLIEST)
		print("BENCH WARNING: stress %s: p95 frame time %.2f ms is over the %.1f ms budget. Costliest staffs: %s. Likely fixes: lower the shot cap or the limits in core/spells/limits.gd, fewer hit particles in Feel, a cheaper per-enemy step in the AI, and Combat's linear status lookups (docs/BACKLOG.md)." % [label, p95, FRAME_BUDGET_MS, "; ".join(costliest) if not costliest.is_empty() else "none measured"])


## The wizard staff a spell `tag` came from, as (seat, staff), or (-1, -1) when its caster is no
## wizard of the scenario (an enemy, a filler).
func _staff_key(tag: int) -> Vector2i:
	if not SpellTag.is_spell_tag(tag):
		return Vector2i(-1, -1)
	var caster: int = SpellTag.caster_of(tag)
	for index in _wizards.size():
		if is_instance_valid(_wizards[index]) and _wizards[index].id == caster:
			return Vector2i(index, SpellTag.staff_of(tag))
	return Vector2i(-1, -1)


## One pass over the shot slots: each wizard staff's live shots, added to `_staff_shots`.
func _count_staff_shots() -> void:
	_staff_samples += 1
	var high: int = int(_projectiles.call(&"get_high"))
	for slot: int in high:
		if not bool(_projectiles.call(&"is_alive", slot)):
			continue
		var key: Vector2i = _staff_key(int(_projectiles.call(&"get_tag_of", slot)))
		if key.x >= 0:
			_staff_shots[key] = _staff_shots.get(key, 0) + 1


## Each staff with its hits and live shots a tick, costliest first: by their sum (a hit a tick is
## a hit's work in Combat and Feel, a live shot a shot's step; unweighted, a proxy), ties by seat
## then staff. `hits` are over `ticks`; `shots` summed over `samples` counts.
static func staffs_by_cost(hits: Dictionary[Vector2i, int], shots: Dictionary[Vector2i, int], samples: int, ticks: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var keys: Dictionary[Vector2i, bool] = {}
	for key: Vector2i in hits:
		keys[key] = true
	for key: Vector2i in shots:
		keys[key] = true
	for key: Vector2i in keys:
		var hits_a_tick: float = float(hits.get(key, 0)) / float(maxi(ticks, 1))
		var shots_a_tick: float = float(shots.get(key, 0)) / float(maxi(samples, 1))
		rows.append({"seat": key.x, "staff": key.y, "hits": hits_a_tick, "shots": shots_a_tick, "cost": hits_a_tick + shots_a_tick})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if float(a["cost"]) != float(b["cost"]):
			return float(a["cost"]) > float(b["cost"])
		if int(a["seat"]) != int(b["seat"]):
			return int(a["seat"]) < int(b["seat"])
		return int(a["staff"]) < int(b["staff"]))
	return rows


## "P2 staff 3 (cards) 0.31 hits, 14.5 shots a tick" for a row of `staffs_by_cost` ("?" for a
## staff no longer held).
func _staff_words(row: Dictionary) -> String:
	var seat: int = int(row["seat"])
	var at: int = int(row["staff"])
	var cards: String = ""
	if seat < _wizards.size() and is_instance_valid(_wizards[seat]):
		var named: PackedStringArray = PackedStringArray()
		for card: StringName in _wizards[seat].caster.cards_of(at):
			if card != &"":
				named.append(String(card))
		cards = " · ".join(named)
	return "P%d staff %d (%s) %.2f hits, %.1f shots a tick" % [seat + 1, at + 1, cards if cards != "" else "?", float(row["hits"]), float(row["shots"])]


func _teardown_scenario() -> void:
	for bot in _bots:
		bot.leave()
	_bots.clear()
	# The run's recording ends with it (`_record_run`; nothing when a runner built on this one stopped it).
	var frames: Node = get_tree().root.get_node_or_null("Frames")
	if frames != null:
		frames.call(&"stop_recording")
	if _flow != null:
		_flow.call("stop_run")
	# Every service as a fresh game's, as the main menu leaves them (Flow's `_on_main_menu_requested`):
	# the next scenario starts as a player's Play does. Without it what this run left on the ground (a
	# foe's dropped card, RL3a) went into the next recording's header (`Frames.record`, the ground
	# source) and lay in its room as it began, so the second run of one scenario was not the first's.
	var tick: TickScript = get_tree().root.get_node_or_null("Tick") as TickScript
	if tick != null:
		tick.begin_run()
	_enemies.clear()
	_restore_diagnostics()
	if _probe != null:
		_probe.free()
		_probe = null


## Back to drawing with particles, after a variant (and when the run ends).
func _restore_diagnostics() -> void:
	RenderingServer.render_loop_enabled = true
	if _feel != null:
		_feel.set("particles_enabled", true)


func _check_log() -> Array[String]:
	var found: Array[String] = _failures.duplicate()
	if _refused > 0:
		found.append("%d builds were refused" % _refused)
	var lines: Array[String] = _log.call("get_lines")
	for line in lines:
		found.append("the log has an error: " + line.trim_prefix("ERROR:").strip_edges())
	return found


func _finish(failed: Array[String]) -> void:
	_active = false
	_awaiting = {}
	if _fixed != null:
		_fixed.set(&"held", false)
	_stop_logging()
	_restore_diagnostics()
	if _projectiles != null and _default_cap > 0:
		SessionRules.machine().shot_cap = _default_cap
		_projectiles.call("set_cap", _default_cap)
	_finished(failed)


## The run's end once everything is put back: `OK` or `FAILED` printed and the game quit with 0 or 1.
## A runner that ends otherwise (the shipped benchmark's results screen, bench/benchmark.gd)
## overrides it.
func _finished(failed: Array[String]) -> void:
	# The tree is taken down from its last node first: the Tick's thread ends before it.
	if _tick != null and is_instance_valid(_tick):
		_tick.end_thread()
	if failed.is_empty():
		print("%s OK: %d scenarios, players with built spells, enemies and shots at the targets, no errors logged" % [result_word, scenarios.size()])
		get_tree().quit(0)
	else:
		for reason in failed:
			printerr("%s FAILED: %s" % [result_word, reason])
		get_tree().quit(1)
