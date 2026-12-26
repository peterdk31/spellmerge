class_name CastShade
extends Marker2D
## A long shade that a standing thing casts away from a low light, and that changes with it: data on a
## plain node, as a `LightSpot` is. A prop's look puts one in the tree at its feet (`PropStateLook.casts`) and
## lowers it as its top comes off; a room's scene has a plain sprite cast one by the group GROUP and the
## metadata CASTS (Feel puts the node in for it). In a room that names its light (`RoomBase.shade_light`) Feel
## draws it by that light (gameplay/feel/lit_shades.gd), elsewhere by the castle gardens' sun
## (gameplay/feel/cast_shades.gd). A thing that never changes may have its shade baked into the floor instead
## (content/rooms/README.md, "Lying"), which costs a frame nothing.
##
## View only: nothing in the game reads it.

## The group they are in; in a room's scene, the group of the sprites that cast one.
const GROUP: StringName = &"cast_shade"
## A scene's sprite's metadata: how high it stands (px).
const CASTS: StringName = &"casts"

## How many times one came, went, moved, was hidden or shown, or changed its height: Feel works the gardens'
## shades out again only when this changed.
static var changes: int = 0
## The ones that did since Feel last took them (instance ids, `take_changed`): it works only these out again.
static var _changed: Dictionary[int, bool] = {}

## The ground it stands on, from this node, and how high it stands over it (px).
var ground: Rect2 = Rect2()
var height: float = 0.0:
	set(value):
		if value != height:
			height = value
			_change()
## The picture whose shape it throws from this node's place, its foot (null: its ground's box), and the part
## of it (none: all of it). Set before it is in the tree: another shape is another shade.
var art: Texture2D = null
var region: Rect2i = Rect2i()


func _init() -> void:
	add_to_group(GROUP)
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_ENTER_TREE, NOTIFICATION_EXIT_TREE, NOTIFICATION_TRANSFORM_CHANGED, NOTIFICATION_VISIBILITY_CHANGED]:
		_change()


func _change() -> void:
	changes += 1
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


## The ground it stands on, in the world.
func world_ground() -> Rect2:
	return Rect2(global_position + ground.position, ground.size)
