extends "res://tests/support/suite.gd"
## A pass of things about the world (gameplay/feel/place_items.gd): an item each, so a view draws only
## those it sees; one far from every view is not drawn again until it comes near or moves; one not said
## is let go.

const PlaceItemsScript := preload("res://gameplay/feel/place_items.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const FAR := Vector2(9000.0, 0.0)

var items: PlaceItemsScript
var seen: ViewBoxesScript
var drawn: Dictionary[int, int] = {}


func before_each() -> void:
	super.before_each()
	drawn.clear()
	seen = ViewBoxesScript.new()
	seen.set_one(Rect2(-320.0, -180.0, 640.0, 360.0))
	items = own(PlaceItemsScript.new(&"Things", _draw_one)) as PlaceItemsScript
	items.view_boxes = seen
	root.add_child(items)


func after_each() -> void:
	root.remove_child(items)
	super.after_each()


func _draw_one(number: int, on: Node2D) -> void:
	drawn[number] = drawn.get(number, 0) + 1
	on.draw_rect(Rect2(0.0, 0.0, 8.0, 8.0), Color.WHITE)


func test_one_that_reaches_far_is_drawn_wherever_it_stands() -> void:
	await _say([FAR])
	drawn.clear()
	items.begin()
	items.say(0, FAR, true)
	items.end()
	await process_frame
	check_equal(drawn, {0: 1} as Dictionary[int, int], "asked for: drawn, though far")


## Says things 0 ... at `places` and lets them draw; returns how often each has drawn since the last.
func _say(places: Array[Vector2]) -> Dictionary[int, int]:
	drawn.clear()
	items.begin()
	for number in places.size():
		if places[number] != Vector2.INF:
			items.say(number, places[number])
	items.end()
	await process_frame
	return drawn


func test_a_far_thing_is_drawn_once_and_again_only_near_or_moved() -> void:
	check_equal(await _say([Vector2.ZERO, FAR]), {0: 1, 1: 1} as Dictionary[int, int], "new: each drawn, the far one too")
	check(items.item_of(0) != items.item_of(1), "an item each")
	check_equal(await _say([Vector2.ZERO, FAR]), {0: 1} as Dictionary[int, int], "said again: the near one alone")
	check_equal(await _say([Vector2.ZERO, FAR + Vector2.ONE]), {0: 1, 1: 1} as Dictionary[int, int], "moved while far: drawn there")
	seen.set_one(Rect2(FAR, Vector2(640.0, 360.0)))
	check_equal(await _say([Vector2.ZERO, FAR + Vector2.ONE]), {1: 1} as Dictionary[int, int], "the view gone to it: that one alone")
	items.view_boxes = null
	check_equal(await _say([Vector2.ZERO, FAR + Vector2.ONE]), {0: 1, 1: 1} as Dictionary[int, int], "no views told: every one")


func test_one_not_said_is_let_go() -> void:
	await _say([Vector2.ZERO, FAR])
	await _say([Vector2.INF, FAR])
	check(items.count() == 1 and items.item_of(0) == null and items.item_of(1) != null, "the first gone, its item too")
	check_equal(items.get_child_count(), 1, "and its node")
	await _say([Vector2.INF, Vector2.INF])
	check_equal(items.get_child_count(), 0, "none left")
