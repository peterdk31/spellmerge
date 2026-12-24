class_name BeamView
extends RefCounted
## What a viewer may know of the beams' rows (perf plan change 4, T4-10e:
## docs/milestones/perf-plan.md): the beam carrier hands one (`CarrierBeam.read_view`, through
## `SpellsView.beams`), so the area that draws the beams (Feel's `feel_beams.gd`) reads columns and
## asks no getter of the carrier by name. Row `at` of `rows` is a live beam while `on[at]` is not 0;
## its path's points are `count[at]` from `at * stride` of `points`, and it is drawn along them for
## its first `reach[at]` pixels.
##
## The columns are the carrier's own arrays while the runtime's view is attached (shared, nothing
## copied), and this view's own while it is detached (`hold_own`, then filled at each hand-over):
## core/spells/spells_view.gd. A test fills one by hand (`hold_own`, then its columns).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The rows (live or not) and how many points a row has room for.
var rows: int = 0
var stride: int = 0
## The runtime's clock as the rows were read, the share of a beam's life it fades over
## (`Carrier.fade`) and the room's size (what a growing beam grows to at most).
var clock: float = 0.0
var fade_share: float = 0.0
var room: float = INF
## By row: live or not, its path's points, how far along them it got, its caster (an actor id: its
## ramp), its spell tag, its birth (each beam's own number, so a row that a new beam took is told from
## the beam it had), the clock at its last hit, its life left and whole (seconds), and its spell
## (shared and never changed once compiled; null for none).
var on: PackedByteArray = PackedByteArray()
var count: PackedInt32Array = PackedInt32Array()
var points: PackedVector2Array = PackedVector2Array()
var reach: PackedFloat32Array = PackedFloat32Array()
var caster: PackedInt32Array = PackedInt32Array()
var tag: PackedInt64Array = PackedInt64Array()
var born: PackedInt64Array = PackedInt64Array()
var hit_at: PackedFloat32Array = PackedFloat32Array()
var life: PackedFloat32Array = PackedFloat32Array()
var span: PackedFloat32Array = PackedFloat32Array()
var spell: Array[CompiledSpell] = []
## By row, the flower beds it crossed (`CarrierBeam._bm_parts`): how many parts it has past its first, and
## for each, `RayHit.PARTS_MOST` a row, how far along its path it begins and its spell from there on.
var parts: PackedInt32Array = PackedInt32Array()
var part_from: PackedFloat32Array = PackedFloat32Array()
var part_spell: Array[CompiledSpell] = []


## The columns are this view's own from now on (new arrays, empty): before a copy is filled into
## them, so that filling never writes the carrier's.
func hold_own() -> void:
	on = PackedByteArray()
	count = PackedInt32Array()
	points = PackedVector2Array()
	reach = PackedFloat32Array()
	caster = PackedInt32Array()
	tag = PackedInt64Array()
	born = PackedInt64Array()
	hit_at = PackedFloat32Array()
	life = PackedFloat32Array()
	span = PackedFloat32Array()
	spell = []
	parts = PackedInt32Array()
	part_from = PackedFloat32Array()
	part_spell = []


## Every column and number of `other`, its columns themselves (nothing copied: never written here).
func share(other: BeamView) -> void:
	rows = other.rows
	stride = other.stride
	clock = other.clock
	fade_share = other.fade_share
	room = other.room
	on = other.on
	count = other.count
	points = other.points
	reach = other.reach
	caster = other.caster
	tag = other.tag
	born = other.born
	hit_at = other.hit_at
	life = other.life
	span = other.span
	spell = other.spell
	parts = other.parts
	part_from = other.part_from
	part_spell = other.part_spell


## `other` as it is now, its columns copied into this view's own (after `hold_own`), each cleared and
## filled.
func copy(other: BeamView) -> void:
	rows = other.rows
	stride = other.stride
	clock = other.clock
	fade_share = other.fade_share
	room = other.room
	on.clear()
	on.append_array(other.on)
	count.clear()
	count.append_array(other.count)
	points.clear()
	points.append_array(other.points)
	reach.clear()
	reach.append_array(other.reach)
	caster.clear()
	caster.append_array(other.caster)
	tag.clear()
	tag.append_array(other.tag)
	born.clear()
	born.append_array(other.born)
	hit_at.clear()
	hit_at.append_array(other.hit_at)
	life.clear()
	life.append_array(other.life)
	span.clear()
	span.append_array(other.span)
	spell.assign(other.spell)
	parts.clear()
	parts.append_array(other.parts)
	part_from.clear()
	part_from.append_array(other.part_from)
	part_spell.assign(other.part_spell)


## Room for `wanted` rows of `points_each` points in this view's own columns (a test's, after
## `hold_own`): the new rows off.
func hold(wanted: int, points_each: int) -> void:
	rows = wanted
	stride = points_each
	on.resize(wanted)
	count.resize(wanted)
	points.resize(wanted * points_each)
	reach.resize(wanted)
	caster.resize(wanted)
	tag.resize(wanted)
	born.resize(wanted)
	hit_at.resize(wanted)
	life.resize(wanted)
	span.resize(wanted)
	spell.resize(wanted)
	parts.resize(wanted)
	part_from.resize(wanted * RayHit.PARTS_MOST)
	part_spell.resize(wanted * RayHit.PARTS_MOST)


## Seconds since beam `at` last hit (`CarrierBeam.beam_since_hit`).
func since_hit(at: int) -> float:
	return clock - hit_at[at]


## How whole beam `at` looks, 1 to 0 as it dissolves at its end (`CarrierBeam.beam_fade`).
func fade(at: int) -> float:
	return Carrier.fade_of(fade_share, life[at], span[at])


## How many times wider than its carrier beam `at` is now (`CarrierBeam.beam_growth`).
func growth(at: int) -> float:
	var of: CompiledSpell = spell[at]
	if of == null or of.radius <= 0.0:
		return 1.0
	return CarrierBeam.width_of(of, span[at] - life[at], room) / (of.radius * 0.5)


## Beam `at`'s carrier's radius (its width at rest is half of it) and how much it grows a second
## (`ModifierBase.Behaviour.GROWTH`; `CarrierBeam.width_of`), its spell's (0 for none): what `growth`
## works out from, for a look that works it out itself (`BeamLooks`, Feel's).
func radius(at: int) -> float:
	return spell[at].radius if spell[at] != null else 0.0


## How many times its cards and its caster grew beam `at` (`CompiledSpell.radius_scale`; 1 for none):
## as many times wider as it hits (its width is half its radius), so its look is drawn as wide.
func size(at: int) -> float:
	return spell[at].radius_scale if spell[at] != null else 1.0


func grows(at: int) -> float:
	return spell[at].behaviour(ModifierBase.Behaviour.GROWTH) if spell[at] != null else 0.0


## Beam `at`'s core colour, packed look kinds, card id, infusions' looks and infusions' ids
## (`CarrierBeam.beam_tint`, `beam_look`, `beam_carrier_card`, `beam_infusions`, `beam_elements`):
## its spell's, so Feel reads no spell.
func tint(at: int) -> Color:
	return spell[at].tint if spell[at] != null else Color.WHITE


func look(at: int) -> int:
	return spell[at].look if spell[at] != null else 0


func carrier_card(at: int) -> StringName:
	return spell[at].carrier_card_id if spell[at] != null else &""


func infusions(at: int) -> PackedColorArray:
	return spell[at].infusion_looks if spell[at] != null else PackedColorArray()


func elements(at: int) -> Array[StringName]:
	return spell[at].element_ids if spell[at] != null else CarrierBeam.NO_ELEMENTS
