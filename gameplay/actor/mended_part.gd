class_name MendedPart
extends StaffPart
## The upper half of a broken staff, held to its foot by what mended it (a Fallen Staff's grave roots,
## docs/milestones/enemy-looks.md): a `StaffPart` that also
##
## - **gets up** as its body has come in: it comes out of the ground `folded` degrees over its break and
##   rises on a spring, past upright and back;
## - **slumps** that way again, by `slumps` of it, while its body is dazed;
## - **strains** off its break by `lifts` pixels as it winds up (its roots stretch under it, drawn
##   behind), and drops back onto it with the cast.
##
## Drawn only, as every part.

@export var folded: float = 0.0
@export_range(0.0, 1.0, 0.01) var slumps: float = 0.4
@export var lifts: float = 0.0

## How hard it gets up, and how soon it is still.
const GETS_UP: float = 90.0
const SETTLES: float = 9.0
## The most it goes past upright (a share of `folded`).
const MOST_PAST: float = 0.35

## How far it is folded over (1 whole, 0 upright, below 0: past it), its speed and its clock.
var fold: float = 1.0
var _fold_speed: float = 0.0
var _folds_at: float = -1.0


func swings() -> bool:
	return true


func swing_in(springs: StaffSprings) -> void:
	super.swing_in(springs)
	# (Its spring may wait a step while it gets up.)
	springs.rows[_at + StaffSprings.Part.ALWAYS] = 1.0
	springs.rows[_at + StaffSprings.Part.EXTRA] = folded * fold


func moves_by_itself() -> bool:
	return true


func move_by(motion: StaffMotion) -> void:
	super.move_by(motion)
	if _folds_at < 0.0:
		_folds_at = motion.time
	_step_fold(minf(motion.time - _folds_at, 0.1), 1.0 if motion.awake <= 0.0 else slumps * motion.daze)
	_folds_at = motion.time
	if _springs != null:
		_springs.rows[_at + StaffSprings.Part.EXTRA] = folded * fold
	if absf(_fold_speed * folded) > SLOW:
		# Its body is not stepped every other frame while it gets up or slumps.
		motion.slow = false
	var place: Vector2 = rest_position - Vector2(0.0, lifts * motion.charge * _parent_detail)
	if position != place:
		position = place


func _step_fold(left: float, goal: float) -> void:
	while left > 0.0:
		var dt: float = minf(left, StaffMotion.LONGEST)
		_fold_speed += ((goal - fold) * GETS_UP - _fold_speed * SETTLES) * dt
		fold = clampf(fold + _fold_speed * dt, -MOST_PAST, 1.0)
		left -= dt


## A snapshot's body stands as it is: up.
func forget_phases() -> void:
	super.forget_phases()
	fold = 0.0
	_fold_speed = 0.0
