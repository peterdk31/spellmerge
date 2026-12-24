extends "res://tests/support/suite.gd"
## The islands' looks (gameplay/feel/isle_looks.gd, docs/milestones/across-the-void.md): each told
## (`isle_shown`) is drawn as it stands; then its ward goes and its bridge comes over their seconds,
## never in one jump, its keeper says its line once as the bridge rises, and -1 forgets them all.
## Nothing is drawn again far from every view. On a bus of its own.

const LooksScript := preload("res://gameplay/feel/isle_looks.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

var bus: EventBus
var looks: LooksScript


func before_each() -> void:
	super.before_each()
	bus = own(EventBus.new()) as EventBus
	looks = own(LooksScript.new()) as LooksScript
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	looks.registry = registry
	looks.bind(bus)


func _tell(stage: int, isle: int = 0, kind: StringName = &"shop") -> void:
	bus.isle_shown.emit(isle, 1, kind, stage, Rect2(0, 0, 152, 112), Vector2(60, 48), Vector2(120, 40), Rect2(128, 24, 80, 32))
	ViewLater.run()


func test_its_ward_goes_and_its_bridge_comes_over_their_seconds() -> void:
	_tell(Isles.Stage.WARDED)
	var look: LooksScript.Look = looks.look_of(0)
	check(look != null and look.opened == 0.0 and look.risen == 0.0, "warded as told")
	check(look.kind != null and look.kind.look != null, "with its keeper")
	_tell(Isles.Stage.OPEN)
	looks.advance(LooksScript.WARD_SECONDS * 0.5)
	check(look.opened > 0.0 and look.opened < 1.0 and look.risen == 0.0, "half gone: %s" % look.opened)
	looks.advance(LooksScript.WARD_SECONDS)
	check_equal(look.opened, 1.0, "gone")
	check(look.said < 0.0, "nothing said yet")
	_tell(Isles.Stage.BRIDGED)
	looks.advance(LooksScript.BRIDGE_SECONDS * 0.5)
	check(look.risen > 0.0 and look.risen < 1.0, "half over: %s" % look.risen)
	check(look.said > 0.0, "its keeper speaks")
	looks.advance(LooksScript.LINE_SECONDS)
	check_equal(look.risen, 1.0, "over")
	check(look.said < 0.0, "and is done")


func test_one_first_told_bridged_is_drawn_as_it_stands_and_all_are_forgotten() -> void:
	_tell(Isles.Stage.BRIDGED)
	var look: LooksScript.Look = looks.look_of(0)
	check(look.opened == 1.0 and look.risen == 1.0 and look.said < 0.0, "no change is played")
	_tell(Isles.Stage.WARDED, 1, &"chest")
	check_equal(looks.count(), 2, "two islands")
	bus.isle_shown.emit(-1, -1, &"", 0, Rect2(), Vector2.ZERO, Vector2.ZERO, Rect2())
	ViewLater.run()
	check_equal(looks.count(), 0, "forgotten")


## Every view drew every island near any of them: in one item for all, whose box spans the world.
func test_each_island_is_an_item_of_its_own() -> void:
	_tell(Isles.Stage.WARDED)
	_tell(Isles.Stage.WARDED, 1)
	_tell(Isles.Stage.OPEN, 1)
	check_equal(looks.get_child_count(), 2, "an item an island, however often told")
	check(looks.look_of(0).art != looks.look_of(1).art, "each its own")
	_tell(Isles.Stage.WARDED, -1)
	check_equal(looks.get_child_count(), 0, "forgotten, their items too")


## One island's bridge running over does not draw the resting one again every frame, nor a far one at all.
func test_an_island_at_rest_or_far_is_not_drawn_again_for_another() -> void:
	var seen := ViewBoxesScript.new()
	seen.set_one(Rect2(-100, -100, 640, 360))
	looks.view_boxes = seen
	looks.set_process(false)
	root.add_child(looks)
	_tell(Isles.Stage.OPEN)
	_tell(Isles.Stage.OPEN, 1)
	bus.isle_shown.emit(2, 1, &"shop", Isles.Stage.OPEN, Rect2(9000, 0, 152, 112), Vector2(9060, 48), Vector2(9120, 40), Rect2(9128, 24, 80, 32))
	ViewLater.run()
	var drawn: Array[int] = [0, 0, 0]
	for isle in 3:
		looks.look_of(isle).art.draw.connect(func() -> void: drawn[isle] += 1)
	looks.advance(0.001)
	await process_frame
	await process_frame
	_tell(Isles.Stage.BRIDGED, 1)
	await process_frame
	drawn.fill(0)
	for _i in 10:
		looks.advance(0.01)
		await process_frame
	check(drawn[1] >= 9, "the bridge runs over every frame: %d" % drawn[1])
	check(drawn[0] >= 1 and drawn[0] <= 3, "the resting one at its own pace: %d" % drawn[0])
	check_equal(drawn[2], 0, "the far one not at all")
	root.remove_child(looks)
