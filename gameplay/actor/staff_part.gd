class_name StaffPart
extends BodyPart
## A loose part of a living staff (docs/milestones/enemy-looks.md, "Loose parts"): a `BodyPart` on a
## spring of its own, which follows the body's `StaffMotion` late, overshoots and settles, so a prong
## springs, an icicle swings and a twig flaps after the body has stopped. With no motion (a body with
## no `StaffManner`) it is a plain `BodyPart`.
##
## - `hang`: how much it hangs plumb: the share of the body's lean it turns back against (1: straight
##   down whatever the body does; 0: it turns with the body; below 0: it leans further than the body).
## - `whip`: degrees it is left behind for each 100 degrees a second the body turns.
## - `opens`: degrees it turns as the wind-up grows (jaws opening, a hook drawn back); `opens_from_aim`:
##   that way when the body aims right, the other way when it aims left.
## - `snap`: degrees a second it is thrown the other way as the cast leaves.
## - `flinch`: degrees a second a hit throws it, the way the hit went.
## - `stiffness`, `damping`: its spring.
## - `flutter`, `flutter_rate`: degrees it stirs, so often a second, all the time (its `phase` apart).
## - `grows_from`, `grows_to`: with `grows`, it is not there at rest: it grows out of its place between
##   those shares of the wind-up, a little past its size, and shrinks away once the cast has left.
##   `fades` with it: it comes by fading in at its size instead (a coat of frost).

@export_group("Loose")
@export var hang: float = 0.0
@export var whip: float = 0.0
@export var opens: float = 0.0
@export var opens_from_aim: bool = false
@export var snap: float = 0.0
@export var flinch: float = 0.0
@export var stiffness: float = 120.0
@export var damping: float = 7.0
@export var flutter: float = 0.0
@export var flutter_rate: float = 0.6
@export_group("Growing")
@export var grows: bool = false
@export var fades: bool = false
@export_range(0.0, 1.0, 0.01) var grows_from: float = 0.0
@export_range(0.0, 1.0, 0.01) var grows_to: float = 1.0
@export_group("")

## The most it swings from its rest (degrees).
const MOST_SWING: float = 75.0
const MOST_SPEED: float = 900.0
## Turning slower than this (degrees a second) it is stepped at `StaffMotion.SLOW_STEP`.
const SLOW: float = 90.0
## How far past its size it grows before it settles there.
const PAST: float = 0.7

## The springs its row is in (`StaffSprings`: its look's, with its body's other parts, or its own), and where.
var _springs: StaffSprings = null
var _at: int = 0
## The wind-up it last grew by.
var _charge: float = -1.0


## Whether it has a spring to step (a trunk, a coat of frost: nothing turns it).
func swings() -> bool:
	return hang != 0.0 or whip != 0.0 or opens != 0.0 or snap != 0.0 or flinch != 0.0 or flutter != 0.0


## Its row is in `springs` from now on (`CreatureLook`: with its body's others, stepped in one call).
func swing_in(springs: StaffSprings) -> void:
	var row := PackedFloat64Array()
	row.resize(StaffSprings.Part.SIZE)
	row[StaffSprings.Part.TIME] = -1.0
	row[StaffSprings.Part.HANG] = hang
	row[StaffSprings.Part.WHIP] = whip
	row[StaffSprings.Part.OPENS] = opens
	row[StaffSprings.Part.FROM_AIM] = 1.0 if opens_from_aim else 0.0
	row[StaffSprings.Part.SNAP] = snap
	row[StaffSprings.Part.FLINCH] = flinch
	row[StaffSprings.Part.STIFFNESS] = stiffness
	row[StaffSprings.Part.DAMPING] = damping
	row[StaffSprings.Part.FLUTTER] = flutter
	row[StaffSprings.Part.FLUTTER_RATE] = flutter_rate
	row[StaffSprings.Part.PHASE] = phase
	row[StaffSprings.Part.ODD] = float(get_index() & 1)
	row[StaffSprings.Part.REST] = rest_rotation
	row[StaffSprings.Part.TURN] = rotation
	row[StaffSprings.Part.HIDDEN] = 0.0 if visible else 1.0
	_springs = springs
	_at = springs.add(self, row)


## How much of it is there (0 to 1, a little past 1 as it comes): for what grows.
func grown(charge: float) -> float:
	if not grows:
		return 1.0
	var share: float = clampf((charge - grows_from) / maxf(grows_to - grows_from, 0.01), 0.0, 1.0)
	return smoothstep(0.0, 1.0, share) if fades else sprung(share)


## `share` of the way out of its place, a little past its size as it comes.
static func sprung(share: float) -> float:
	var left: float = share - 1.0
	return 1.0 + (PAST + 1.0) * left * left * left + PAST * left * left if share > 0.0 else 0.0


## Drawn by the body's motion alone: a `BodyPart`'s own moves (`lean`, `sway`...) are for a body with none.
## Its look draws a body's parts together instead (`move_by` those that ask for it, then their springs in one call).
func show_pose(body: BodyPose) -> void:
	if body.motion == null:
		super.show_pose(body)
		return
	if moves_by_itself():
		move_by(body.motion)
	if swings():
		if _springs == null:
			swing_in(StaffSprings.new())
		_springs.swing(_at / StaffSprings.Part.SIZE, 1, body.motion.row, body.aim.x)


## True for a part that does more than swing: its look calls `move_by` every step.
func moves_by_itself() -> bool:
	return grows


## What it does besides swinging, before its spring is stepped: it grows with the wind-up.
func move_by(motion: StaffMotion) -> void:
	var charge: float = motion.charge
	if grows and charge != _charge:
		_charge = charge
		_show_grown(grown(charge))


func _show_grown(share: float) -> void:
	var there: bool = share > 0.01
	if visible != there:
		visible = there
	if _springs != null:
		_springs.rows[_at + StaffSprings.Part.HIDDEN] = 0.0 if there else 1.0
	if fades:
		if there and self_modulate.a != share:
			self_modulate.a = share
	elif there:
		scale = rest_scale * share
