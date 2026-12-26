extends RefCounted
## What lives in a room's own art and moves by a script of Feel's (content/rooms/README.md, "The castle's halls"): found
## by its group in a layout's `Decor` as that is laid, stepped while it is in the picture, let go with its layout. What each
## kind does is its own script's (`room_creature.gd`); a new one is a line in `_kind_of`.
## (What only loops is an AnimationPlayer of its scene and needs none of this.) View only.

const EventsScript := preload("res://core/events/events.gd")
const StirsScript := preload("res://gameplay/feel/stirs.gd")
const CreatureScript := preload("res://gameplay/feel/room_creature.gd")
const CatScript := preload("res://gameplay/feel/sleeping_cat.gd")
const ClothScript := preload("res://gameplay/feel/hanging_cloth.gd")
const HandScript := preload("res://gameplay/feel/reaching_hand.gd")

const VIEW_ONLY: bool = true

## How far outside the picture one still moves (px).
const NEAR: float = 240.0

## Makes a creature's sounds (`room_creature.gd`, `say`).
var say: Callable = Callable()

## The nodes, and what moves each, beside them.
var _nodes: Array[Node2D] = []
var _movers: Array[CreatureScript] = []


## Hear the layouts laid on `events`.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)


func _on_room_built(_room_id: StringName, _number: int, layout_root: Node) -> void:
	lay(layout_root)


## Takes in what lives in `layout`; how many were found.
func lay(layout: Node) -> int:
	var decor: Node = layout.get_node_or_null(^"Decor") if layout != null else null
	if decor == null:
		return 0
	var found: int = 0
	for child: Node in decor.get_children():
		var node := child as Node2D
		if node == null or _nodes.has(node):
			continue
		var mover: CreatureScript = _kind_of(node)
		if mover != null and mover.take(node):
			mover.say = say
			_nodes.append(node)
			_movers.append(mover)
			found += 1
	return found


static func _kind_of(node: Node) -> CreatureScript:
	if node.is_in_group(CatScript.GROUP):
		return CatScript.new()
	if node.is_in_group(HandScript.GROUP):
		return HandScript.new()
	if node.is_in_group(ClothScript.GROUP):
		return ClothScript.new()
	return null


## A frame `delta` long, `picture` the world shown; `stirs`: the blasts of now, on Feel's clock `now` (null: all is quiet).
func step(delta: float, picture: Rect2, stirs: StirsScript = null, now: float = 0.0) -> void:
	for i in range(_nodes.size() - 1, -1, -1):
		if not is_instance_valid(_nodes[i]):
			_nodes.remove_at(i)
			_movers.remove_at(i)
			continue
		if not _nodes[i].is_inside_tree() or not picture.grow(NEAR).has_point(_nodes[i].global_position):
			continue
		var loud: float = stirs.loud_at(_nodes[i].global_position, _movers[i].hears, now) if stirs != null else 0.0
		_movers[i].step(delta, loud)


## What moves each one still there (a test's, a film's).
func movers() -> Array[CreatureScript]:
	var found: Array[CreatureScript] = []
	for i in _nodes.size():
		if is_instance_valid(_nodes[i]):
			found.append(_movers[i])
	return found
