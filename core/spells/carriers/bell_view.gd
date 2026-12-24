class_name BellView
extends RefCounted
## What a viewer may know of the bells this frame (the Bell card): the bell carrier fills one
## (`CarrierBell.read_view`), so the area that draws them (Feel's `bell_looks.gd`) reads one typed
## thing, not the carrier's rows, as the lobs' look reads a `LobView`. Its arrays hold `bells`. Grown
## only when a frame has more than ever before. The runtime's view holds the one the views read and
## says when it is filled (`SpellsView.bells`).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

var bells: int = 0
## Each bell's id (never a later bell's), its spot and its rim's radius; how far through its fall it is
## (1 once landed), its seconds on the ground, how far through lifting off it is (0 while it stands)
## and how worn it is (1: broken; `worn_was`: before it was last struck); the seconds since it was last struck (below 0: never) and the way
## that pushed it; its ring of sound's radius (0: none runs) and how far through that ring's time it
## is; its caster (its ramp), its spell's tag, look bits, core colour and how many times its cards grew
## it.
var id: PackedInt64Array = PackedInt64Array()
var at: PackedVector2Array = PackedVector2Array()
var radius: PackedFloat32Array = PackedFloat32Array()
var fallen: PackedFloat32Array = PackedFloat32Array()
var age: PackedFloat32Array = PackedFloat32Array()
var over: PackedFloat32Array = PackedFloat32Array()
var worn: PackedFloat32Array = PackedFloat32Array()
var worn_was: PackedFloat32Array = PackedFloat32Array()
var struck: PackedFloat32Array = PackedFloat32Array()
var way: PackedVector2Array = PackedVector2Array()
var wave: PackedFloat32Array = PackedFloat32Array()
var wave_share: PackedFloat32Array = PackedFloat32Array()
var caster: PackedInt32Array = PackedInt32Array()
var tag: PackedInt64Array = PackedInt64Array()
var look: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var grown: PackedFloat32Array = PackedFloat32Array()
## How many bells of one cast it is, stacked and drawn as one.
var stack: PackedInt32Array = PackedInt32Array()


## Room for `wanted` bells: grows, never shrinks.
func hold(wanted: int) -> void:
	if at.size() >= wanted:
		return
	var room: int = maxi(wanted, at.size() * 2)
	id.resize(room)
	at.resize(room)
	radius.resize(room)
	fallen.resize(room)
	age.resize(room)
	over.resize(room)
	worn.resize(room)
	worn_was.resize(room)
	struck.resize(room)
	way.resize(room)
	wave.resize(room)
	wave_share.resize(room)
	caster.resize(room)
	tag.resize(room)
	look.resize(room)
	core.resize(room)
	grown.resize(room)
	stack.resize(room)
