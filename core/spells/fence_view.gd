class_name FenceView
extends RefCounted
## What a viewer may know of the arcs between fenced shots this frame (the Electric Fence card):
## `SpellFences.read_view` fills one, so the area that draws them (Feel's `fence_looks.gd`) reads one
## typed thing, not the fences' rows, as the lobs' look reads a `LobView`. Its arrays hold `arcs`.
## Grown only when a frame has more than ever before: filling it allocates nothing. Read it when
## filled; it changes next frame.

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

var arcs: int = 0
## Each arc's two shots by sequence number (which arc it is), where each was a tick ago and is now,
## its age in seconds, whose it is drawn as (an end's caster: an enemy's where one is), its core colour
## (its older end's, the other's where that has none) and both ends' look bits.
var a_seq: PackedInt64Array = PackedInt64Array()
var b_seq: PackedInt64Array = PackedInt64Array()
var a_was: PackedVector2Array = PackedVector2Array()
var a_at: PackedVector2Array = PackedVector2Array()
var b_was: PackedVector2Array = PackedVector2Array()
var b_at: PackedVector2Array = PackedVector2Array()
var age: PackedFloat32Array = PackedFloat32Array()
var caster: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var look: PackedInt32Array = PackedInt32Array()


## Room for `wanted` arcs: grows, never shrinks.
func hold(wanted: int) -> void:
	if a_seq.size() >= wanted:
		return
	var room: int = maxi(wanted, a_seq.size() * 2)
	for column: Variant in [a_seq, b_seq, a_was, a_at, b_was, b_at, age, caster, core, look]:
		column.resize(room)
