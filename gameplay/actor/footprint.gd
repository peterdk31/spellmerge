class_name Footprint
extends ActorComponent
## The ground a body stands on (props W4, docs/milestones/props.md): a circle of `radius` round
## `offset` from its feet, or a box `size` across. Every actor has one: its scene's, or one the
## actor adds itself as it adds `Phases` (`Actor._find_components`), with the default circle.
##
## One rule, by whether the body can move (owner, 2026-11-11):
## - **A body that walks** (it has a Mover) slides along the walls as its circle (`Actor.move`,
##   `RoomGrid.slide_body`), and lands clear of them as it (a teleport). Bodies that walk
##   part softly (Combat's push), never by their footprints.
## - **A body that cannot move** (no Mover: a prop, a training dummy) is solid ground to the bodies
##   that walk: it lays its footprint, the box when it has a `size`, else the circle, into the
##   room grid's ground (`RoomGrid.set_footprint`, `Projectiles.grid()`) while it is in the tree and `solid`
##   (`set_solid`: a broken crate's rubble is not, W6), where it stands when it enters.
##
## Shots, rays and sight pass over it, and hit the body by its hurt shape as any other (a piercing
## shot goes on through a prop). The hurt shape is the body's own (a tree's canopy), the footprint its
## feet (the trunk). The footprint the actor adds itself under a box hurt shape is that box's base
## (`fit_base`). An AI's line of fire minds it unless it is `low`.

const ActorsScript := preload("res://core/actors/actors.gd")

## The circle's radius when its scene names none.
const DEFAULT_RADIUS: float = 6.0
## The circle's radius in pixels: the body against the walls (a wizard 6, a mite 5).
@export var radius: float = DEFAULT_RADIUS
## A box this wide and high in place of the circle, for a body that cannot move (zero: the circle).
## A body that walks slides as its circle whatever this is.
@export var size: Vector2 = Vector2.ZERO
## Its centre, from the feet, where a body that cannot move lays it (a body that walks slides as the
## circle at its feet).
@export var offset: Vector2 = Vector2.ZERO
## Whether a body that cannot move blocks the bodies that walk (`set_solid`).
@export var solid: bool = true
## Whether shots pass over the body that cannot move (a pond, a low wall, a cut hedge): its ground stops
## feet alone, and an AI takes it for no cover (`RoomGrid.ground_clear`). `set_ground`.
@export var low: bool = false

## How deep a box's base is, as a share of the box's height (`fit_base`): the ground under a body
## drawn as its front and top, the bottom half of it.
const BASE_SHARE: float = 0.5


func attach() -> void:
	_lay()


func detach() -> void:
	if actor.mover == null and actor.projectiles != null and is_instance_valid(actor.projectiles):
		actor.projectiles.grid().set_footprint(actor.id, Vector2.ZERO, Vector2.ZERO, 0.0)


## Stand on the base of a box `box_size` across centred `box_offset` from the feet (a hurt box):
## as wide, BASE_SHARE as deep, its bottom edge on the box's. Before it is attached.
func fit_base(box_size: Vector2, box_offset: Vector2) -> void:
	size = Vector2(box_size.x, box_size.y * BASE_SHARE)
	offset = Vector2(box_offset.x, box_offset.y + (box_size.y - size.y) * 0.5)


## Block the bodies that walk from now on (`on`), or not.
func set_solid(on: bool) -> void:
	set_ground(on, low)


## As `set_solid`, and whether shots pass over it from now on (`is_low`).
func set_ground(on: bool, is_low: bool) -> void:
	if on == solid and is_low == low:
		return
	solid = on
	low = is_low
	if actor != null:
		actor.view_due = true
	_lay()


## The body grew or shrank by `factor` (`Actor.set_size`): the circle, the box and its place with it.
func scale_by(factor: float) -> void:
	radius *= factor
	size *= factor
	offset *= factor
	_lay()


## What a body that cannot move lays is the projectile manager's ground, hashed there; nothing here
## differs between two bodies made alike (props W2's rest).
func at_rest() -> bool:
	return true


## The box round it with the body's feet at `feet` (the box, else the circle's), in the same space.
func rect_at(feet: Vector2) -> Rect2:
	var half: Vector2 = size * 0.5 if size.x > 0.0 and size.y > 0.0 else Vector2(radius, radius)
	return Rect2(feet + offset - half, half * 2.0)


## Lay it where the body stands (a body that cannot move, in the tree with an id), or nothing.
func _lay() -> void:
	if actor == null or actor.mover != null or actor.projectiles == null or actor.id == ActorsScript.NONE or not actor.is_in_play():
		return
	if solid:
		actor.projectiles.grid().set_footprint(actor.id, actor.place() + offset, size, radius, low)
	else:
		actor.projectiles.grid().set_footprint(actor.id, Vector2.ZERO, Vector2.ZERO, 0.0)
