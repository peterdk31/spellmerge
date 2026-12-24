extends Node2D
## One pass of a look that draws many things standing about the world (the chests, the items on the
## ground, the altars): **a canvas item a thing**, so the engine leaves out what a view does not see.
## Drawn all on one item, its box spans the world and every view draws every one of them, wherever it
## looks: four views drew four times the world's altars (docs/LOG.md, 2026-12-24).
##
## A look makes one a pass, adds it as its child (their order is the drawing order: the first pass
## under the next) and, whenever it draws, says every thing that is there:
##
##     _pass.begin()
##     for number: int in _things:
##         _pass.say(number, at)
##     _pass.end()
##
## `draw_one(number, on)` then draws thing `number` on `on`, in the look's own space. One not said is
## let go. One far from every view (`view_boxes`) keeps what it drew last and is drawn again as it
## comes near, so a thing's looks may change while it is far and need no word of it.
##
## View only. Allocates only as things come and go.

const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")

## Feel's view boxes, updated by Feel each frame before its looks step (null: every thing is near).
var view_boxes: ViewBoxesScript = null
var _draw_one: Callable = Callable()
## By number: its item, where it was last said to stand, and the round it was said in.
var _items: Dictionary[int, Node2D] = {}
var _places: Dictionary[int, Vector2] = {}
var _said: Dictionary[int, int] = {}
var _round: int = 0
## Scratch: those let go this round (reused).
var _gone: Array[int] = []


func _init(pass_name: StringName, draw_one: Callable) -> void:
	name = pass_name
	_draw_one = draw_one


## How many things it holds an item for (tests).
func count() -> int:
	return _items.size()


## Thing `number`'s item (null: none; tests).
func item_of(number: int) -> Node2D:
	return _items.get(number)


func begin() -> void:
	_round += 1


## Thing `number` stands at `at`: drawn again if it is near a view, new or moved, or `always` (while it
## draws something that goes far from where it stands).
func say(number: int, at: Vector2, always: bool = false) -> void:
	_said[number] = _round
	var item: Node2D = _items.get(number)
	if item == null:
		item = Node2D.new()
		item.draw.connect(_draw_one.bind(number, item))
		_items[number] = item
		_places[number] = at
		add_child(item)
	elif _places[number] != at:
		_places[number] = at
		item.queue_redraw()
	elif always or is_near(at):
		item.queue_redraw()


## Those not said since `begin` are let go.
func end() -> void:
	if _said.size() == 0:
		return
	_gone.clear()
	for number: int in _said:
		if _said[number] != _round:
			_gone.append(number)
	for number: int in _gone:
		_items[number].free()
		_items.erase(number)
		_places.erase(number)
		_said.erase(number)


func is_near(at: Vector2) -> bool:
	return view_boxes == null or view_boxes.is_empty() or view_boxes.has_point(at, NearPlacesScript.MARGIN)
