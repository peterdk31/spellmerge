extends "res://tests/support/suite.gd"
## The loading screen before the first room (owner, 2026-10-29): the first Play of a session
## does `Flow.play_tasks` (the shader warm-up) behind it through `Loading` (state LOADING,
## `loading_started`, `loading_progressed`, `loading_finished`), then the run starts; a later Play
## starts at once; the hub waits the same way; a run stopped while loading starts nothing. The
## HUD's screen shows in between. Uses the real autoloads; `Loading` is stepped by hand.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const WarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SoundWarmupScript := preload("res://core/audio/sound_warmup.gd")
const LoadingScript := preload("res://core/loading/loading.gd")
const ScreenScript := preload("res://hud/panels/loading/loading_screen.gd")
const WarmUp := preload("res://tests/support/warm_up.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ShapesTaskScript := preload("res://core/loading/shapes_task.gd")

var flow: FlowScript
var input: Node
var events: EventBus
var screen: ScreenScript
var loading: LoadingScript
var _started: int = 0
var _progressed: int = 0
var _finished: int = 0


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	screen = root.get_node("Hud/Root/Loading") as ScreenScript
	loading = root.get_node("Loading") as LoadingScript
	WarmupScript.warmed = false
	SoundWarmupScript.warmed = false
	flow.loading_enabled = true
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.add_virtual_device(0)
	_started = 0
	_progressed = 0
	_finished = 0
	events.loading_started.connect(_on_started)
	events.loading_progressed.connect(_on_progressed)
	events.loading_finished.connect(_on_finished)


func after_each() -> void:
	events.loading_started.disconnect(_on_started)
	events.loading_progressed.disconnect(_on_progressed)
	events.loading_finished.disconnect(_on_finished)
	flow.stop_run()
	flow.world_parent = null
	flow.loading_enabled = false
	WarmupScript.warmed = false
	SoundWarmupScript.warmed = false
	for seat in 4:
		input.leave(seat)


func _on_started() -> void:
	_started += 1


func _on_progressed(_done: int, _total: int) -> void:
	_progressed += 1


func _on_finished() -> void:
	_finished += 1


## Step the load by hand until it is done; `frames` only ends a load that never does (it takes more steps as the game grows).
func _load(frames: int = 5000) -> void:
	for i in frames:
		if not loading.is_loading():
			return
		loading.step()


func test_the_first_play_loads_then_starts_the_room() -> void:
	var tasks: Array = flow.play_tasks()
	check(tasks.size() == 2 and tasks[0] is WarmupScript and tasks[1] is SoundWarmupScript, "the work before a room: the shaders, then the sounds")
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.play_requested.emit(0)
	check_equal(flow.state, FlowScript.State.LOADING, "the first Play loads first")
	check(flow.world == null, "no room yet")
	check_equal(_started, 1, "the loading screen is asked for")
	check(screen.visible, "and the HUD shows it")
	_load()
	check(WarmupScript.warmed, "every shader is compiled")
	check(SoundWarmupScript.warmed, "every sound effect is ready")
	check(_progressed >= WarmupScript.shaders().size(), "the bar moved with each one: %d" % _progressed)
	check_equal(_finished, 1, "the loading is over")
	check_equal(flow.state, FlowScript.State.RUNNING, "and the run is on")
	check(flow.get_wizard(0) != null, "with the player's wizard")
	# The new world's first looks are drawn behind the screen (Feel's `world_settle.gd`), then it goes.
	check(screen.is_up(), "the screen stays for the new world's first looks")
	for frame in 600:
		if not screen.is_up():
			break
		await process_frame
	check(not screen.is_up(), "then it is gone")


func test_a_later_play_starts_at_once() -> void:
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.play_requested.emit(0)
	_load()
	flow.stop_run()
	events.play_requested.emit(0)
	check(flow.play_tasks().is_empty(), "the shaders and sounds stay ready: nothing more to load")
	check_equal(flow.state, FlowScript.State.RUNNING, "so it starts at once")
	check_equal(_started, 1, "the screen showed once")


func test_the_hub_loads_too() -> void:
	events.hub_requested.emit(0)
	check_equal(flow.state, FlowScript.State.LOADING, "the hub waits for the shaders as well")
	_load()
	check(flow.mode == FlowScript.MODE_HUB and flow.state == FlowScript.State.RUNNING, "then it starts")


## A run two machines start together cannot wait at its start (netcode spike S4): asked ahead,
## the work is done behind the screen and nothing starts; the run asked for after starts on the
## spot, as a later Play does.
func test_a_load_asked_for_ahead_starts_nothing_and_the_run_after_starts_at_once() -> void:
	events.play_load_requested.emit()
	check_equal(flow.state, FlowScript.State.LOADING, "asked ahead, Flow loads")
	check_equal(_started, 1, "behind the loading screen")
	_load()
	check(WarmupScript.warmed and _finished == 1, "the work is done")
	check(flow.state == FlowScript.State.IDLE and flow.world == null, "and nothing started: Flow is idle")
	events.play_load_requested.emit()
	check_equal([flow.state, _started], [FlowScript.State.IDLE, 1], "asked again there is nothing to load: nothing happens")
	events.hub_requested.emit(0)
	check_equal(flow.state, FlowScript.State.RUNNING, "the run asked for after starts at once, with no screen")
	check_equal(_started, 1, "the screen showed once")
	events.play_load_requested.emit()
	check_equal(flow.state, FlowScript.State.RUNNING, "asked during a run, nothing happens")


func test_a_run_stopped_while_loading_starts_nothing() -> void:
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.play_requested.emit(0)
	flow.stop_run()
	check_equal(flow.state, FlowScript.State.IDLE, "idle again")
	check(not loading.is_loading(), "the load is dropped")
	check_equal(_finished, 1, "the screen is told to go")
	check(not screen.is_up(), "and it went")
	check(flow.world == null, "no room")


func test_presses_while_loading_are_ignored() -> void:
	root.get_node("Flow").set(&"run_id_to_play", RunKinds.WORLD)
	events.play_requested.emit(0)
	events.play_requested.emit(0)
	events.hub_requested.emit(0)
	check_equal(_started, 1, "one loading")
	_load()
	check(flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING, "the first press's run starts")


## The screenshot scripts and the clip recorder compile the shaders first the same way
## (tests/support/warm_up.gd): Flow's play tasks through `Loading`, waited for, the screen gone.
func test_the_rendered_runs_warm_up_like_play() -> void:
	check(await WarmUp.run(root), "the warm-up finishes")
	check(WarmupScript.warmed, "the shaders are warmed")
	check(not loading.is_loading(), "the load is over")
	check(not screen.is_up(), "the loading screen is gone")
	check_equal(_started, 1, "it went through the loading screen")
	check_equal(_finished, 1, "and the screen was told it is done")
	check(await WarmUp.run(root), "a second warm-up has nothing to do and says so")
	check_equal(_started, 1, "nothing more was loaded")


## The rooms' shapes of the run are read behind the loading screen, so none is as the party rises.
func test_the_run_s_shapes_are_read_as_it_loads() -> void:
	var registry := RegistryScript.new()
	own(registry)
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var rooms: int = registry.rooms_unread(crypt).size()
	check(rooms > 40, "a new registry has read none (%d)" % rooms)
	var task := ShapesTaskScript.new(registry, crypt)
	var steps: int = 0
	while not task.is_done() and steps < rooms:
		task.step()
		steps += 1
	check_equal(steps, task.units(), "a unit a step")
	check(registry.rooms_unread(crypt).is_empty(), "all read")
	check(ShapesTaskScript.new(registry, crypt).is_done(), "and nothing is left for a second load")
