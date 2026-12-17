class_name StandInView
extends RefCounted
## What a viewer may know this frame of the melee carriers no staff holds (the owner,
## 2026-11-30): a carrier that plays its own staff animation (`Carrier.poses_itself`) and is cast by
## a point or a shot (a Penta copy on its ring, a payload), or by a body that is not the actor's
## own (a decoy, whose look is a copy with no staff: `Carrier.stood_in`), has no staff to play it,
## so it winds up on its own (`StaffPoses.stand_in_wind`) and the looks draw a stand-in of its
## caster's body there, playing it (Feel's `stand_ins.gd`). `Spells.read_stand_ins` fills one from every carrier
## (`Carrier.add_stand_ins`), so the area that draws them reads one typed thing, as the Pulse's
## rings are read (`PulseView`). Grown only when a frame has more than ever before: filling it
## allocates nothing. Read it when filled; it changes next frame. The runtime's view holds the one
## the views read and says when it is filled (`SpellsView.stand_ins`: as a frame asks, or at the
## tick's end when detached). A stand-in lasts as long as its
## carrier's row: the animation's keys after the strike are not played (it goes as it struck).
##
## An echo is the other kind (the owner, 2026-12-17: "Draw each extra weapon"): a strike its cards
## made beside the one a staff plays (Double, Triple, Plus Two: N thrusts, lashes, heads, blows from
## one cast) has a body that holds it, but its staff plays only one of them. Each other is told here
## too (`fill_echo`, `Carrier.echo_rank`), playing its staff's own animation at its own place, and
## the looks draw its staff's form alone there, see-through, as a ghost of it (`echo`). An echo of
## another carrier than the staff plays (a Javelin + Whip Double's lash) is its own carrier's weapon,
## playing its own carrier's animation at its own age (the owner, 2026-12-17: "each echo shows its
## own carrier's weapon").

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true
## The numbers of one stand-in's animation in `look`: `StaffPoses.Look`'s, then how far its staff
## is in its form (`form`), how far its tip is put on the point it strikes, and how many times its
## cards grew it.
const FORM: int = StaffPoses.Look.SIZE
const LAND: int = StaffPoses.Look.SIZE + 1
const GROWN: int = StaffPoses.Look.SIZE + 2
const SIZE: int = StaffPoses.Look.SIZE + 3
## How far (pixels) an echo along the same aim as one before it is set aside (`fill_echo`): enough to
## be seen as another weapon, within what a thrust or a lash hits across.
const ECHO_SHIFT: float = 7.0
## An id is its carrier's number (`kind`) times this, and its row's birth.
const KIND_STEP: int = 1 << 40

var count: int = 0
## The carrier being read (set by `Spells.read_stand_ins` before each adds its own).
var kind: int = 0
## Each stand-in's id (the same while its swing or slam lasts, never a later one's), the actor whose
## card it is (the body it copies, its colour), where its hand is (what holds the carrier: the
## point, or the shot as it flies), and the point it strikes from that hand (INF for none).
var id: PackedInt64Array = PackedInt64Array()
var actor: PackedInt32Array = PackedInt32Array()
var hand: PackedVector2Array = PackedVector2Array()
var land: PackedVector2Array = PackedVector2Array()
## The body that holds it when that is not the actor's own (a decoy's: the stand-in plays the
## animation for it, and its look gives way while it does), else -1 (a point or a shot holds it).
var holder: PackedInt32Array = PackedInt32Array()
## Its animation now: SIZE numbers each, stand-in `n`'s from `n * SIZE`.
var look: PackedFloat32Array = PackedFloat32Array()
## Its spell's infusions (`CompiledSpell.infusion_looks`: shared, read only).
var infusions: Array[PackedColorArray] = []
## What its staff turns into (`CompiledSpell.staff_form`: `&"hammer"`, `&"spear"`, `&""` none).
var form: Array[StringName] = []
## 1 for an echo of a staff's strike (`fill_echo`: its staff alone, drawn as a ghost), 0 for a
## stand-in (`fill`: a copy of its caster's body).
var echo: PackedByteArray = PackedByteArray()


## Makes room for one more stand-in and returns its place: its numbers start at `place * SIZE` of
## `look`. Its id is set from `born`; the caller fills the rest.
func add(born: int) -> int:
	var place: int = count
	if id.size() <= place:
		var room: int = maxi(place + 1, id.size() * 2)
		id.resize(room)
		actor.resize(room)
		hand.resize(room)
		land.resize(room)
		holder.resize(room)
		look.resize(room * SIZE)
		infusions.resize(room)
		form.resize(room)
		echo.resize(room)
	id[place] = kind * KIND_STEP + born
	count += 1
	return place


## Fills the stand-in at `place` (from `add`): `spell`'s animation `age` seconds in, with `wind` and
## `strike` seconds of wind-up and strike, aimed along `dir` and turning `side`, worked out by
## `poses`; the body of `actor`, its hand at `hand`, striking `land` from it (INF for no point),
## held by the body `held_by` (-1: none; see `holder`). False, and the stand-in dropped, when it
## plays no animation.
func fill(place: int, poses: StaffPoses, spell: CompiledSpell, age: float, wind: float, dir: Vector2, side: int, of_actor: int, at_hand: Vector2, strikes: Vector2, held_by: int) -> bool:
	if not poses.read_stand_in(spell, age, wind, maxf(spell.lifetime, 0.001), dir, side, look, place * SIZE):
		drop()
		return false
	actor[place] = of_actor
	hand[place] = at_hand
	land[place] = strikes
	holder[place] = held_by
	infusions[place] = spell.infusion_looks
	form[place] = spell.staff_form
	echo[place] = 0
	return true


## Fills the echo at `place` (from `add`) of `of_actor`'s staff for a strike of `spell`, `age`
## seconds old, of `wind` and `strike` seconds of wind-up and strike: its animation now
## (`StaffPoses.read_echo`: the staff's own for a strike of the carrier it plays, else its own
## carrier's), along `dir` and turning `side`, its hand at `at_hand`, striking `strikes` from it (INF
## for no point). False, and the echo dropped, when it plays none.
func fill_echo(place: int, poses: StaffPoses, spell: CompiledSpell, age: float, wind: float, strike: float, dir: Vector2, side: int, of_actor: int, at_hand: Vector2, strikes: Vector2) -> bool:
	if not poses.read_echo(of_actor, spell, age, wind, strike, dir, side, look, place * SIZE):
		drop()
		return false
	actor[place] = of_actor
	hand[place] = at_hand
	land[place] = strikes
	# Its staff's own body holds it, and its look plays on: no other body gives way.
	holder[place] = -1
	infusions[place] = spell.infusion_looks
	form[place] = spell.staff_form
	echo[place] = 1
	return true


## Where an echo is set aside from its strike's hand, the strike aimed along `aim`: `rank`
## (`Carrier.echo_rank`) is where it is among the strikes of its cast along the same aim, and it is
## set that many ECHO_SHIFT aside, alternately left and right of its line, so a Double's second
## thrust is seen beside the staff's, not hidden under it, its point still beside its thrust's line,
## within what it hits.
static func aside(aim: Vector2, rank: int) -> Vector2:
	if rank <= 0:
		return Vector2.ZERO
	var across: Vector2 = Vector2(-aim.y, aim.x).normalized()
	return across * ECHO_SHIFT * ceilf(float(rank) * 0.5) * (1.0 if rank % 2 == 1 else -1.0)


## The stand-in just added is not shown after all (it plays no animation).
func drop() -> void:
	count -= 1
