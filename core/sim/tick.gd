extends Node
## The one clock (online-ready N3, docs/milestones/online-ready.md; the autoload "Tick"): the only
## driver of the simulation. Each physics frame it runs one tick:
##
## 1. **The input frames** (`Frames.tick`): each seat's frame for the tick, and the commands.
## 2. **The areas' steps, in STEPS' written order**, the actors' bodies among them (BODIES: every
##    body by actor id, `Actor.tick_step`: its step, then its move).
## 3. **The views' copies** (`SimArea.hands_views`, perf plan T4-10): each area that has one hands
##    the views what they read of it (the projectile manager's hit rows and shots), each body its
##    view row (`Actor.write_views`, T4-10d) and the actor table its view (`Actors.hand_view`,
##    T4-10c), then the views hear what the steps told (`ViewLater.run`) and the tree's changes are
##    made (`TreeLater.run`). Where those opened or closed an id, the views are handed over again.
## 4. **The bodies' places shown** (`Actor.show_places`, perf plan C6): each body's node put where its
##    row of the body table says, the state.
##
## **Three parts** (perf plan T4-11b, docs/milestones/perf-t4-11.md): `run` is `open` (1, the stop
## shown, held or stopped decided, which areas may step), `steps` (2 and nothing else) and `close`
## (3, 4, the presses of a tick that stood, the clock, `ticked`), called one after another on the
## caller's thread. The open and the close are the main thread's; the steps are what a thread of
## the tick's own will run, so they ask the scene tree nothing of an area.
##
## **The waited mode** (`waited`, perf plan T4-11c; a test's, never the game's): `run` hands the
## steps to the tick's own thread (`TickThread`, core/sim/tick_thread.gd) and waits for them, doing
## meanwhile only what a step asks of the main thread (`TreeLater.on_main`). The game computes the
## same: the engine's checks of a node's calls are off for the tick's thread there, the main thread
## being parked (`TickThread.checked`). With them on (`waited_checked`) the engine refuses what a
## step calls that is the main thread's, each with an error, and the game goes another way: that is
## the list `tests/core/test_tick_thread_guard.gd` counts. Off (the default), no thread is ever made.
##
## **The threaded mode** (`threaded`, perf plan T4-11j; core/sim/README.md, "The tick's thread"): the
## machine's "Simulation thread" setting (`SimThreadSetting`, on by default since 2026-12-14; on the web its start
## is bounded), read once as the game starts. Each physics step (`step_physics`) first waits for the tick whose steps
## ran beside the last drawn frame and closes it (`settle`), then opens the next and hands its steps
## to the tick's own thread, and returns: the frame is drawn while they run, from the views as the
## last close left them (one tick older than on one thread). The engine's checks stay on for the
## tick's thread. Decided once, at the first physics step (`_decide_thread`): the thread started,
## then every view detached; a thread that will not start leaves the game on one thread, attached,
## for the session. The main thread touches the simulation beside open steps only after `settle`
## (a request the HUD sends that is no command, a load's end: Flow's), and ends the thread before
## the tree is taken down (`end_thread`: the window's close, and whoever quits by code first). `run`
## (a test's, a tool's) is always the one-thread path.
##
## **Ticks in a row** (`TickRow`, core/sim/tick_row.gd; core/sim/README.md, "Ticks in a row"): a late frame's
## further physics steps ask the tick's thread for one more tick each, which it runs after the first beside
## the drawing (`_step_row`), so the main thread waits for none of them. The same ticks in the same order,
## each tick's input frames the first's held on (`Frames.repeat_tick`); a tick that needs the main thread at
## its end stops the row (`_row_goes_on`) and the rest run first in the next drawn frame.
##
## **The views detached** (`detach_views`, perf plan T4-11h; the threaded mode's, and a test's mode of
## the game on one thread): every view reads copies of its own, filled by the hand-overs above and
## nothing else, as a frame drawn beside the tick's own thread does. Rule R3 (core/sim/README.md, "The
## hand-over"): a hand-over is the main thread's (the close, a run's start, a snapshot restored,
## `TreeLater.on_main`'s work), never a step's; `SimDoors.handed` tells one called in the steps.
## Attached (the game on one thread) the views read the simulation itself.
##
## The Tick knows no area. Each joins it in its `_ready` (`SimArea.join`, core/sim/sim_area.gd)
## and names its steps, its run's start and the rules it takes; the Tick calls those, in the order
## of STEPS and RUN_ORDER, the keys it is written in. So the order is written in one place and nothing else
## is: a new area adds its key here and joins. The keys are only names; the Tick calls nothing by
## name. Only the actor table (core/actors) and the frames service are its own, by type.
##
## This is the order the scene tree gave them before N3 (the autoloads first, in project order,
## then the bodies of the world, then the frame's `_process` timers), so the game plays as it did.
## Nothing in the simulation has a `_physics_process` or a `_process` of its own for the game;
## drawing stays in `_process` (view).
##
## **What the tick steps:** an area while it is `ticking` and its node may process
## (`SimArea.is_stepped`; the node's half, `SimArea.may_step`, is asked at the open and again after
## an `on_main`'s work, `TreeLater.after_main`, and the steps read that list); a body while its own `ticking` is on (an Actor's; a totem, which
## Entities steps, is off). `set_ticking` turns an area off, so a test steps it by hand.
##
## **Stops are the game's state** (online-ready N4; `sim.gd`): while the sim is stopped
## (`stop(reason)`: the pause menu) a tick runs the input frames and only
## the steps that run through every reason it is stopped for (`SimArea.Step.own_stops`); while it
## is held (`hold`: a downed wizard, a boss's death, a number of ticks), the frames alone. Presses
## made meanwhile carry to the first tick that steps (`Frames.stood`). The tree's pause is only the
## picture's: the Tick pauses the tree while the sim is stopped (not while it is held: the drawing
## runs on through a hold), and nothing in the simulation reads it. A tree paused while the sim is
## not stopped (the pause menu while a replay plays) runs no tick at all.
##
## **Time:** `step(delta)` keeps its signature everywhere, and the delta is always `DT`, 1/60 of a
## second, or 1/30 in a run whose rules say 30 ticks a second (`rate`, `take_rate`; a count of ticks
## tuned at 60 is read through `at_rate`): the game never scales the engine's time (N4). A physics step runs the ticks the frames
## service says (`Frames.begin_step`): one, but for a live replay (the online client; netcode spike
## S1) none while its next tick has not arrived and up to three to catch up. A slow frame runs up
## to `max_physics_steps_per_frame` physics steps; a faster game (a test, a benchmark) raises the tick rate,
## `Engine.physics_ticks_per_second`. `count` is the ticks since the run began (`begin_run`), or
## since the game began before any run, stopped and held ticks too.
##
## **A run's start** (`begin_run`, online-ready N3b and N11): the run's seed, rules, unlocks (the
## save flags it plays by, run generation RG6) and meta (the meta progression it plays by, MP3a,
## `Sim.meta`) come from the frames service (a replay's while one
## records or plays, else this machine's; `Frames.next_run`),
## the rules go to every area that takes them, then each area is renewed in RUN_ORDER, the actor
## table last. A change to the rules while a run plays is the command `shot_cap_requested`, applied
## at the next tick's start (and recorded with it).
##
## No `class_name` (it would hide the autoload): preload it, `const TickScript := preload(...)`.

const ActorsScript := preload("res://core/actors/actors.gd")
const EventsScript := preload("res://core/events/events.gd")
const FramesScript := preload("res://core/sim/frames.gd")

## The rate the game's counts of ticks were tuned at (`at_rate`).
const TUNED_RATE: int = 60
## The ticks a second the run plays at (its `SessionRules.sim_rate`, one of `SessionRules.SIM_RATES`:
## 60 by default, 30 the owner's trial of 2026-12-14), 60 until a run says
## otherwise. Set only by `take_rate`: at a run's start and whenever the run's rules say another (a
## snapshot restored, an online client's run). Never read from the machine in a run.
static var rate: int = 60
## A tick's seconds: 1 / `rate` (1/60 by default). `step(delta)` is always handed this.
static var DT: float = 1.0 / 60.0
## Whether a run's rate also sets the engine's physics steps (`take_rate`'s `engine`). The unit host
## turns it off (tests/support/suite.gd): a test counts game time in frames, a tick a frame.
static var paces_engine: bool = true
## The engine's physics steps a second at TUNED_RATE, kept as a rate other than it is first taken
## (0: none kept), so the engine's rate is worked out from it, never rounded again and again.
static var _engine_at_tuned: int = 0
## Before every other node's physics step.
const PRIORITY: int = -1000
## How long the main thread goes on with work in slices before it draws a frame (`_settle_a_slice`).
const SLICE_USEC: int = 20000
## The same while a picture moves over that work (`TreeLater.Picture`): the frame is the picture's.
const MOVING_SLICE_USEC: int = 3000
## The step of the actors' bodies, the Tick's own.
const BODIES: StringName = &"bodies"
## The written order of the steps (`SimArea.steps`' keys): the services, the bodies, the ground
## cover (it reads where the bodies stood after their move, ground cover GC5), the tides (BJ1: they wash
## who stands in a wave then), the items and the
## coins on the floor (taken where the bodies stand now; connected biomes CB10), then the
## run's rules and timers (Flow's: the intro, the run's end; Coop's: the view the
## camera is fitted to, the revives), then the hub's meta (Progression's: its ledger's change of the
## tick held for the next run, meta progression MP5).
const STEPS: Array[StringName] = [&"Projectiles", &"Spells", &"Combat", &"Entities", BODIES, &"Cover", &"Tide", &"Items", &"Rewards", &"Flow", &"Coop", &"Progression"]
## The order areas are renewed in at a run's start (`SimArea.renewed_by`): Entities first, whose
## `begin_run` frees the last run's totems (bodies outside Flow's world, still registered in the
## manager and Combat), so no area is renewed under a body that leaves after; then the services in
## the tick's order. The actor table goes last, once every area has let its bodies go: its births
## count from 0 again (the keys, N5).
const RUN_ORDER: Array[StringName] = [&"Entities", &"Projectiles", &"Spells", &"Combat", &"Cover", &"Tide", &"Items", &"Rewards", &"Run", &"Difficulty", &"Progression"]
## The name the actor table is part of the state under.
const ACTORS: StringName = &"Actors"
## The close's parts in `step_profile` and `step_names()`, after the steps': the hand-overs (perf plan
## T4-11h: the views' copies once detached), and the rest of the close but `ticked`'s listeners (the
## views hearing what the steps told, the tree's changes, the bodies' places).
const CLOSE_PARTS: PackedStringArray = ["close.hand_overs", "close.layings", "close.rest"]

## A tick has stepped (the last thing `run` does: its frames, its steps, the clock moved on). For
## whoever follows the game tick by tick from outside the simulation (the netcode's sessions, net/:
## they send the tick and hash its state). Nothing in the simulation may hear it: an area that
## steps joins STEPS.
signal ticked

## Ticks since the run began (or the game, before any run): the game's clock, `sim.tick`, which is
## state (a snapshot restores it, online-ready N10). Read only.
var count: int:
	get:
		return sim.tick
## The game's time and chance (`sim.gd`, online-ready N3c): the tick (`count`) and the run's seed,
## dealt at each run's start. Areas and bodies take it as their `sim` (`Sim.found`).
var sim: Sim = Sim.new()
## The services the Tick drives by type. Only tests set these; otherwise the autoloads.
var events: EventsScript = null
var frames: FramesScript = null
var actors: ActorsScript = null
## The content a run's meta names (the Registry autoload; `Sim.meta_content`, meta progression MP3b).
var registry: Node = null

## The areas joined, by name, in the order they joined.
var _areas: Dictionary[StringName, SimArea] = {}
## Every area's steps in STEPS' order, and the area of each (rebuilt when steps are added).
var _order: Array[SimArea.Step] = []
var _order_area: Array[SimArea] = []
## The areas that hand the views what they read at a tick's end (`SimArea.hands_views`), found with
## the order.
var _handing: Array[SimArea] = []
## The steps `_order` was built from (`_steps_known`), to see one added since.
var _steps_seen: int = -1
## Whether each step's area may step now, by `_order`'s index (1 or 0; the bodies' 0): the node's half
## of `SimArea.is_stepped`, worked out by the main thread (`_mark_may_step`).
var _may_step: PackedByteArray = PackedByteArray()
## The tick in hand, from its open to its close: stopped or held as the open found it, whether the
## frames service ticks, and whether its steps ran.
var _stopped: bool = false
var _held: bool = false
var _ticks_frames: bool = false
var _stepped: bool = false
## Whether the tree's pause last shown was the sim's stop (`_show_stop`).
var _shown_stopped: bool = false
## The open actor ids of this tick, in order (reused).
var _ids: PackedInt32Array = PackedInt32Array()
## Each body's name in `state_areas` by actor id ("actor 3"), made once (the spread hash asks for
## the areas every tick).
var _body_names: PackedStringArray = PackedStringArray()
## Each step's time, summed over the ticks run since it was sized (microseconds; by `step_names()`
## index, the bodies' step among them, then the close's parts, CLOSE_PARTS: its hand-overs, its
## layings (`TreeLater.run_layings`: a biome's pieces laid and freed, open-world OW10c) and the rest). Empty in the game,
## where a tick reads no clock and pays one check. A benchmark or the performance overlay (`DevView`) hands the clock (`profile_clock`,
## microseconds) and calls `profile_steps`: the Tick never reads real time itself
## (core/sim/README.md), as the projectile manager's `step_profile`.
var step_profile: PackedInt64Array = PackedInt64Array()
## The close's hand-overs by part, under the same profile (perf plan T4-11i, gate 1: where the
## hand-overs' time goes): each handing area's `hands_views` in `_handing`'s order, then the bodies'
## rows (`Actor.write_views`) and the actor table's (`Actors.hand_view`), summed over `_hand_views`,
## `_hand_views_again` and `_hand_laid`; named by `hand_names()`. Empty with no profile.
var hand_profile: PackedInt64Array = PackedInt64Array()
var profile_clock: Callable = Callable()
## The close's hand-overs' time in the close being timed (microseconds; `_hand_views`,
## `_hand_views_again` and `_hand_laid`), for `step_profile`'s CLOSE_PARTS.
var _close_handing: int = 0
## Under the same profile, summed since `profile_steps` (microseconds): the opens' time (the main
## thread's, `open`) and, in the threaded mode, the main thread's waits for the steps beside it
## (`_wait_steps`: the steps' time left when the frame's work was done first).
var open_usec: int = 0
## The bodies' view rows are written at the steps' end into their back rows and swapped in at the
## close (perf plan T4-11l, `_write_back_rows`): on in the threaded mode, where the steps run on the
## tick's thread, so the main thread copies no body; a test may set it on one thread.
var rows_on_steps: bool = false
## The back rows were written since the last close's swap (`_hand_views` swaps once, then copies).
var _rows_written_back: bool = false
## The ids the back rows' writer walks: the steps' own, never the close's or the frame's lists; the
## bodies it wrote, which the close swaps (`Actor.swap_views`), and how many.
var _back_ids: PackedInt32Array = PackedInt32Array()
var _back_bodies: Array = []
var _back_count: int = 0
## Under the profile: the back rows' time (microseconds), on whichever thread ran the steps.
var back_rows_usec: int = 0
var wait_usec: int = 0
## The bodies' looks are stepped once a drawn frame, after its ticks (`_process`,
## `Actor.step_looks_due`), not in every tick (performance, 2026-11-17: a slow frame runs several
## ticks, and each one's look was drawn over by the next). Off: in every tick, as a body stepped by
## hand. The view's, never the game's: no tick reads it.
var looks_per_frame: bool = true
## The open actor ids for `_process` (reused).
var _view_ids: PackedInt32Array = PackedInt32Array()
## True inside the engine's physics step (`_physics_process`): a close there turns the drawn places
## at the fraction's start; one outside holds them (`_turn_drawn`).
var _in_physics: bool = false
## The waited mode (the class doc): each tick's steps run on the tick's own thread while the main
## thread waits. A test sets it; where the thread cannot be made (a build without threads, a web
## start given up) or was lost, the steps run on the caller's thread as ever.
var waited: bool = false
## In the waited mode, the engine's checks of a node's calls kept on for the tick's thread
## (`TickThread.checked`): what a step calls of the main thread's is refused and logged, so the game
## no longer computes the same. Only the guard's count sets it.
var waited_checked: bool = false
## The tick's own thread, made at the first waited or threaded tick and ended as the Tick goes
## (`end_thread`).
var thread: TickThread = null
## Whether this Tick asks for the threaded mode (the class doc): for the game's Tick the machine's
## setting (`SimThreadSetting.at_start`, read as it enters the tree); for any other (a test's own)
## false unless its test sets it. Taken at the first physics step (`_decide_thread`); a test may
## switch between ticks with `go_threaded` and `go_one_thread`.
var thread_asked: bool = false
## The threaded mode (the class doc): each physics step's last tick runs its steps on the tick's own
## thread while the frame is drawn. Only `_decide_thread` and `go_one_thread` set it.
var threaded: bool = false
## Whether the first physics step has taken `thread_asked`.
var _thread_decided: bool = false
## A tick whose steps were handed beside the frame and whose close is owed (`settle`), and whether
## those steps were waited for already (`_wait_steps`: the flags given back).
var _close_owed: bool = false
## A tick's work on the main thread done over several frames (`_settle_a_slice`): the drawn frame that did
## the last slice, when it began, the due ticks still to run after it, and whether the tree was paused before.
var _slice_frame: int = -1
var _slice_since: int = 0
var _due_left: int = 0
var _sliced: bool = false
var _paused_before: bool = false
var _steps_waited: bool = true
## The ticks in a row (the class doc): their count, the drawn frame whose physics steps may ask for more, the
## bodies' places at the end of the row's last tick but one (`_turn_row`), and what a tick of it began with
## (`_row_goes_on`).
var row: TickRow = TickRow.new()
var _row_frame: int = -1
## The drawn frame that opened a tick last and the ticks it opened or asked of a row: never more than the
## physics steps the engine gives a frame (`_ask_row`).
var _count_frame: int = -1
var _frame_ticks: int = 0
var _row_places: PackedVector2Array = PackedVector2Array()
var _row_openings: int = 0
var _row_asks: int = 0
## A test's: every threaded tick opened asks for this many more at once, with no late frame needed. Such a row is
## waited for to its end and none joins it, so how fast the thread is decides nothing: which ticks hold on the
## input of the one before is the same each time the test is played.
var row_ahead: int = 0
## Who hears `ticked`, and what says whether it follows the game tick by tick now (`follow`).
var _followers: Dictionary[Callable, Callable] = {}
## Drawn frames whose scripts began while a tick's steps ran beside them (`_process`): the threaded
## mode's overlap, counted since the game began. Tests and benchmarks read it; the game never does.
var frames_beside: int = 0
## Ticks opened since the game began (`open`), held ones too: who follows the ticks from outside
## counts their starts by it (a test's runner keeping one tick a drawn frame,
## tests/smoke/four_bot_runner.gd); the game never reads it.
var opened: int = 0
## Whether every view reads copies of its own (`detach_views`): a test's mode of the game.
var views_detached: bool = false
## The ids in play before a close's tree changes or its layings, and those that came into play in them
## (`_find_entered`; reused).
var _before_ids: PackedInt32Array = PackedInt32Array()
var _entered_ids: PackedInt32Array = PackedInt32Array()
## The bodies' nodes found moved past the body table (their node set, not their row) as their
## places are shown after the ticks' steps (`Actor.show_places`), summed since the game began: 0
## while every move goes through the table (perf plan C6, C6f). Tests read it; the game never does.
var places_moved_past: int = 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = PRIORITY


func _ready() -> void:
	if events == null:
		events = EventBus.of(self)
	if frames == null:
		frames = get_node_or_null(^"/root/Frames") as FramesScript
	if frames != null:
		# Its seats' and runs' changes on the main thread meet the game between ticks (`settle`).
		frames.settle_tick = settle
	if actors == null:
		actors = get_node_or_null(^"/root/Actors") as ActorsScript
	if registry == null:
		registry = get_node_or_null(^"/root/Registry")
	# Where the sim finds what its meta names, also for a restore before any run's start.
	sim.meta_content = registry
	if events != null:
		events.listen(&"shot_cap_requested", _on_shot_cap_requested)
		events.listen(&"hit_stop_requested", _on_hit_stop_requested)
	# The bodies' canvas items put at their drawn places as the frame is drawn (view).
	if not RenderingServer.frame_pre_draw.is_connected(_put_drawn):
		RenderingServer.frame_pre_draw.connect(_put_drawn)
	if get_node_or_null(^"/root/Tick") == self:
		# The developer's view (the performance overlay, F3): the steps' time, by the clock it hands.
		DevView.main().add_measure(&"sim", "Sim", profile_steps, profiled_usec, stop_profile)


## The game's Tick for a node in the game's tree (the autoload), else null. Typed callers take it
## `as TickScript`.
## Kept as the autoload enters the tree (`_game`), not looked up: a step asks it (`Sim.found`), and
## the tick's thread looks up no node (perf plan T4-11e).
static func of(node: Node) -> Node:
	if node == null or not node.is_inside_tree():
		return null
	return _game


## The game's Tick (`of`): the node at `/root/Tick` while it is in the tree. Written by the main
## thread alone, as that node enters and leaves the tree.
static var _game: Node = null


func _enter_tree() -> void:
	if name == &"Tick" and get_parent() == get_tree().root:
		_game = self
		if not _thread_decided:
			thread_asked = SimThreadSetting.at_start()


## Add `node` as the area `name` (`SimArea.join` does this for the game's autoloads; tests call it with
## stand-ins). An area joined again under its name replaces the first.
func add_area(name: StringName, node: Node) -> SimArea:
	var area := SimArea.new(name, node)
	_areas[name] = area
	_steps_seen = -1
	return area


## The area joined as `name`, or null.
func area(name: StringName) -> SimArea:
	return _areas.get(name, null) as SimArea


## The tick steps the area whose node is `node` (`on`) or leaves it to its owner (a test that
## steps it by hand). False when `node` is no area of this Tick's.
func set_ticking(node: Node, on: bool) -> bool:
	for name: StringName in _areas:
		var joined: SimArea = _areas[name]
		if joined.node == node:
			joined.ticking = on
			return true
	return false


## The drawn frame (view): every body drawn between its last two ticks (`DrawnPlaces.follow`, at the
## engine's fraction of the next tick: core/actors/drawn_places.gd), then every body's looks, once,
## for the ticks since they last were. First of the frame's passes (the Tick is the autoloads' first
## that draws), so the views after it read the drawn places.
func _process(_delta: float) -> void:
	if _close_owed and not _steps_waited:
		frames_beside += 1
	# Between two slices the bodies' view is the last world's.
	if actors == null or _sliced:
		return
	# The frame reads the table's view (perf plan T4-10c), never the table a tick writes.
	var seen: ActorsView = actors.view
	var n: int = seen.open_ids(_view_ids)
	seen.drawn.follow(seen, _view_ids, n, Engine.get_physics_interpolation_fraction())
	if not looks_per_frame:
		return
	# Every open body's looks in one pass (perf plan F4): which are due and on screen, and their staff
	# animations, each found in one call for all of them.
	Actor.step_all_looks(seen, _view_ids, n, get_viewport())


func _physics_process(_delta: float) -> void:
	_in_physics = true
	# A physics step that runs no tick (a live replay waiting, the picture's pause): the engine's
	# fraction starts again from no turn, so the bodies are drawn at their last tick (`DrawnPlaces`).
	if step_physics() == 0 and actors != null and actors.view != null:
		actors.view.drawn.hold()
	_in_physics = false


## As the frame is drawn (`RenderingServer.frame_pre_draw`, view): the bodies' canvas items put where
## the frame's follow drew them (`DrawnPlaces.put`).
func _put_drawn() -> void:
	if actors != null and is_instance_valid(actors) and actors.view != null and not _sliced:
		actors.view.drawn.put(actors.view)


## One physics step: the ticks the frames service says are due, each `run`; returns how many ran.
## The engine's physics step calls it; a benchmark's fixed clock calls it once a drawn frame instead
## (bench/fixed_steps.gd, the engine's step switched off), never the game.
##
## In the threaded mode (the class doc) the tick whose steps ran beside the last drawn frame is waited
## for and closed first (`settle`), and the last due tick's steps are handed to the tick's own
## thread and left to run while the frame is drawn. A late frame's further steps ask that thread for one more
## tick each (`_ask_row`, the class doc, "Ticks in a row"); where no row may be, a catch-up's earlier ticks are
## each opened, waited for and closed in turn. So the close runs only here (or in `settle`), never inside a
## frame's passes, and a frame with no new tick draws the same views again.
func step_physics() -> int:
	if not _thread_decided:
		_decide_thread()
	if _ask_row():
		return 1
	if not _settle_a_slice():
		return 0
	# The run's rate, where its rules came another way than a run's start (a snapshot restored).
	if sim.rules.sim_rate != rate:
		take_rate(sim.rules.sim_rate, true)
	# First, also under a picture's pause: a live replay's feed reads what arrived and sends.
	# The ticks a slice left are run before more are asked for.
	var due: int = _due_left
	var left: bool = due > 0
	_due_left = 0
	if due == 0:
		due = frames.begin_step(DT) if frames != null and frames.auto_tick else 1
	# A pause not the sim's (the pause menu while a replay plays): the picture's alone, so no tick
	# (the replay waits).
	if get_tree().paused and not _shown_stopped:
		if left:
			_due_left = due
		return 0
	due += _row_left(due)
	for i in due:
		if i > 0 and _ask_row():
			continue
		if not _settle_a_slice():
			_due_left = due - i
			return i
		# Asked each tick: a catch-up's close (its `ticked`) may have ended the thread (a quitter's
		# `end_thread`). The looks stepped in the steps (`looks_per_frame` off, a test's) are the main
		# thread's: one thread.
		if threaded and looks_per_frame and thread != null and thread.is_started():
			_open_beside(DT)
		else:
			run(DT)
	return due


## Takes `thread_asked` (the first physics step's: every area of the game has joined by then): the
## thread started, then every view detached (a frame drawn beside the steps reads copies alone). A
## thread that will not start (on the web: not within the bounded start, core/sim/tick_thread.gd "The
## web") leaves the game on one thread, attached, with a warning, for the session.
func _decide_thread() -> void:
	_thread_decided = true
	if not thread_asked or not TickThread.available():
		return
	if not _thread_started():
		push_warning("Tick: the simulation's thread would not start; the game runs on one thread for this session (core/sim/tick.gd)")
		return
	threaded = true
	rows_on_steps = true
	TreeLater.frees_owed = true
	if not views_detached:
		detach_views()


## The threaded mode from the next physics step (a test's; the game's is decided once, at its first):
## the thread started and the views detached as `_decide_thread` does. The main thread's, between
## ticks. False where no thread can be had.
func go_threaded() -> bool:
	settle()
	thread_asked = true
	_decide_thread()
	return threaded


## Back to one thread from the next physics step (a test's): the steps in hand waited for and closed
## first. The thread is kept until the Tick goes (`end_thread`), and the views stay detached.
func go_one_thread() -> void:
	settle()
	threaded = false
	rows_on_steps = false
	_drop_back_rows()
	TreeLater.free_owed()
	TreeLater.frees_owed = false


## A tick opened and its steps handed to the tick's own thread, which runs them while the main
## thread goes on (the threaded mode); a held tick has no steps and is closed at once. The steps'
## flags are said here, on the main thread, before the hand-over, and given back by `_wait_steps`:
## the tick's thread writes none of them (perf plan T4-11d, "for T4-11j").
func _open_beside(delta: float) -> void:
	if not open(delta):
		close()
		return
	if thread == null or not thread.is_started() or thread.is_open():
		# No thread to hand to after all (ended or lost since): this tick on one thread.
		steps(delta)
		close()
		return
	thread.checked = true
	_flags_for(thread.id())
	TreeLater.flags_to = _flags_for
	_steps_begin()
	_close_owed = true
	_steps_waited = false
	_begin_row()
	thread.hand(_step_row.bind(delta))


## `ticked` heard by `listener`, which follows the game tick by tick only while `now` says so (the netcode's
## sessions, while one plays). Meanwhile, and while anything else hears `ticked`, no ticks are run in a row:
## a row is closed once, after its last tick.
func follow(listener: Callable, now: Callable) -> void:
	ticked.connect(listener)
	_followers[listener] = now


func _is_followed() -> bool:
	for connection: Dictionary in ticked.get_connections():
		var now: Callable = _followers.get(connection[&"callable"], Callable())
		if not now.is_valid() or bool(now.call()):
			return true
	return false


## Whether the tick just opened may be the first of a row: what only the main thread can say, and what
## stands still for the length of a row. (A node a command of the open freed goes at the close: it must not
## step on in the row's further ticks.)
func _may_row() -> bool:
	return TickRow.on and not _stopped and (_in_physics or row_ahead > 0) and frames != null and frames.may_repeat() and not get_tree().paused and not TreeLater.owes() and not _is_followed()


func _begin_row() -> void:
	var may: bool = _may_row()
	var frame: int = Engine.get_process_frames()
	_frame_ticks = _frame_ticks + 1 if _count_frame == frame else 1
	_count_frame = frame
	_row_frame = frame if may else -1
	_row_openings = actors.openings if actors != null else 0
	_row_asks = TreeLater.on_main_calls
	row.begin(row_ahead if may else 0)


## A late frame's further physics step: its tick asked of the row begun in the same drawn frame. False where
## there is none, or its last tick is done already: this step then waits, closes and opens as ever. Past the
## ticks a frame may run (the last row's, left to this one, were first) it is dropped, as the engine drops the
## steps past `max_physics_steps_per_frame`: the game runs slower, and no debt piles up.
func _ask_row() -> bool:
	if row_ahead > 0:
		# (A test's: a tick the last row left opens its own, whether or not the thread is still at the one under way.)
		return false
	if not _close_owed or _steps_waited or _sliced or not _in_physics or _row_frame != Engine.get_process_frames() or _steps_seen != _steps_known():
		return false
	if _frame_ticks >= Engine.max_physics_steps_per_frame:
		return true
	if not row.ask():
		return false
	_frame_ticks += 1
	return true


## The ticks the last frame's row left, run before this frame's own (`due`), as many as a frame may run (none
## into a replay, whose ticks are its own).
func _row_left(due: int) -> int:
	var most: int = Engine.max_physics_steps_per_frame - due
	return row.take_left(most if frames != null and not frames.is_playing() else 0)


## The tick's thread: the steps of the tick handed to it, then of each further tick of its row, with what
## lies between two ticks that no view and no node is asked for (the close's clock, the open's input frames).
func _step_row(delta: float) -> void:
	_step_areas(delta)
	while row.goes_on(_row_goes_on()):
		_keep_row_places()
		sim.tick += 1
		opened += 1
		frames.repeat_tick(delta)
		_step_areas(delta)
	_write_back_rows()


## Whether the next tick may begin without the main thread, asked at a tick's end on the tick's thread: not
## where the close has the tree to change or a laying to make, a body came into play, the steps asked the
## main thread for work (a world swapped), the game stops or holds, the run's rate changed, or a staff button
## is held through a stop (`Frames.may_go_on`).
func _row_goes_on() -> bool:
	return TreeLater.waiting() == 0 and not TreeLater.layings_waiting() and TreeLater.on_main_calls == _row_asks and (actors == null or actors.openings == _row_openings) and sim.hold_left <= 0 and not sim.is_stopped() and sim.rules.sim_rate == rate and frames != null and frames.may_go_on()


## The bodies' places as the tick just stepped left them, kept for the drawing between it and the next. A
## copy of the numbers: the native steps write the table's own array where it lies.
func _keep_row_places() -> void:
	if actors != null:
		_row_places.clear()
		_row_places.append_array(actors.places)


## The main thread's one wait for the threaded mode's open steps: the tick whose steps run on the
## tick's own thread is waited for (`TickThread.wait`, which serves meanwhile what that thread asks,
## `TreeLater.on_main`) and closed now. From its return until the next physics step the simulation
## is the main thread's, as between ticks on one thread: whatever on the main thread touches the
## simulation outside a tick (a request the HUD sends that is no command, a load's end, a test, a
## benchmark's set-up) calls it first. Nothing when no steps are open, on the tick's thread, and
## inside the wait itself (an `on_main`'s work the main thread does there is the steps' own).
func settle() -> void:
	if not _close_owed or not _may_wait():
		return
	_close_after(_wait_steps())


## The open steps' tick closed, their wait `done` or given up.
func _close_after(done: bool) -> void:
	_close_owed = false
	# Steps given up (a watchdog's) may still run on the thread left behind: no close beside them.
	if not done:
		_drop_back_rows()
	if done:
		close()
		# What was freed outside the steps meanwhile goes now, after the close, as the engine's
		# deletion at the physics step's end does on one thread.
		TreeLater.free_owed()


## `settle` for a physics step: it may leave long work the steps asked of the main thread between two of its
## slices (`TreeLater.on_main_in_slices`: a run's world made), so a frame is drawn; false then, and the next
## drawn frame's first step does the next slice. The tree is paused meanwhile, so nothing but what runs
## through a pause (the loading screen, the HUD's panels, the net) meets the half-made world. Any other
## `settle` does all that is left at once. The steps' thread is parked throughout: the tick computes the same.
func _settle_a_slice() -> bool:
	if not _close_owed or not _may_wait():
		return true
	var frame: int = Engine.get_process_frames()
	if _sliced and frame == _slice_frame:
		# A late frame's further physics steps: one slice a drawn frame.
		return false
	_slice_frame = frame
	_slice_since = Time.get_ticks_usec()
	TreeLater.slice_over = _slice_over
	var done: bool = _wait_steps(true)
	TreeLater.slice_over = Callable()
	if done or not thread.is_half_done():
		_end_slices()
		_close_after(done)
		return true
	if not _sliced:
		_sliced = true
		_paused_before = get_tree().paused
		get_tree().paused = true
	return false


func _slice_over() -> bool:
	return Time.get_ticks_usec() - _slice_since >= (MOVING_SLICE_USEC if TreeLater.picture != TreeLater.Picture.STANDS else SLICE_USEC)


## The tree goes on as it was before the first slice, or as asked since (`pause_after_slices`).
func _end_slices() -> void:
	if not _sliced:
		return
	_sliced = false
	if is_inside_tree():
		get_tree().paused = _paused_before


## The tree's pause for one who sets it itself in a drawn frame (the pause menu while a replay plays): at once, or,
## between two slices, once they are done.
func pause_tree(on: bool) -> void:
	if _sliced:
		_paused_before = on
	else:
		get_tree().paused = on


## True where the caller may wait for open steps: not the tick's thread itself, and not the main
## thread inside the wait already (an `on_main`'s work it does there is the steps' own).
func _may_wait() -> bool:
	return not TickThread.in_steps() and not (thread != null and thread.is_waiting())


## The row under way begins no further tick: those not begun are the next frame's.
func _take_back_row() -> void:
	var back: int = row.take_back()
	if _count_frame == Engine.get_process_frames():
		# Counted again as they open.
		_frame_ticks = maxi(_frame_ticks - back, 0)


## The open steps waited for and their flags given back (`settle`'s first half; `_join_thread`'s,
## where no close may follow): false when the wait was given up (`TickThread.give_up`). The caller
## asks `_may_wait` first.
## With `may_leave` false too between two slices (`_settle_a_slice`): nothing is given back yet.
func _wait_steps(may_leave: bool = false) -> bool:
	if _steps_waited:
		return true
	# A tick of the row not begun is the next frame's: the wait is for the one that runs.
	if row_ahead == 0:
		_take_back_row()
	if not may_leave:
		_end_slices()
	var since: int = _profile_now()
	var done: bool = thread.wait(may_leave) if thread != null else true
	wait_usec += _profile_now() - since
	if not done and thread.is_half_done():
		return false
	if row_ahead > 0:
		_take_back_row()
	_steps_waited = true
	_steps_end()
	_flags_for(ViewLater.ANYONE)
	TreeLater.flags_to = Callable()
	if not done:
		push_error("Tick: the wait for the steps on the tick's thread was given up (a step that never returns); the thread is left behind (core/sim/tick.gd)")
	return done


## One tick of `delta` seconds (the game's is always DT), in the written order (see the class doc):
## its three parts one after another, on the caller's thread.
func run(delta: float) -> void:
	# A threaded tick's steps still open (a test's run by hand between physics steps): closed first.
	settle()
	if open(delta):
		if waited and _thread_started():
			thread.checked = waited_checked
			# On the tick's own thread the steps' flags are that thread's alone (perf plan T4-11d):
			# what the main thread relays, frees, adds or moves beside the open steps is done at
			# once. Said here, on the main thread with the tick's thread parked, from before the
			# hand-over (the open's `ViewLater.holding` is that thread's before it wakes) until
			# the wait is over, so no other thread ever finds a flag on and anyone's.
			_flags_for(thread.id())
			TreeLater.flags_to = _flags_for
			var done: bool = thread.run(steps.bind(delta))
			# Anyone's again for the close, as on one thread; after lost steps too, whose own
			# flags stand (never for a thread left behind).
			_flags_for(ViewLater.ANYONE)
			TreeLater.flags_to = Callable()
			if not done:
				push_error("Tick: the wait for the steps on the tick's thread was given up (a step that never returns); the thread is left behind (core/sim/tick.gd)")
		else:
			steps(delta)
	close()


## The tick's own thread, made at its first use: false where there is none to have.
func _thread_started() -> bool:
	if thread == null:
		thread = TickThread.new()
	return thread.start()


## Ends the tick's own thread, if one was made: its steps in hand are waited for and their tick
## closed (`settle`), then it is joined; the game goes on on one thread. As the window is closed
## (`NOTIFICATION_WM_CLOSE_REQUEST`), and whoever quits by code (`SceneTree.quit`) or takes the game
## down (a test's fresh game) calls it first: the engine takes the tree down from its last node
## first, and the areas after the Tick would leave it while the steps still run.
func end_thread() -> void:
	if not _may_wait():
		push_error("Tick: end_thread called on the tick's thread or inside the main thread's wait for it (an on_main's work): it would wait on itself (core/sim/tick.gd)")
		return
	settle()
	_join_thread(false)


## The thread joined and the threaded mode over; steps still open waited for first. With `leaving`
## (the Tick leaving the tree or freed: the areas after it may be gone already, so no close can be
## made) a close still owed is dropped, and the steps' words with it, so nothing of them outlives
## this Tick (the flags are static). Their kept lists stay (`ViewLater`'s calls, `TreeLater`'s
## changes): a later close drops a call whose listener is gone and a change whose node is.
func _join_thread(leaving: bool) -> void:
	if not _may_wait():
		push_error("Tick: the tick's thread ended from itself or inside the main thread's wait for it (core/sim/tick.gd)")
		return
	_wait_steps()
	if _close_owed and leaving:
		_close_owed = false
		_drop_back_rows()
		ViewLater.holding = false
		TreeLater.holding = false
		TreeLater.ticking = false
		TreeLater.drop_layings()
	threaded = false
	rows_on_steps = false
	if TreeLater.frees_owed:
		TreeLater.frees_owed = false
		TreeLater.free_owed()
	if thread != null:
		thread.end()
		thread = null


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_put_drawn):
		RenderingServer.frame_pre_draw.disconnect(_put_drawn)
	if _game == self:
		_game = null
	# Leaving the tree (its close cannot be made here): `end_thread` is the quitter's, before.
	_join_thread(true)
	if _game == null:
		# No close will come for a tick it opened: its layings go with it (open-world OW10a).
		TreeLater.ticking = false
		TreeLater.drop_layings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and thread != null:
		_join_thread(true)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		# The window closes: the tree goes after this frame, from its last node first.
		end_thread()


## A tick's first part (the main thread's): the input frames and the commands, the stop shown, held
## or stopped decided, and which areas may step. True when the tick has steps (`steps` is its next
## part), false for a held tick, which has none; `close` ends either.
func open(delta: float) -> bool:
	var since: int = _profile_now()
	var steps_due: bool = _open(delta)
	open_usec += _profile_now() - since
	return steps_due


func _open(delta: float) -> bool:
	opened += 1
	_stepped = false
	# A laying asked from here to the close waits for the close (`TreeLater.lay`, open-world OW10a).
	TreeLater.ticking = true
	# The views' handlers of what the tick tells are made after its steps (`ViewLater`, perf plan T4-9).
	ViewLater.holding = true
	# The frames run in every tick, stopped and held too (a command still arrives then).
	_ticks_frames = frames != null and frames.auto_tick
	if _ticks_frames:
		frames.tick(delta)
	# The frames' commands may have stopped the game or let it go: the picture follows at once, so
	# the tree is never paused while the game goes.
	if is_inside_tree():
		_show_stop()
	_stopped = sim.is_stopped()
	_held = not _stopped and sim.hold_left > 0
	if _held:
		sim.hold_left -= 1
		return false
	if _steps_seen != _steps_known():
		_build_order()
	# After the stop is shown: a step through its stop is asked under the pause just set.
	_mark_may_step()
	return true


## A tick's second part: every step in order and nothing else; while the game is stopped, only those
## that run through its stops. It asks the scene tree nothing of an area (`_may_step`, the open's).
func steps(delta: float) -> void:
	_steps_begin()
	_step_areas(delta)
	_write_back_rows()
	_steps_end()


## The views' back buffers (the areas' that have them, `SimArea.hands_back`) and the bodies' back
## rows, written after the steps' loop (`_step_row`, once a row, or `steps`: on the tick's thread in
## the threaded mode) once every area stepped (perf plan T4-11l, `Actor.write_back_views`): the close then swaps them in
## (`_hand_views`) instead of copying them on the main thread. Only with `rows_on_steps`.
func _write_back_rows() -> void:
	if not rows_on_steps or actors == null or actors.view == null or not actors.view.detached:
		return
	var since: int = _profile_now()
	for area: SimArea in _handing:
		if area.hand_back.is_valid() and area.node != null and is_instance_valid(area.node):
			# Only around the back buffer's own writer: R3's check stays on for everything else.
			SimDoors.writing_back = true
			area.hand_back.call()
			SimDoors.writing_back = false
	_back_count = Actor.write_back_views(actors, _back_ids, actors.open_ids(_back_ids), _back_bodies)
	back_rows_usec += _profile_now() - since
	_rows_written_back = true


## Back rows written for a close that will not come (its steps given up, the Tick leaving, back to one
## thread): forgotten, so no later close swaps them in. The front rows stay as the last close left them.
func _drop_back_rows() -> void:
	_rows_written_back = false
	_back_count = 0
	_back_bodies.fill(null)


## The steps' words, said as they begin (`steps`; the threaded mode's on the main thread, before the
## hand-over): the steps write the bodies' rows alone, their nodes shown after (perf plan C6f); the
## tree's changes wait for the close; after an `on_main`'s work the areas that step are found again.
func _steps_begin() -> void:
	Actor.views_later = true
	TreeLater.holding = true
	TreeLater.after_main = _mark_may_step
	Sim.stepping = sim


## The steps' words given back as they end (`steps`; the threaded mode's once they were waited for).
func _steps_end() -> void:
	Actor.views_later = false
	TreeLater.after_main = Callable()
	Sim.stepping = null
	_stepped = true


## The steps' loop alone: on the caller's thread, or the tick's own.
func _step_areas(delta: float) -> void:
	var timed: bool = not step_profile.is_empty()
	var since: int = 0
	if not _stopped and actors != null:
		# Whose time stands still in these steps (the Pocket Watch): one answer for all of them.
		actors.stopped.step(delta)
	for i in _order.size():
		var step: SimArea.Step = _order[i]
		if _stopped and not step.runs_through(sim.stops):
			continue
		if timed:
			since = profile_clock.call()
		if step.key == BODIES:
			_step_bodies(delta)
		elif _order_area[i].ticking and _may_step[i] != 0 and step.call.is_valid():
			step.call.call(delta)
		if timed and i < step_profile.size():
			step_profile[i] += int(profile_clock.call()) - since


## The steps' flags hold for the thread `thread` alone (`ViewLater.ANYONE`: for whoever asks, as on
## one thread, where it is never called). `run`'s, around steps handed to the tick's own thread. `ViewLater.holding`, `TreeLater.holding` and `Actor.views_later` each keep whose
## they are beside them, so their hot paths ask a member of their own; `Sim.stepping` is asked only
## where `TreeLater.held` said yes (`Actor.enter_play`). Also `TreeLater.on_main`'s, for the length
## of its work (`TreeLater.flags_to`): the main thread does it in the tick's thread's place.
func _flags_for(thread: int) -> void:
	ViewLater.holding_for = thread
	TreeLater.holding_for = thread
	Actor.views_later_for = thread


## A tick's last part (the main thread's): what the views read is handed over, they hear what the
## steps told, the tree's changes are made and the bodies' places shown (after steps only); then the
## clock moves on and `ticked` is sent. A held tick has no steps, and hands over only to detached
## views (what its open's commands changed; attached views read it already).
func close() -> void:
	var timed: bool = step_profile.size() == _order.size() + CLOSE_PARTS.size()
	var since: int = int(profile_clock.call()) if timed else 0
	_close_handing = 0
	if _stepped:
		_stepped = false
		_show_steps()
	else:
		if views_detached:
			_hand_views()
		_turn_drawn()
	# The layings the tick asked (a biome's pieces laid and freed round the players, open-world OW10a,
	# `TreeLater.lay`): at its boundary, the steps done and their views and tree changes made, then
	# what the views read handed over again, no more than a laying changes (`_hand_laid`).
	TreeLater.ticking = false
	var layings: int = 0
	if TreeLater.layings_waiting():
		var openings: int = actors.openings if actors != null else 0
		var births: int = actors.births() if actors != null else 0
		var goings: int = actors.goings if actors != null else 0
		var before: int = actors.open_ids(_before_ids) if actors != null else 0
		var laid_from: int = _profile_now()
		TreeLater.run_layings()
		layings = _profile_now() - laid_from
		if actors != null and (actors.births() != births or actors.goings != goings):
			# A body made or gone in the laying: its set-up wrote the areas.
			_hand_views_again(openings, before)
		else:
			_hand_laid(openings, before)
	if (_stopped or _held) and _ticks_frames:
		frames.stood()
	# The play parents' transforms the tick's thread reads in its next steps (`Actor.parent_xform_now`),
	# taken after this close's tree changes and layings.
	Actor.keep_play_parents()
	# A tick held or stopped without steps: what it told is heard now.
	ViewLater.run()
	if timed:
		step_profile[_order.size()] += _close_handing
		step_profile[_order.size() + 1] += layings
		step_profile[_order.size() + 2] += int(profile_clock.call()) - since - _close_handing - layings
	sim.tick += 1
	ticked.emit()


## The steps' end as the views and the tree see it, in this order.
func _show_steps() -> void:
	_turn_row()
	_hand_views()
	_turn_drawn()
	var openings: int = actors.openings if actors != null else 0
	var before: int = actors.open_ids(_before_ids) if actors != null else 0
	# The views hear what the steps told (perf plan T4-9, core/sim/view_later.gd), before the tree's
	# changes and the bodies' places: they meet the nodes as the steps left them.
	ViewLater.run()
	# The tree's changes the steps asked for (perf plan change 4, core/sim/tree_later.gd).
	TreeLater.run()
	if views_detached and actors != null and (actors.openings != openings or actors.open_ids(_ids) != before):
		# A body entered or left play there (its `_ready`, its freeing): its set-up wrote the areas and
		# the table after the hand-over, so the views are handed them again (perf plan T4-11h).
		_hand_views_again(openings, before)
	if actors != null:
		# The bodies' places are the body table's (perf plan C6): each node, their view, set from its
		# row after the steps.
		places_moved_past += Actor.show_places(actors, _ids, actors.open_ids(_ids))


## Before the hand-over: the bodies' drawn places turn to the row's last tick but one, so that they are drawn
## between its last two ticks (`_turn_drawn` turns to the last). Every body is the last hand-over's: a tick a
## body came into play in ends its row.
func _turn_row() -> void:
	if row.ran == 0 or actors == null or actors.view == null:
		return
	var seen: ActorsView = actors.view
	seen.drawn.turn_to(seen, _view_ids, seen.open_ids(_view_ids), _row_places)
	row.ran = 0


## Once a tick, after the hand-over and before the views hear what it told: each body's drawn place
## turns to this tick (`DrawnPlaces.turn`, core/actors/drawn_places.gd), the line it is drawn on from
## the frames after it. A tick held or stopped turns too: its bodies stand, so they are drawn still.
func _turn_drawn() -> void:
	if actors == null or actors.view == null:
		return
	var seen: ActorsView = actors.view
	seen.drawn.turn(seen, _view_ids, seen.open_ids(_view_ids))
	if not _in_physics:
		# A close outside the engine's physics step (a `settle` the frame calls in the threaded mode, a
		# tick run by hand): the fraction does not measure from it, so drawn at the tick till the next.
		seen.drawn.hold()


## What the views read is handed over (perf plan T4-10, R3: the main thread's, the tick parked): each
## area's (`SimArea.hands_views`), then each body's view row (`Actor.write_views`, T4-10d) and the
## actor table's (`Actors.hand_view`, T4-10c: the Tick's own by type, as its places are; it is no
## area), so a frame sees the rows and the table of one tick. The rows only while the table's view
## is detached.
func _hand_views() -> void:
	var since: int = _profile_now()
	var at: int = since
	for i in _handing.size():
		var area: SimArea = _handing[i]
		if area.node != null and is_instance_valid(area.node):
			# Back buffers written at the steps' end are traded in front, nothing copied (T4-11l).
			if _rows_written_back and area.trade_views.is_valid():
				area.trade_views.call()
			else:
				area.hand_views.call()
		at = _hand_part(i, at)
	if actors != null:
		if actors.view != null and actors.view.detached:
			if _rows_written_back:
				# The steps wrote the back rows (`_write_back_rows`): they trade places, nothing copied.
				Actor.swap_views(_back_bodies, _back_count)
			else:
				Actor.write_views(actors, _ids, actors.open_ids(_ids))
		_rows_written_back = false
		at = _hand_part(_handing.size(), at)
		actors.hand_view()
		_hand_part(_handing.size() + 1, at)
	_close_handing += _profile_now() - since


## The views handed over again after the close's tree changes or its layings opened or closed an id:
## each area's, the rows of the bodies that came into play there (`_hand_entered`), and the table's.
func _hand_views_again(openings: int, before: int) -> void:
	var since: int = _profile_now()
	var at: int = since
	# Every area's again, whole (the shots' view copied a second time): only in a close whose tree
	# changes or layings opened or closed an id.
	for i in _handing.size():
		var area: SimArea = _handing[i]
		if area.node != null and is_instance_valid(area.node):
			area.hand_views.call()
		at = _hand_part(i, at)
	_hand_entered(openings, before, at)
	_close_handing += _profile_now() - since


## The views handed over again after layings that made no body and let none go: what a laying may change and
## no more (the web, 2026-12-24: every view copied again took 2.4 ms a laying of four players' frame),
## which is what each area says of itself (`SimArea.hands_laid`: the room grid's answers, Combat's rows and
## where each actor stands and aims (the shots' anchors, the spells' aims), for the props that took an id or gave one back), the rows of the bodies it woke (`_hand_entered`) and the table's. A body it rested is out of play: drawn nowhere.
## tests/gameplay/flow/test_laying_views.gd holds every view to the simulation after each laying of a walk
## across a run's world.
func _hand_laid(openings: int, before: int) -> void:
	var since: int = _profile_now()
	var at: int = since
	for i in _handing.size():
		var area: SimArea = _handing[i]
		if area.hand_laid.is_valid() and area.node != null and is_instance_valid(area.node):
			area.hand_laid.call()
		at = _hand_part(i, at)
	if actors != null:
		_hand_entered(openings, before, at)
	_close_handing += _profile_now() - since


## The rows of the bodies that came into play since there were `openings` ids opened and `before` in play
## (a body's row is written as its id opens, before the rest of its set-up), then the table's;
## `at` is the profile's clock at its start (`_hand_part`).
func _hand_entered(openings: int, before: int, at: int) -> void:
	if actors.view != null and actors.view.detached:
		_find_entered(openings, before)
		if not _entered_ids.is_empty():
			Actor.write_views(actors, _entered_ids, _entered_ids.size())
	at = _hand_part(_handing.size(), at)
	actors.hand_view()
	_hand_part(_handing.size() + 1, at)


## The ids in play now that were not (`before` of them in `_before_ids`, lowest first, as `open_ids`
## hands them out) or are another body's since (opened after `openings`), into `_entered_ids`.
func _find_entered(openings: int, before: int) -> void:
	_entered_ids.resize(0)
	var count: int = actors.open_ids(_ids)
	var at: int = 0
	for i in count:
		var id: int = _ids[i]
		while at < before and _before_ids[at] < id:
			at += 1
		if at >= before or _before_ids[at] != id or actors.opened_at(id) > openings:
			_entered_ids.append(id)


## `hand_profile`'s part `part` takes the time since `at` (the profile's clock), which it returns as
## the next part's start; 0, and nothing summed, with no profile on.
func _hand_part(part: int, at: int) -> int:
	if hand_profile.is_empty() or step_profile.is_empty():
		return 0
	var now: int = int(profile_clock.call())
	if part < hand_profile.size():
		hand_profile[part] += now - at
	return now


## Each part of `hand_profile`, in its order: the handing areas' names, then "rows" and "table" (as the
## order stands: asking changes nothing, so the sums are read as they were).
func hand_names() -> PackedStringArray:
	var names := PackedStringArray()
	for area in _handing:
		names.append(String(area.name))
	names.append("rows")
	names.append("table")
	return names


## The profile's clock now (microseconds), 0 when no profile is on: the game reads no clock.
func _profile_now() -> int:
	return int(profile_clock.call()) if not step_profile.is_empty() else 0


## The views handed over now, as the close does (`_hand_views`): for a test that writes the simulation
## by hand between ticks and reads a view after (tests/support/hand_over.gd). The main thread's, the
## tick parked.
func hand_views_now() -> void:
	_hand_views()


## Every view reads copies of its own from now on (`views_detached`; perf plan T4-11h): each area's
## (`SimArea.detaches_views`) and the actor table's, which the bodies' view rows follow, each filled
## at once. A test's, on the main thread between ticks: tests/support/detached_views.gd turns it on
## for every game made (its switch, `--detached`). Nothing in the game calls it.
func detach_views() -> void:
	settle()
	views_detached = true
	if _steps_seen != _steps_known():
		_build_order()
	for name: StringName in _areas:
		var joined: SimArea = _areas[name]
		if joined.detach_views.is_valid() and joined.node != null and is_instance_valid(joined.node):
			joined.detach_views.call()
	if actors != null:
		actors.detach_view()
		# The bodies' rows follow the table's view: each takes its body as it is now.
		Actor.write_views(actors, _ids, actors.open_ids(_ids))


## Which areas' nodes may step now (`SimArea.may_step`), by `_order`'s index: asked of the scene tree
## by the main thread, at the open and again after an `on_main`'s work (`TreeLater.after_main`: a
## world swapped mid-steps may change it), so the steps' loop reads no tree pause and no
## `process_mode` of an area.
func _mark_may_step() -> void:
	# Asked after work done in slices: the pause between them is over, or no area after the asker would step.
	_end_slices()
	for i in _order.size():
		var joined: SimArea = _order_area[i]
		_may_step[i] = 1 if joined != null and joined.may_step(_stopped) else 0


## The steps' microseconds summed since `profile_steps` (0 untimed).
func profiled_usec() -> int:
	var total: int = 0
	for usec in step_profile:
		total += usec
	return total


## Stops timing the steps (the performance overlay hidden): a tick reads no clock again.
func stop_profile() -> void:
	settle()
	profile_clock = Callable()
	step_profile = PackedInt64Array()
	hand_profile = PackedInt64Array()


## Starts timing each step with `clock` (microseconds; a benchmark's, never the game's): the sums
## in `step_profile` from 0, one a step of `step_names()`.
func profile_steps(clock: Callable) -> void:
	# Its sums are resized here: never under open steps that add to them.
	settle()
	if _steps_seen != _steps_known():
		_build_order()
	profile_clock = clock
	open_usec = 0
	back_rows_usec = 0
	wait_usec = 0
	step_profile = PackedInt64Array()
	step_profile.resize(_order.size() + CLOSE_PARTS.size())
	hand_profile = PackedInt64Array()
	hand_profile.resize(_handing.size() + 2)


## Each step's name, in the order it runs (and `step_profile`'s): "area.key", or BODIES; then the
## close's parts (CLOSE_PARTS).
func step_names() -> PackedStringArray:
	# The order may be built again here: never under open steps that read it.
	settle()
	if _steps_seen != _steps_known():
		_build_order()
	var names := PackedStringArray()
	for i in _order.size():
		if _order[i].key == BODIES:
			names.append(String(BODIES))
		else:
			names.append("%s.%s" % [_order_area[i].name, _order[i].key])
	names.append_array(CLOSE_PARTS)
	return names


## The steps in STEPS' order: each area's under its key, in the order the areas joined; BODIES once,
## the Tick's own. A key outside STEPS is an error (its area is not stepped there).
func _build_order() -> void:
	_order.clear()
	_order_area.clear()
	_handing.clear()
	for name: StringName in _areas:
		if (_areas[name] as SimArea).hand_views.is_valid():
			_handing.append(_areas[name])
	for key in STEPS:
		if key == BODIES:
			var bodies := SimArea.Step.new()
			bodies.key = BODIES
			_order.append(bodies)
			_order_area.append(null)
			continue
		for name: StringName in _areas:
			var joined: SimArea = _areas[name]
			for step in joined.step_list:
				if step.key == key:
					_order.append(step)
					_order_area.append(joined)
	for name: StringName in _areas:
		for step in (_areas[name] as SimArea).step_list:
			if not STEPS.has(step.key) or step.key == BODIES:
				push_error("Tick: %s's step %s is not one of Tick.STEPS, so it is never run (core/sim/tick.gd)" % [name, step.key])
	_may_step.resize(_order.size())
	# Marked at once (the open marks again): an order made again in a tick keeps its areas stepping.
	_mark_may_step()
	_steps_seen = _steps_known()
	if not step_profile.is_empty():
		# The order was made again under a profile: its sums could name the wrong steps, so they restart.
		step_profile.resize(_order.size() + CLOSE_PARTS.size())
		step_profile.fill(0)
		hand_profile.resize(_handing.size() + 2)
		hand_profile.fill(0)


func _steps_known() -> int:
	var n: int = 0
	for name: StringName in _areas:
		var joined: SimArea = _areas[name]
		# (An area that hands the views a copy counts too, so one with no step is still found.)
		n += joined.step_list.size() + (1 if joined.hand_views.is_valid() else 0)
	return n


## The tree's pause follows the sim's stop (the picture stands while the game is stopped, but for
## `Sim.PICTURE_RUNS_ON`); set
## only when it changes, so a test's own pause is left alone.
func _show_stop() -> void:
	# A new world waiting for its screens is drawn on, and so is the run's ending (`Sim.PICTURE_RUNS_ON`).
	var stopped: bool = sim.stops_picture()
	if stopped != _shown_stopped:
		_shown_stopped = stopped
		get_tree().paused = stopped


## A run starts (Flow, once the last run's world is gone and before the new one is made;
## online-ready N3b): the clock counts from 0 again, the run takes its seed, rules, unlocks and meta
## (the frames service's: a replay's while one records or plays, else random and this machine's), the
## meta's ruling is worked out (`Sim.meta_ruling`, meta progression MP3b), every area
## takes the rules, then a fresh game's state (its `begin_run`, core/sim/sim_fresh.gd) in
## RUN_ORDER, and the actor table last. So a run plays the same whatever ran before it in this
## game, and a replay recorded in any run plays the same in any other.
## `resumes`: the saved run this one goes on from (`RunCheckpoint`, run saves; null: a new run). Its seed,
## unlocks and meta are that one's (`RunStart`), its rules this start's.
func begin_run(resumes: RunCheckpoint = null) -> void:
	assert(not SimDoors.watched or SimDoors.called(&"Tick.begin_run"))
	sim.tick = 0
	# The last run's stops and hold end with it (a new run starts with the game going).
	sim.hold_left = 0
	sim.stops.clear()
	sim.held_through.fill(0)
	if frames != null:
		sim.run_seed = frames.next_run_seed()
		sim.rules = frames.next_run_rules()
		sim.unlocks = frames.next_run_unlocks()
		sim.meta = frames.next_run_meta()
	else:
		sim.run_seed = SimSeed.fresh()
		sim.rules = SessionRules.machine().copy()
		sim.unlocks = RunUnlocks.new()
		sim.meta = RunMeta.everything()
	sim.gifts.clear()
	sim.resumes = resumes
	var kept: RunStart = RunStart.in_checkpoint(resumes)
	if kept != null:
		kept.apply_to(sim)
	# What the meta rules for the run (`Sim.meta_ruling`, derived): before any area's start, which
	# takes its section.
	sim.meta_content = registry
	sim.rule_meta()
	_hand_rules()
	for name in RUN_ORDER:
		var joined: SimArea = area(name)
		if joined != null and joined.begin_run.is_valid():
			joined.begin_run.call()
	for name: StringName in _areas:
		var joined: SimArea = _areas[name]
		if not RUN_ORDER.has(name) and joined.begin_run.is_valid():
			push_error("Tick: %s is renewed by its begin_run but is not in Tick.RUN_ORDER, so it keeps the last run's state (core/sim/tick.gd)" % name)
	if actors != null:
		actors.begin_run()


## The command `shot_cap_requested` (a seat moved "Max shots" in a run; online-ready N11): the run's
## shot cap from this tick on, handed to the areas that take the rules (the shots in the air end).
func apply_shot_cap(cap: int) -> void:
	if cap < 1 or cap > SessionRules.MAX_SHOT_CAP or cap == sim.rules.shot_cap:
		return
	sim.rules.shot_cap = cap
	_hand_rules()


func _on_shot_cap_requested(_seat: int, cap: int) -> void:
	apply_shot_cap(cap)


## The command `hit_stop_requested` (a seat flipped "Pause on big hits" in a run; the owner, 2026-12-14): the
## run's hit stop rule from this tick on (1 on, 0 off; HitStop reads it from the sim at each moment).
## Any other value does nothing.
func apply_hit_stop(rule: int) -> void:
	if rule == 0 or rule == 1:
		sim.rules.hit_stop = rule


func _on_hit_stop_requested(_seat: int, rule: int) -> void:
	apply_hit_stop(rule)


## A count of ticks tuned at TUNED_RATE (`ticks`, a hold, a wait, a cadence) at the run's `rate`: the
## same seconds, at least 1 tick. At TUNED_RATE it is `ticks` itself, so the default game is unchanged.
static func at_rate(ticks: int) -> int:
	if rate == TUNED_RATE:
		return ticks
	return maxi(1, roundi(float(ticks) * float(rate) / float(TUNED_RATE)))


## A budget of work a step tuned at TUNED_RATE (`work`: zaps, pulls, shots fired, hit tests) at the
## run's `rate`: the same work a second, so a step at 30 allows twice as much (the orchestrator's word
## of 2026-12-14: the trial plays as close to 60 as it can). At TUNED_RATE, and for 0 or less (none, or
## no limit), it is `work` itself.
static func per_step(work: int) -> int:
	if rate == TUNED_RATE or work <= 0:
		return work
	return maxi(1, roundi(float(work) * float(TUNED_RATE) / float(rate)))


## The game's tick rate set to `ticks_a_second` (one of `SessionRules.SIM_RATES`; any other is the
## default, TUNED_RATE): `rate` and DT.
## With `engine` (the game's own Tick, not a test stepping by hand) the engine's physics steps follow
## by the same ratio, so a game the engine steps at its rate keeps its pace in real time (a test's or
## a benchmark's faster engine rate stays as much faster). True when the rate changed.
static func take_rate(ticks_a_second: int, engine: bool = false) -> bool:
	var wanted: int = ticks_a_second if SessionRules.SIM_RATES.has(ticks_a_second) else TUNED_RATE
	if wanted == rate:
		return false
	if engine and paces_engine:
		if _engine_at_tuned <= 0:
			_engine_at_tuned = maxi(1, roundi(float(Engine.physics_ticks_per_second) * float(TUNED_RATE) / float(rate)))
		Engine.physics_ticks_per_second = maxi(1, roundi(float(_engine_at_tuned) * float(wanted) / float(TUNED_RATE)))
		if wanted == TUNED_RATE:
			_engine_at_tuned = 0
	rate = wanted
	DT = 1.0 / float(wanted)
	return true


## The run's rules to every area that takes them, the tick rate first (`take_rate`).
func _hand_rules() -> void:
	take_rate(sim.rules.sim_rate, true)
	for name: StringName in _areas:
		var joined: SimArea = _areas[name]
		if joined.take_rules.is_valid():
			joined.take_rules.call(sim.rules)


## The game's state by area (online-ready N1's `SimHash.areas`, `Desync.capture`): "Sim" (the tick
## and the run's seed), each area joined, the actor table, then every actor's body by actor id
## ("actor 3"). `SimHash.slice` spreads it over ticks; the hash takes an area that keeps state by
## actor id (Spells, by caster) as its parts ("Spells 3", `SimHash.ActorPart`, props W3).
func state_areas() -> Dictionary:
	var out: Dictionary = {"Sim": sim}
	for name: StringName in _areas:
		var node: Node = (_areas[name] as SimArea).node
		if node != null and is_instance_valid(node):
			out[String(name)] = node
	if actors != null:
		out[String(ACTORS)] = actors
		# Every open id's body, a dormant one's too (resting out of the tree: its state is the game's).
		var n: int = actors.all_ids(_ids)
		for i in n:
			# Actor bodies only: a plain Combat body (a stand-in) holds an id too, and is its maker's.
			var body: Actor = actors.node_of(_ids[i]) as Actor
			if body != null:
				out[_body_name(_ids[i])] = body
	return out


func _body_name(id: int) -> String:
	if id >= _body_names.size():
		var from: int = _body_names.size()
		_body_names.resize(id + 1)
		for at in range(from, id + 1):
			_body_names[at] = SimHash.BODY_PREFIX + str(at)
	return _body_names[id]


## Every actor's body by id: those open when the bodies' turn starts (a body made during it takes
## its first step next tick), but the still ones (`Actors.still`: no controller and no Mover).
func _step_bodies(delta: float) -> void:
	if actors == null:
		return
	var n: int = actors.open_ids(_ids)
	var still: PackedByteArray = actors.still
	var asleep: PackedByteArray = actors.asleep
	var stopped: StoppedTime = actors.stopped
	var teams: PackedInt32Array = actors.teams()
	for i in n:
		if still[_ids[i]] != 0 or asleep[_ids[i]] != 0:
			# No controller and no Mover: nothing it does changes from tick to tick (props W2); or
			# its place sleeps (connected biomes CB3).
			continue
		if stopped.left > 0.0 and stopped.stands(teams[_ids[i]]):
			# Its time stands still (`StoppedTime`): its controller, its moves and its phases with it.
			continue
		var body: Actor = actors.node_of(_ids[i]) as Actor
		if body != null and body.ticking and body.is_inside_tree() and body.can_process():
			body.tick_step(delta, looks_per_frame)
