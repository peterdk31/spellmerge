extends ActorController
## A driver that presses what it is told, and winds up and stands through a phase change as an AI does. For filming a body whose AI is off.
var winds: float = 0.0
var winds_for: float = 0.0
var staff: int = -1
var stands: float = 0.0
## The hand whose cast winds up (-1: none), and whether it has begun to.
var _hand: int = -1
var _begun: bool = false

func press(body: Actor, at: int, way: Vector2) -> void:
	staff = at
	_hand = at
	_begun = false
	winds_for = maxf((body.caster.staff_of(at) as StaffBase).wind_up, 0.05)
	winds = winds_for
	body.intent.aim = way

func think(body: Actor, delta: float) -> void:
	winds = maxf(winds - delta, 0.0)
	_follow(body)
	stands = maxf(stands - delta, 0.0)
	body.intent.pressed_bits = 1 << staff if staff >= 0 else 0
	body.intent.held_bits = body.intent.pressed_bits
	staff = -1

## The wind-up is the cast's own, its cards' and its staff's (as `AIBrain.telegraph_progress` reads it), so what is
## filmed strikes as its cast leaves.
func _follow(body: Actor) -> void:
	if _hand < 0:
		return
	if body.caster.is_winding(_hand):
		winds = body.caster.wind_left(_hand)
		winds_for = maxf(winds_for, winds)
		_begun = true
	elif _begun:
		winds = 0.0
		_hand = -1

func is_telegraphing() -> bool:
	return winds > 0.0

func telegraph_staff() -> int:
	return maxi(_hand, 0)

func telegraph_progress() -> float:
	return 1.0 - winds / winds_for if winds > 0.0 else 0.0

func is_transitioning() -> bool:
	return stands > 0.0

func phase_started(_body: Actor, phase: EnemyPhase) -> void:
	stands = phase.transition
