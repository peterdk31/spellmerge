class_name ThunderboltView
extends RefCounted
## What a viewer may know of the thunderbolts this frame (the Thunderbolt card): the thunderbolt
## carrier fills one (`CarrierThunderbolt.read_view`), so the area that draws them (Feel's
## `thunderbolt_looks.gd`) reads one typed thing, not the carrier's rows or getters by name, as the
## lobs' look reads a `LobView`. Its arrays hold `bolts`. Grown only when a frame has more than ever
## before: filling it allocates nothing. Read it when filled; it changes next frame. The runtime's
## view holds the one the views read and says when it is filled (`SpellsView.bolts`).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true
## The most infusions a bolt shows, each a strand of its braid (docs/milestones/thunderbolt.md).
const STRANDS: int = 3

var bolts: int = 0
## Each bolt's id (the same while it lasts, never a later bolt's), where it struck, its age since
## the strike and its look's time (seconds), how many bolts of its cast stack on it, its caster (its
## ramp), its spell's tag, look bits, core colour, how wide it strikes, how many times its cards and
## its caster grew it (`grown`: `CompiledSpell.radius_scale`, which the bolt is drawn as many times
## as wide by), and its infusions: `strands` of them, each one's colour (`strand_colour`, STRANDS a
## bolt, rgb its tint) and element (`element`, STRANDS a bolt; &"" past `strands`).
var id: PackedInt64Array = PackedInt64Array()
var at: PackedVector2Array = PackedVector2Array()
var age: PackedFloat32Array = PackedFloat32Array()
var life: PackedFloat32Array = PackedFloat32Array()
var stack: PackedInt32Array = PackedInt32Array()
var caster: PackedInt32Array = PackedInt32Array()
var tag: PackedInt64Array = PackedInt64Array()
var look: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var radius: PackedFloat32Array = PackedFloat32Array()
var grown: PackedFloat32Array = PackedFloat32Array()
var strands: PackedInt32Array = PackedInt32Array()
var strand_colour: PackedColorArray = PackedColorArray()
var element: Array[StringName] = []


## Room for `wanted` bolts: grows, never shrinks.
func hold(wanted: int) -> void:
	if at.size() >= wanted:
		return
	var room: int = maxi(wanted, at.size() * 2)
	id.resize(room)
	at.resize(room)
	age.resize(room)
	life.resize(room)
	stack.resize(room)
	caster.resize(room)
	tag.resize(room)
	look.resize(room)
	core.resize(room)
	radius.resize(room)
	grown.resize(room)
	strands.resize(room)
	strand_colour.resize(room * STRANDS)
	element.resize(room * STRANDS)


## Bolt `r`'s strands from its spell's infusions: each different element once, in slot order, at
## most STRANDS, coloured by its look (`CompiledSpell.infusion_looks`, which lists each different
## infusion once in the same order).
func set_strands(r: int, elements: Array[StringName], looks: PackedColorArray) -> void:
	var n: int = 0
	for e in elements:
		if n >= STRANDS:
			break
		var seen: bool = false
		for k in n:
			if element[r * STRANDS + k] == e:
				seen = true
				break
		if seen:
			continue
		element[r * STRANDS + n] = e
		var tint: Color = looks[n] if n < looks.size() else Color.WHITE
		strand_colour[r * STRANDS + n] = Color(tint.r, tint.g, tint.b, 1.0)
		n += 1
	for k in range(n, STRANDS):
		element[r * STRANDS + k] = &""
		strand_colour[r * STRANDS + k] = Color.WHITE
	strands[r] = n


## Bolt `r` is drawn by somebody else this frame: the last bolt takes its row.
func drop(r: int) -> void:
	var last: int = bolts - 1
	bolts = last
	if r == last:
		return
	id[r] = id[last]
	at[r] = at[last]
	age[r] = age[last]
	life[r] = life[last]
	stack[r] = stack[last]
	caster[r] = caster[last]
	tag[r] = tag[last]
	look[r] = look[last]
	core[r] = core[last]
	radius[r] = radius[last]
	grown[r] = grown[last]
	strands[r] = strands[last]
	for k in STRANDS:
		strand_colour[r * STRANDS + k] = strand_colour[last * STRANDS + k]
		element[r * STRANDS + k] = element[last * STRANDS + k]
