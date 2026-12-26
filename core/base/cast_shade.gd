class_name CastShade
extends Marker2D
## A long shade that a standing thing casts away from a low light, and that changes with it (the castle
## gardens' hedges, docs/milestones/castle-gardens.md): data on a plain node, as a `LightSpot` is. A prop's
## look puts one in the tree at its feet (`PropStateLook.casts`) and lowers it as its top comes off; Feel
## draws them all as one shape (gameplay/feel/cast_shades.gd). A thing that never changes has its shade
## baked into the floor instead (content/rooms/README.md, "Lying"), which costs a frame nothing.
##
## View only: nothing in the game reads it.

## The group they are in.
const GROUP: StringName = &"cast_shade"

## How many times one came, went, moved, was hidden or shown, or changed its height: Feel works the shades
## out again only when this changed.
static var changes: int = 0

## The ground it stands on, from this node, and how high it stands over it (px).
var ground: Rect2 = Rect2()
var height: float = 0.0:
	set(value):
		if value != height:
			height = value
			changes += 1


func _init() -> void:
	add_to_group(GROUP)
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_ENTER_TREE, NOTIFICATION_EXIT_TREE, NOTIFICATION_TRANSFORM_CHANGED, NOTIFICATION_VISIBILITY_CHANGED]:
		changes += 1


## The ground it stands on, in the world.
func world_ground() -> Rect2:
	return Rect2(global_position + ground.position, ground.size)
