class_name WispView
extends RefCounted
## What a viewer may know of the wisps this frame (the Wisp Swarm card): the wisps carrier fills one
## (`CarrierWisps.read_view`), so the area that draws them (Feel's `wisp_looks.gd`) reads one typed
## thing, not the carrier's rows or getters by name, as the Lob's look reads a `LobView`. Its arrays
## hold `wisps`. Grown only when a frame has more than ever before: filling it allocates nothing.
## Read it when filled; it changes next frame. The runtime's view holds the one the views read and
## says when it is filled (`SpellsView.wisps`: as a frame asks, or at the tick's end when detached).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

var wisps: int = 0
## Each wisp's id (the same while it lasts, never a later wisp's), where it is and its velocity, its
## age (seconds: it fades in), how far it has faded out once spent (0 while live, 1 gone), its caster
## (its ramp), its spell's tag (its cards' motes), look bits, core colour and size (its hit radius,
## and `grown`, how many times its cards and its caster grew it: `CompiledSpell.radius_scale`, which
## its look is drawn as many times as big by); and its row of
## the carrier (the same while it lasts: a look keeps what it drew of it there).
var id: PackedInt64Array = PackedInt64Array()
var row: PackedInt32Array = PackedInt32Array()
var at: PackedVector2Array = PackedVector2Array()
var vel: PackedVector2Array = PackedVector2Array()
var age: PackedFloat32Array = PackedFloat32Array()
var fade: PackedFloat32Array = PackedFloat32Array()
var caster: PackedInt32Array = PackedInt32Array()
var tag: PackedInt64Array = PackedInt64Array()
var look: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var radius: PackedFloat32Array = PackedFloat32Array()
var grown: PackedFloat32Array = PackedFloat32Array()


## Room for `wanted` wisps: grows, never shrinks.
func hold(wanted: int) -> void:
	if at.size() >= wanted:
		return
	var room: int = maxi(wanted, at.size() * 2)
	id.resize(room)
	row.resize(room)
	at.resize(room)
	vel.resize(room)
	age.resize(room)
	fade.resize(room)
	caster.resize(room)
	tag.resize(room)
	look.resize(room)
	core.resize(room)
	radius.resize(room)
	grown.resize(room)
