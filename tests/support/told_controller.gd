extends ActorController
## A driver that presses what it is told, and winds up and stands through a phase change as an AI does. For filming a body whose AI is off.
var winds: float = 0.0
var winds_for: float = 0.0
var staff: int = -1
var stands: float = 0.0

func press(body: Actor, at: int, way: Vector2) -> void:
	staff = at
	winds_for = maxf((body.caster.staff_of(at) as StaffBase).wind_up, 0.05)
	winds = winds_for
	body.intent.aim = way

func think(body: Actor, delta: float) -> void:
	winds = maxf(winds - delta, 0.0)
	stands = maxf(stands - delta, 0.0)
	body.intent.pressed_bits = 1 << staff if staff >= 0 else 0
	body.intent.held_bits = body.intent.pressed_bits
	staff = -1

func is_telegraphing() -> bool:
	return winds > 0.0

func telegraph_progress() -> float:
	return 1.0 - winds / winds_for if winds > 0.0 else 0.0

func is_transitioning() -> bool:
	return stands > 0.0

func phase_started(_body: Actor, phase: EnemyPhase) -> void:
	stands = phase.transition
