extends RefCounted
## Stands the wizard (`passer.gd`) behind the arches of each hall that has some, as its layout is laid: `Lying`'s pictures
## of the group WAY, what is seen through each arch (content/rooms/castle/wall/arch_way). He is the layout's own child, so
## he goes with it, over its floor and under all that is drawn on the floor; and he is stepped while the hall is in the
## picture, so he waits for somebody to be there. View only.

const EventsScript := preload("res://core/events/events.gd")
const PasserScript := preload("res://gameplay/feel/passer.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")

## The group of what is seen through an arch he goes by behind (content/rooms/README.md, "The castle").
const WAY: StringName = &"wizards_way"
const NAME: StringName = &"Passer"

## Throws the dust his steps bring down (`passer.gd`, `dust`).
var dust: Callable = Callable()
## Makes the sound of his steps (`passer.gd`, `say`).
var say: Callable = Callable()

var _passers: Array[PasserScript] = []
## How big each one's hall is, beside `_passers`.
var _halls: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	ShaderWarmupScript.want(PasserScript.SHADER, ShaderWarmupScript.RECT)


## Hear the layouts laid on `events`.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)


func _on_room_built(_room_id: StringName, _number: int, layout_root: Node) -> void:
	lay(layout_root as Node2D)


## Stands him in `layout` if it has arches and not him already; whether it did.
func lay(layout: Node2D) -> bool:
	var lying: Node = layout.get_node_or_null(^"Lying") if layout != null else null
	if lying == null or layout.has_node(NodePath(NAME)):
		return false
	var ways: Array[Sprite2D] = []
	for child: Node in lying.get_children():
		var arch := child as Sprite2D
		if arch != null and arch.texture != null and arch.is_in_group(WAY):
			ways.append(arch)
	if ways.is_empty():
		return false
	var hall: Vector2 = PieceShape.extent_of(layout)
	var passer := PasserScript.new()
	passer.name = NAME
	passer.z_index = RoomBase.FLOOR_Z
	passer.dust = dust
	passer.say = say
	passer.stand_behind(ways, hall.x)
	layout.add_child(passer)
	_passers.append(passer)
	_halls.append(hall)
	return true


## A frame `delta` long, `picture` the world shown.
func step(delta: float, picture: Rect2) -> void:
	for i in range(_passers.size() - 1, -1, -1):
		if not is_instance_valid(_passers[i]):
			_passers.remove_at(i)
			_halls.remove_at(i)
		elif _passers[i].is_inside_tree() and picture.intersects(Rect2(_passers[i].global_position, _halls[i])):
			_passers[i].step(delta)


## Every one stood and not yet gone (a test's, a film's).
func standing() -> Array[PasserScript]:
	var found: Array[PasserScript] = []
	for passer in _passers:
		if is_instance_valid(passer):
			found.append(passer)
	return found
