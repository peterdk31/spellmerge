class_name SwingView
extends RefCounted
## What a viewer may know of the swings' rows (perf plan change 4, T4-10e:
## docs/milestones/perf-plan.md): the swing carrier hands one (`CarrierSwing.read_view`, through
## `SpellsView.swings`), so the area that draws the swings' trails (Feel's `swing_trails.gd`) reads
## columns and asks no getter of the carrier by name. Row `at` of `rows` is a live swing while
## `on[at]` is not 0.
##
## The columns are the carrier's own arrays while the runtime's view is attached (shared, nothing
## copied), and this view's own while it is detached (`hold_own`, then filled at each hand-over):
## core/spells/spells_view.gd. A test fills one by hand (`hold_own`, `hold`, then its columns).

## View only: the simulation never reads it (core/sim/README.md).
const VIEW_ONLY: bool = true

var rows: int = 0
## By row: live or not, the number no other swing had (`CarrierSwing.swing_born`), the actor whose
## card it is and its spell tag, the hand it turns round, the aim it was cast along, the way it
## sweeps (1 clockwise on screen, -1 back), how far it has turned (radians), the seconds it has run
## and its wind-up's, its sweep's (`CarrierSwing._sw_life`: shorter when its staff casts again soon), and its spell (shared and never changed once compiled; null for none).
var on: PackedByteArray = PackedByteArray()
var born: PackedInt64Array = PackedInt64Array()
var actor: PackedInt32Array = PackedInt32Array()
var tag: PackedInt64Array = PackedInt64Array()
var origin: PackedVector2Array = PackedVector2Array()
var dir: PackedVector2Array = PackedVector2Array()
var side: PackedInt32Array = PackedInt32Array()
var turned: PackedFloat32Array = PackedFloat32Array()
var age: PackedFloat32Array = PackedFloat32Array()
var wind: PackedFloat32Array = PackedFloat32Array()
var life: PackedFloat32Array = PackedFloat32Array()
var spell: Array[CompiledSpell] = []
## By row, how far out it reaches as a share of its spell's `ray_length` (a claw's rake further out,
## `CarrierClaws.read_view`): 1 for a row past its end (a swing's view leaves it empty; `hold` never
## sizes it).
var far: PackedFloat32Array = PackedFloat32Array()


## The columns are this view's own from now on (new arrays, empty): before a copy is filled into
## them, so that filling never writes the carrier's.
func hold_own() -> void:
	on = PackedByteArray()
	born = PackedInt64Array()
	actor = PackedInt32Array()
	tag = PackedInt64Array()
	origin = PackedVector2Array()
	dir = PackedVector2Array()
	side = PackedInt32Array()
	turned = PackedFloat32Array()
	age = PackedFloat32Array()
	wind = PackedFloat32Array()
	life = PackedFloat32Array()
	spell = []
	far = PackedFloat32Array()


## Room for `wanted` rows in this view's own columns (a test's, after `hold_own`): the new rows off.
func hold(wanted: int) -> void:
	rows = wanted
	on.resize(wanted)
	born.resize(wanted)
	actor.resize(wanted)
	tag.resize(wanted)
	origin.resize(wanted)
	dir.resize(wanted)
	side.resize(wanted)
	turned.resize(wanted)
	age.resize(wanted)
	wind.resize(wanted)
	life.resize(wanted)
	spell.resize(wanted)


## Swing `at`'s arc (degrees), reach, sweep (seconds), core colour, packed look kinds and card id
## (`CarrierSwing.swing_arc`, `swing_reach`, `swing_sweep`, `swing_tint`, `swing_look`,
## `swing_carrier_card`): its spell's, so Feel reads no spell.
func arc(at: int) -> float:
	return spell[at].arc if spell[at] != null else 0.0


func reach(at: int) -> float:
	if spell[at] == null:
		return 0.0
	return spell[at].ray_length * (far[at] if at < far.size() else 1.0)


func sweep(at: int) -> float:
	return life[at] if spell[at] != null else 0.001


func tint(at: int) -> Color:
	return spell[at].tint if spell[at] != null else Color.WHITE


func look(at: int) -> int:
	return spell[at].look if spell[at] != null else 0


## The shader swing `at` trails with, as it was cast (its card's, its card's in a wizard's hands, or its
## staff's own: `StaffBase.snips`); null for the plain one.
func own_shader(at: int) -> Shader:
	return spell[at].look_shader if spell[at] != null else null


func carrier_card(at: int) -> StringName:
	return spell[at].carrier_card_id if spell[at] != null else &""
