extends "res://tests/support/suite.gd"
## What a laying hands the views (`Tick._hand_laid`; core/sim/README.md, "Laying at a tick's boundary"):
## the room grid's answers, the rows of the bodies it woke and the actor table's, never every view again.
## A walk across a crypt world, its pieces laid and freed round the wizard in every stage, with every
## view detached (as the threaded mode's are): after each tick with a laying every view answers as the
## simulation does (tests/support/views_now.gd), and the shots, the spells and Combat were handed over
## once. A laying that comes to change more of an area fails here with the member's name: the area then
## says so with `SimArea.hands_laid`. The hub's layings too: an islet raised, its floor and bridge laid.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const ViewsNow := preload("res://tests/support/views_now.gd")
const WRIGHT: IsletBase = preload("res://content/islets/wright/wright_islet.tres")
const SEED: int = 3
## Ticks played after the walk, for what waits to be freed.
const AFTER: int = 240

var flow: FlowScript
var tick: TickScript
var input: Node
## The whole hand-overs of the shots, the spells and Combat this tick, by the area's name.
var _handed: Dictionary[StringName, int] = {}


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.add_virtual_device(0)


func after_each() -> void:
	tick.rows_on_steps = false
	flow.stop_run()
	root.get_node("Frames").call(&"hold_meta", null)
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


## What is laid and how far the staged piece is: another after a tick, that tick had a laying.
func _laid() -> Array:
	return [flow.laying.laid_set(), flow.laying.staged, flow.laying.stage]


func _counted(name: StringName, call: Callable) -> Callable:
	return func() -> void:
		_handed[name] = _handed.get(name, 0) + 1
		call.call()


func _walk() -> void:
	var walk := WorldWalk.new(root)
	check(walk.start(SEED), "the world starts")
	tick.detach_views()
	var stages: Dictionary[int, int] = {}
	var layings: int = 0
	var woke: int = 0
	var rested: int = 0
	var wrong: Dictionary[String, String] = {}
	var dormant: int = walk.root.get_node("Actors").call(&"dormant_count")
	for at in walk.places.size() + AFTER:
		var before: Array = _laid()
		_handed.clear()
		walk.play(at)
		var now: Array = _laid()
		if now == before:
			continue
		layings += 1
		stages[flow.laying.stage] = stages.get(flow.laying.stage, 0) + 1
		var resting: int = walk.root.get_node("Actors").call(&"dormant_count")
		woke += 1 if resting < dormant else 0
		rested += 1 if resting > dormant else 0
		dormant = resting
		for line in ViewsNow.differences(root):
			var key: String = "%s: %s" % [line.get_slice(": ", 0), line.get_slice(": ", 1)]
			if not wrong.has(key):
				wrong[key] = "tick %d, stage %d: %s" % [at, flow.laying.stage, line]
		for name: StringName in _handed:
			if _handed[name] > 1 and not wrong.has(name):
				wrong[name] = "tick %d, stage %d: %s handed over whole %d times" % [at, flow.laying.stage, name, _handed[name]]
	check_equal(wrong, {} as Dictionary[String, String], "after each laying every view answers as the simulation, each area handed over whole once")
	for stage: int in [PieceLaying.STAGE_NONE, PieceLaying.STAGE_BUILT, PieceLaying.STAGE_TOLD, PieceLaying.STAGE_PLACED, PieceLaying.STAGE_GOING]:
		check(stages.get(stage, 0) > 0, "the walk had layings of stage %d (%s)" % [stage, stages])
	check(woke > 0 and rested > 0, "layings that woke bodies (%d) and that rested some (%d), of %d" % [woke, rested, layings])


## The walk with each area's whole hand-overs counted, copied (`hand_views`) or traded in (`trade_views`).
func _walk_counted() -> void:
	var were: Dictionary[StringName, Array] = {}
	for name: StringName in [&"Projectiles", &"Spells", &"Combat"]:
		var area: SimArea = tick.area(name)
		were[name] = [area.hand_views, area.trade_views]
		area.hand_views = _counted(name, area.hand_views)
		if area.trade_views.is_valid():
			area.trade_views = _counted(name, area.trade_views)
	_walk()
	for name: StringName in were:
		tick.area(name).hand_views = were[name][0]
		tick.area(name).trade_views = were[name][1]


func test_every_view_holds_after_each_laying_the_rows_copied_at_the_close() -> void:
	_walk_counted()


## The threaded mode's way (`Tick.rows_on_steps`): the rows written at the steps' end, traded in front.
func test_every_view_holds_after_each_laying_the_rows_traded_in() -> void:
	tick.rows_on_steps = true
	_walk_counted()


## An islet of the hub raised, looked at every tick of it: laid as it begins to rise, then its floor and
## bridge laid into the grid once its last glyph is lit.
func test_every_view_holds_as_an_islet_of_the_hub_is_laid() -> void:
	var meta := RunMeta.new()
	meta.add(RunMeta.FOLK, WRIGHT.folk)
	root.get_node("Frames").call(&"hold_meta", meta)
	var events: EventBus = EventBus.of(root)
	events.emit_signal("hub_requested", 0)
	tick.run(TickScript.DT)
	tick.detach_views()
	var stages: Array[int] = []
	var hear := func(id: StringName, stage: int, _ticks: int, _socket: Vector2, _facing: int, _bridge: Rect2, _area: Rect2) -> void:
		if id == WRIGHT.id and not stages.has(stage):
			stages.append(stage)
	events.islet_shown.connect(hear)
	var wrong: PackedStringArray = []
	events.call("apply_command", &"place_act_requested", [0, WRIGHT.row_place(), IsletBase.RAISE, 0])
	for at in WRIGHT.lit_at() + 4:
		tick.run(TickScript.DT)
		for line in ViewsNow.differences(root):
			wrong.append("tick %d: %s" % [at, line])
	events.islet_shown.disconnect(hear)
	check(stages.has(IsletBase.Stage.RISING) and stages.has(IsletBase.Stage.UP), "it rose and stands (%s)" % [stages])
	check_equal(wrong, PackedStringArray(), "after each tick every view answers as the simulation")
