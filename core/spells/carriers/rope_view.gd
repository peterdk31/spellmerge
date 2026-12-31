class_name RopeView
extends RefCounted
## What a viewer may know of the ropes a weaving whip has out this frame (`CarrierWhipWaves.read_view`), read by Feel's
## `rope_looks.gd` as the Saw Disc's look reads a `SawView`. Its arrays hold `ropes`; grown only when a frame has more
## than ever before. Read it when filled; it changes next frame (`SpellsView.ropes`).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true
## The points each rope is drawn through, from the hand to its end, evenly along its line.
const POINTS: int = 41

var ropes: int = 0
## Each rope's id (the same while it is out, never a later one's), its caster and whether that body's own staff holds it
## (1), whether it is an echo's (1), its spell's tag, look bits, core colour and hit radius, its line's way (unit), how long it is out, and its
## POINTS points in the world, exactly where it strikes.
var id: PackedInt64Array = PackedInt64Array()
var caster: PackedInt32Array = PackedInt32Array()
var held: PackedByteArray = PackedByteArray()
var echoed: PackedByteArray = PackedByteArray()
var tag: PackedInt64Array = PackedInt64Array()
var look: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var radius: PackedFloat32Array = PackedFloat32Array()
var way: PackedVector2Array = PackedVector2Array()
var length: PackedFloat32Array = PackedFloat32Array()
var points: PackedVector2Array = PackedVector2Array()


## Room for `wanted` ropes: grows, never shrinks.
func hold(wanted: int) -> void:
	if id.size() >= wanted:
		return
	var room: int = maxi(wanted, id.size() * 2)
	id.resize(room)
	caster.resize(room)
	held.resize(room)
	echoed.resize(room)
	tag.resize(room)
	look.resize(room)
	core.resize(room)
	radius.resize(room)
	way.resize(room)
	length.resize(room)
	points.resize(room * POINTS)
