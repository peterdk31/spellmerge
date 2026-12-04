extends AIBehaviour
## Keep by its ward (`AIBrain.ward`, a soul's holder; its profile's `leash`): past its leash it walks
## back, keener than any fight (FAR); a target it could reach from nowhere within its leash (farther
## from its ward than the leash and its reach together) is no reason to leave its spot, so it goes back
## to it, keener than walking in or closing in (OUT_OF_REACH); with nothing else to do it walks to its
## spot by its ward (`AIBrain.ward_spot`), keener than a chase (NEAR). Its walk going out past the leash
## and its moves ending there are the brain's to stop (`AIBrain._keep_leash`, `within_leash`). Only a
## brain with a ward.

## Its want past its leash (above a ready fight's, about 0.8-1.15, and an urgent dodge's), with its
## target out of reach (above keeping range's 0.25 and closing in's 0.35-0.75, under a ready fight's),
## and away from its spot with nothing keener (above a chase's 0.1, under keeping range's 0.25).
const FAR: float = 1.5
const OUT_OF_REACH: float = 0.78
const NEAR: float = 0.15
## Within this many pixels of its spot it is there.
const SETTLE: float = 6.0


func name() -> String:
	return "keep by"


func want(brain: AIBrain) -> float:
	var by: Node2D = brain.ward_body()
	if by == null:
		return 0.0
	var feet: Vector2 = Actor.place_of(by)
	var leash: float = brain.profile.leash
	if brain.actor.place().distance_squared_to(feet) > leash * leash:
		return FAR
	if brain.actor.place().distance_squared_to(feet + brain.ward_spot) <= SETTLE * SETTLE:
		return 0.0
	if brain.target != null and Actor.place_of(brain.target).distance_to(feet) > leash + _reach(brain):
		return OUT_OF_REACH
	return NEAR


## How far its staffs reach a foe: its range band's far edge, or its strike's (a move that hurts).
static func _reach(brain: AIBrain) -> float:
	var reach: float = brain.band_max
	if brain.strike_staff >= 0 and brain.senses[brain.strike_staff] != null:
		reach = maxf(reach, AIBrain.strike_far(brain.senses[brain.strike_staff]))
	return reach


func act(brain: AIBrain) -> void:
	var by: Node2D = brain.ward_body()
	if by == null:
		return
	var spot: Vector2 = Actor.place_of(by) + brain.ward_spot
	var from: Vector2 = brain.actor.place()
	if brain.actor.projectiles != null and not AISight.walk_clear(brain.actor.projectiles, from, spot):
		brain.plan_move = AIBrain.Move.WAY
		brain.plan_way = AISight.detour(brain.actor.projectiles, from, spot, AIBrain.DETOUR_PROBE)
		return
	brain.plan_move = AIBrain.Move.POINT
	brain.plan_point = spot
