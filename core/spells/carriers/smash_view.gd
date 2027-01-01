class_name SmashView
extends RefCounted
## What a viewer may know of the balls smashes have out this frame (`CarrierSmash.read_view`), read by Feel's
## `smash_looks.gd` as a weaving whip's ropes are from a `RopeView`. Its arrays hold `balls`; grown only when a frame has more
## than ever before. Read it when filled; it changes next frame (`SpellsView.smashes`).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true
## The most corners of a chain it tells.
const BENDS: int = 6

var balls: int = 0
## Each ball's id (the same while it is out, never a later one's), its caster and whether that body's own staff holds its
## chain (1), whether it is an echo's (1), its spell's tag, look bits, core colour and how many times its size it is.
var id: PackedInt64Array = PackedInt64Array()
var caster: PackedInt32Array = PackedInt32Array()
var held: PackedByteArray = PackedByteArray()
var echoed: PackedByteArray = PackedByteArray()
var tag: PackedInt64Array = PackedInt64Array()
var look: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var grown: PackedFloat32Array = PackedFloat32Array()
## The leg it is on (`CarrierSmash.OVER`, `DOWN`, `HOME`), how far through its way over it is and how far through the haul's
## time (0 to 1 each), the aim it was thrown along (unit), the hand that holds it, where the ball is on the floor (or over it,
## `CarrierSmash.height_at`), whether it is over a pit there (1), and the corners its
## chain lies round from the ball to the hand: how many, and BENDS places each in `bend`.
var leg: PackedByteArray = PackedByteArray()
var over: PackedFloat32Array = PackedFloat32Array()
var home: PackedFloat32Array = PackedFloat32Array()
var way: PackedVector2Array = PackedVector2Array()
var hand: PackedVector2Array = PackedVector2Array()
var at: PackedVector2Array = PackedVector2Array()
var pit: PackedByteArray = PackedByteArray()
var bends: PackedInt32Array = PackedInt32Array()
var bend: PackedVector2Array = PackedVector2Array()


## Room for `wanted` balls: grows, never shrinks.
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
	grown.resize(room)
	leg.resize(room)
	over.resize(room)
	home.resize(room)
	way.resize(room)
	hand.resize(room)
	at.resize(room)
	pit.resize(room)
	bends.resize(room)
	bend.resize(room * BENDS)
