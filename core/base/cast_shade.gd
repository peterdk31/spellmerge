class_name CastShade
extends Marker2D
## A long shade that a standing thing casts away from a low light, and that changes with it: data on a
## plain node, as a `LightSpot` is. A prop's look puts one in the tree at its feet (`PropStateLook.casts`) and
## lowers it as its top comes off; a room's scene has a plain sprite cast one by the group GROUP and the
## metadata CASTS (Feel puts the node in for it); a body that never moves (a training dummy) has one in its own
## scene. Feel has it thrown away from its room's light (`RoomBase.shade_light`; gameplay/feel/lit_shades.gd); in a
## room that names none it throws none.
##
## View only: nothing in the game reads it.

## The group they are in; in a room's scene, the group of the sprites that cast one.
const GROUP: StringName = &"cast_shade"
## A scene's sprite's metadata: how high it stands (px).
const CASTS: StringName = &"casts"
## And, if it throws another shape than its own picture's: that shape, and how much of it (px) lies under its foot
## (`PropStateLook.casts_art`, `casts_below`).
const CASTS_ART: StringName = &"casts_art"
const CASTS_BELOW: StringName = &"casts_below"

const NO_LIGHT: Vector2 = Vector2.INF

## The ones that came, went, moved, were hidden or shown, or changed their height since Feel last took them (instance
## ids, `take_changed`): it works only these out again.
static var _changed: Dictionary[int, bool] = {}

## The ground it stands on, from this node, and how high it stands over it (px).
@export var ground: Rect2 = Rect2()
@export var height: float = 0.0:
	set(value):
		if value != height:
			height = value
			_change()
## A light of its own in the world, which may move (a lamp behind one who walks past); NO_LIGHT: its room's.
## Only in a room that names a `ShadeLight`, whose look it has.
var light: Vector2 = NO_LIGHT:
	set(value):
		if value != light:
			light = value
			_change()
## The picture whose shape it throws from this node's place, its foot (null: its ground's box), and the part
## of it (none: all of it). Set before it is in the tree: another shape is another shade.
@export var art: Texture2D = null
@export var region: Rect2i = Rect2i()
## How much of that picture lies under the foot, toward the light, as a share of `height`: the shade of a wide foot
## begins before its middle (`PropStateLook.casts_below`).
var below: float = 0.0
## Whether it takes the place of another of the same thing: it comes at once, as that one goes.
var replaces: bool = false
## Whether it is a scene's sprite's: seen as long as that is not hidden itself, though its room is out of view (a
## long shade may reach into it).
var laid: bool = false


func _init() -> void:
	add_to_group(GROUP)
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_ENTER_TREE, NOTIFICATION_EXIT_TREE, NOTIFICATION_TRANSFORM_CHANGED, NOTIFICATION_VISIBILITY_CHANGED]:
		_change()


func _change() -> void:
	mark(get_instance_id())


## The shade `id` (an instance's) is to be worked out again.
static func mark(id: int) -> void:
	_changed[id] = true


## The shades that changed since this was last asked, each once.
static func take_changed() -> Array[int]:
	var ids: Array[int] = _changed.keys()
	_changed.clear()
	return ids


static func any_changed() -> bool:
	return not _changed.is_empty()


## Whether its thing is there to throw it.
func is_cast() -> bool:
	return visible and (get_parent() as CanvasItem).visible if laid else is_visible_in_tree()


## The ground it stands on, in the world.
func world_ground() -> Rect2:
	return Rect2(global_position + ground.position, ground.size)
