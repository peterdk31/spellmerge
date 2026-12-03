extends "res://tests/support/empty_stage.gd"
## The Runekeeper (hub awakening HA2, content/props/runekeeper): on the empty stage,
##
## - `runekeeper_states`: it in each of its seven states side by side (smoulder, pulse_1, stirred,
##   pulse_2, roused, pulse_3, awake), each look played through to where it rests, its motes and
##   light showing (stand-ins of its data with no triggers, so no ring wakes its neighbours);
## - `runekeeper_wake_1`, `_2`, `_3`: the real thing, a fire pit beside it, struck three times
##   (each after the cooldown before it), a moment after each strike (its rings going out), and
##   `runekeeper_awake` when it has woken, the fire pit lit by its third pulse's fire ring.

const KEEPER: PropBase = preload("res://content/props/runekeeper/runekeeper.tres")
const FIRE_PIT: PropBase = preload("res://content/props/fire_pit/fire_pit.tres")
const CENTRE: Vector2 = SCREEN * 0.5
## Pixels between two bodies of the states' row.
const GAP: float = 40.0
## Frames after each strike before its shot (its ring on screen), and between strikes (past the
## cooldowns: 0.7 s, 1.0 s).
const RING_OUT: Array[int] = [14, 12, 8]
const BETWEEN: Array[int] = [36, 54]


func take() -> void:
	if not await open_stage():
		return
	await _states()
	await close_stage()
	if not await open_stage():
		return
	await _wake()
	await close_stage()


## Its data with every state kept and no trigger, so a body put in a state stays there and casts
## nothing.
func _still() -> PropBase:
	var data: PropBase = KEEPER.duplicate()
	var states: Array[PropState] = []
	for state in KEEPER.states.list:
		states.append(PropState.make(state.state_id))
	data.states = PropStates.make(states)
	return data


func _states() -> void:
	var data: PropBase = _still()
	var count: int = data.states.list.size()
	var left: float = CENTRE.x - GAP * float(count - 1) * 0.5
	for i in count:
		var body: Actor = PropBody.make(data)
		stand(body, Vector2(left + GAP * float(i), CENTRE.y + 30.0))
		if i > 0:
			body.state_triggers.enter(data.states.list[i].state_id)
			(body.get_node("PropLook") as PropLook)._process(5.0)
	for i in 40:
		await physics_frame
		await process_frame
	await snap(CENTRE, "runekeeper_states", Vector2i(int(GAP * float(count) * 0.5) + 8, 44), 3)
	for body in world.get_children():
		if body is Actor and body != wizard:
			body.queue_free()
	await process_frame


func _wake() -> void:
	var keeper: Actor = PropBody.make(KEEPER)
	stand(keeper, CENTRE + Vector2(0.0, 30.0))
	stand(PropBody.make(FIRE_PIT), CENTRE + Vector2(64.0, 34.0))
	var combat: Node = root.get_node("Combat")
	for hit in 3:
		combat.call("hit", -1, keeper, 1.0)
		for i in RING_OUT[hit]:
			await physics_frame
			await process_frame
		await snap(CENTRE + Vector2(20.0, 4.0), "runekeeper_wake_%d" % (hit + 1), Vector2i(100, 56), 3)
		if hit < 2:
			for i in BETWEEN[hit]:
				await physics_frame
	for i in 90:
		await physics_frame
		await process_frame
	await snap(CENTRE + Vector2(20.0, 4.0), "runekeeper_awake", Vector2i(100, 56), 3)
