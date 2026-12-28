class_name FenceView
extends RefCounted
## What a viewer may know of the arcs between fenced shots this frame (the Fence card):
## `SpellFences.read_view` fills one, so the area that draws them (Feel's `fence_looks.gd`) reads one
## typed thing, not the fences' rows, as the lobs' look reads a `LobView`. Its arrays hold `arcs`.
## Grown only when a frame has more than ever before: filling it allocates nothing. Read it when
## filled; it changes next frame.

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

var arcs: int = 0
## Each arc's two shots by sequence number (which arc it is), where each was a tick ago and is now,
## its age in seconds, and what each end is of: its caster, its core colour (its first infusion's; white
## for none) and its look bits.
var a_seq: PackedInt64Array = PackedInt64Array()
var b_seq: PackedInt64Array = PackedInt64Array()
var a_was: PackedVector2Array = PackedVector2Array()
var a_at: PackedVector2Array = PackedVector2Array()
var b_was: PackedVector2Array = PackedVector2Array()
var b_at: PackedVector2Array = PackedVector2Array()
var age: PackedFloat32Array = PackedFloat32Array()
var a_caster: PackedInt32Array = PackedInt32Array()
var b_caster: PackedInt32Array = PackedInt32Array()
var a_core: PackedColorArray = PackedColorArray()
var b_core: PackedColorArray = PackedColorArray()
var a_look: PackedInt32Array = PackedInt32Array()
var b_look: PackedInt32Array = PackedInt32Array()
## The seconds since it last struck (INF: never), and whether its second end did (1) or its first (0).
var struck: PackedFloat32Array = PackedFloat32Array()
var struck_by_b: PackedByteArray = PackedByteArray()


## Room for `wanted` arcs: grows, never shrinks.
func hold(wanted: int) -> void:
	if a_seq.size() >= wanted:
		return
	var room: int = maxi(wanted, a_seq.size() * 2)
	for column: Variant in [a_seq, b_seq, a_was, a_at, b_was, b_at, age, a_caster, b_caster, a_core, b_core, a_look, b_look, struck, struck_by_b]:
		column.resize(room)
