class_name FlamePart
extends StaffPart
## A flame on a living staff (docs/milestones/enemy-looks.md, "Loose parts"): a `StaffPart` that burns.
## It licks up and down all the time, swells with the wind-up, sinks while its body is dazed, ducks at
## a hit and burns low while its body is wet, and goes out where it burnt as its body dies (`FlameLeaving`) instead of flying off.

@export_group("Burning")
## How much taller and lower it licks (a share of its height), so often a second (its `phase` apart).
@export_range(0.0, 0.5, 0.01) var lick: float = 0.0
@export var lick_rate: float = 2.5
## How much larger it burns at the end of a wind-up (a share of its size).
@export var swells: float = 0.0
## How much smaller it burns as a hit lands, and for as long as its body is soaked (shares of its size).
@export_range(0.0, 1.0, 0.01) var ducks: float = 0.0
@export_range(0.0, 1.0, 0.01) var drowns: float = 0.0
@export_group("")

## How much smaller it burns while its body is dazed (a share of its size).
const SINKS: float = 0.35
## A lick is narrower as it is taller, by this share of it.
const THINS: float = 0.5
## Its body's wind-up brightens it past what a colour holds, which would turn its orange a sickly yellow:
## it takes this much less of the green and the blue of it.
const KEEPS_RED: float = 0.45
## In steps of this, too small to see.
const RED_STEP: float = 0.02
## A hit keeps it down for this long (s); how fast it goes down and comes up again (shares of all of it a
## second).
const DUCKED_FOR: float = 0.12
const GOES_DOWN: float = 9.0
const COMES_UP: float = 2.5

## The wind-up it last showed its colour at.
var _red_at: float = 0.0
## How much of it is gone now to hits and water (eased), and its motion's clock then.
var _down: float = 0.0
var _down_at: float = -1.0


func moves_by_itself() -> bool:
	return true


func move_by(motion: StaffMotion) -> void:
	super.move_by(motion)
	if not visible:
		return
	# Two rates that never meet, so it does not beat like a clock.
	var turn: float = (motion.time * lick_rate - phase) * TAU
	var up: float = lick * (0.65 * sin(turn) + 0.35 * sin(turn * 2.37))
	var burns: float = (1.0 + swells * motion.charge) * (1.0 - SINKS * motion.daze) * (1.0 - _put_down(motion))
	if grows:
		burns *= grown(motion.charge)
	scale = Vector2(rest_scale.x * burns * (1.0 - THINS * up), rest_scale.y * burns * (1.0 + up))
	if motion.charge != _red_at:
		_red_at = motion.charge
		var cool: float = 1.0 - snappedf(KEEPS_RED * _red_at, RED_STEP)
		if self_modulate.g != cool:
			self_modulate = Color(1.0, cool, cool)


## How much of it hits and water take, eased.
func _put_down(motion: StaffMotion) -> float:
	if ducks == 0.0 and drowns == 0.0:
		return 0.0
	var delta: float = maxf(motion.time - _down_at, 0.0) if _down_at >= 0.0 else 0.0
	_down_at = motion.time
	var goal: float = maxf(ducks if motion.since_hit() < DUCKED_FOR else 0.0, drowns if motion.wet else 0.0)
	_down = move_toward(_down, goal, (GOES_DOWN if goal > _down else COMES_UP) * delta)
	return _down


func depart() -> PartLeaving:
	return FlameLeaving.of(self)
