extends AIBehaviour
## Put out a light (docs/milestones/wizards-castle.md, "The candles"; the Feather Duster): a staff its data keeps for it
## (`StaffUses.PUT_OUT`), whose cast carries an element that takes the light from something lit in its room
## (`PropBase.put_out_by`: void, frost or water on a hall candle), is taken to the nearest such light and cast there. It
## walks there whatever the wizards do, above a fight: they guard the light or hunt it. With none lit it wants nothing, so
## a staff that may also `fight` does.
##
## Which prop that is, and by what it goes out, is the props' data: nothing here names one.
##
## Its pick is the staff, its memo the light's actor id (-1: none), found again at each decision as others light and put
## out too.

## Its want beside a light, and as it walks there: both above a ready shot.
const CAST: float = 1.4
const WALK: float = 1.3
## The share of its cast's reach it goes within, so the light is well inside it.
const SURE: float = 0.6


func name() -> String:
	return "put out"


func use() -> StringName:
	return StaffUses.PUT_OUT


func want(brain: AIBrain) -> float:
	brain.picks[index] = _staff(brain)
	brain.memo[index] = -1.0
	if brain.picks[index] < 0:
		return 0.0
	var sense: CastSense = brain.senses[brain.picks[index]]
	var light: Actor = RoomLights.nearest(brain.actor, sense.elements)
	if light == null:
		return 0.0
	brain.memo[index] = float(light.id)
	return CAST if _is_near(brain, sense, light) else WALK


func act(brain: AIBrain) -> void:
	var at: int = brain.picks[index]
	var light: Actor = brain.actor.actors.node_of(int(brain.memo[index])) as Actor if brain.memo[index] >= 0.0 else null
	if at < 0 or light == null:
		return
	var sense: CastSense = brain.senses[at]
	if _is_near(brain, sense, light):
		if brain.ready[at] != 0 and brain.holding[at] == 0:
			brain.plan_staff = at
			brain.plan_spot = light.place()
		return
	brain.plan_move = AIBrain.Move.POINT
	brain.plan_point = light.place() + light.place().direction_to(brain.actor.place()) * _within(sense)


## The staff its data keeps for this, ready or not (it walks on while it waits), -1 for none.
func _staff(brain: AIBrain) -> int:
	for at in brain.staff_count:
		var sense: CastSense = brain.senses[at]
		if brain.uses[at] & use_bit != 0 and sense != null and not sense.elements.is_empty() and _within(sense) > 0.0:
			return at
	return -1


static func _within(sense: CastSense) -> float:
	return (sense.reach if sense.reach > 0.0 else sense.close_reach) * SURE


static func _is_near(brain: AIBrain, sense: CastSense, light: Actor) -> bool:
	var within: float = _within(sense) + AIBrain.CLOSE_ENOUGH
	return brain.actor.place().distance_squared_to(light.place()) <= within * within
