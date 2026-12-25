class_name LobView
extends RefCounted
## What a viewer may know of the lobs in the air this frame (the Lob card): the lob carrier fills one
## (`CarrierLob.read_view`), so the area that draws them (Feel's `lob_looks.gd`) reads one typed
## thing, not the carrier's rows or getters by name, as the Pulse's look reads a `PulseView`. Its
## arrays hold `lobs`. Grown only when a frame has more than ever before: filling it allocates
## nothing. Read it when filled; it changes next frame. The runtime's view holds the one the views
## read and says when it is filled (`SpellsView.lobs`: as a frame asks, or at the tick's end when
## detached).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

var lobs: int = 0
## Each lob's id (the same while it lasts and hops, never a later lob's), where it was thrown from
## and where it lands (its throw now: a bounce's hop is a new throw), how far through its time in the
## air it is (0 as it leaves, 1 as it lands) and that time (seconds: its arc's height,
## `AirRules.height_at`), its caster (its ramp), its spell's tag (its cards' motes), look bits, core
## colour, how wide it bursts, and how many times its cards and its caster grew it (`grown`:
## `CompiledSpell.radius_scale`, which its ball and shadow are drawn as many times as big by, as its
## burst is).
var id: PackedInt64Array = PackedInt64Array()
var from: PackedVector2Array = PackedVector2Array()
var to: PackedVector2Array = PackedVector2Array()
var share: PackedFloat32Array = PackedFloat32Array()
var seconds: PackedFloat32Array = PackedFloat32Array()
var caster: PackedInt32Array = PackedInt32Array()
var tag: PackedInt64Array = PackedInt64Array()
var look: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var radius: PackedFloat32Array = PackedFloat32Array()
var grown: PackedFloat32Array = PackedFloat32Array()


## Room for `wanted` lobs: grows, never shrinks.
func hold(wanted: int) -> void:
	if from.size() >= wanted:
		return
	var room: int = maxi(wanted, from.size() * 2)
	id.resize(room)
	from.resize(room)
	to.resize(room)
	share.resize(room)
	seconds.resize(room)
	caster.resize(room)
	tag.resize(room)
	look.resize(room)
	core.resize(room)
	grown.resize(room)
	radius.resize(room)


## Where lob `r`'s shadow is on the floor now.
func ground(r: int) -> Vector2:
	return from[r].lerp(to[r], share[r])


## How high lob `r` is drawn above its shadow now (pixels): one gravity's arc over its time in the air.
func height(r: int) -> float:
	return AirRules.height_at(seconds[r], share[r])
