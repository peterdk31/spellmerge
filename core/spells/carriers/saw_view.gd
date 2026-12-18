class_name SawView
extends RefCounted
## What a viewer may know of the saw discs rolling this frame (the Saw Disc card): the saw carrier
## fills one (`CarrierSaw.read_view`), so the area that draws them (Feel's `saw_looks.gd`) reads one
## typed thing, not the carrier's rows or getters by name, as the Lob's look reads a `LobView`. Its
## arrays hold `discs`. Grown only when a frame has more than ever before: filling it allocates
## nothing. Read it when filled; it changes next frame. The runtime's view holds the one the views
## read and says when it is filled (`SpellsView.saws`: as a frame asks, or at the tick's end when
## detached).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

var discs: int = 0
## Each disc's id (the same while it rolls, never a later disc's), where it is and its way (unit),
## the side its wall is on (+1 or -1, the way it turns toward it; 0 rolling free) and whether it
## ground along it this step (1), how far it has turned on itself (radians: its spin), how far through
## its life it is (0 to 1), its caster (its ramp), its spell's tag (its cards' motes), look bits, core
## colour and its radius, and how many times its cards and its caster grew it (`grown`:
## `CompiledSpell.radius_scale`, which its teeth are drawn as many times as long by, as its radius is).
var id: PackedInt64Array = PackedInt64Array()
var at: PackedVector2Array = PackedVector2Array()
var dir: PackedVector2Array = PackedVector2Array()
var side: PackedInt32Array = PackedInt32Array()
var grind: PackedByteArray = PackedByteArray()
var turned: PackedFloat32Array = PackedFloat32Array()
var share: PackedFloat32Array = PackedFloat32Array()
var caster: PackedInt32Array = PackedInt32Array()
var tag: PackedInt64Array = PackedInt64Array()
var look: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var radius: PackedFloat32Array = PackedFloat32Array()
var grown: PackedFloat32Array = PackedFloat32Array()


## Room for `wanted` discs: grows, never shrinks.
func hold(wanted: int) -> void:
	if at.size() >= wanted:
		return
	var room: int = maxi(wanted, at.size() * 2)
	id.resize(room)
	at.resize(room)
	dir.resize(room)
	side.resize(room)
	grind.resize(room)
	turned.resize(room)
	share.resize(room)
	caster.resize(room)
	tag.resize(room)
	look.resize(room)
	core.resize(room)
	radius.resize(room)
	grown.resize(room)


## The way from disc `r`'s middle to the wall it rolls along (unit; zero rolling free).
func wall_way(r: int) -> Vector2:
	if side[r] == 0:
		return Vector2.ZERO
	return Vector2(-dir[r].y, dir[r].x) * float(side[r])


## Where disc `r` touches its wall (its middle when it rolls free).
func contact(r: int) -> Vector2:
	return at[r] + wall_way(r) * radius[r]
