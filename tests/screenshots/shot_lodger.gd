extends "res://tests/screenshots/shot_castle_rooms.gd"
## Who lives in the castle's big teacup (docs/milestones/wizards-castle.md, "Who lives in the cup"), each in the trial of
## its own, a strip each: the cup before the fight is won, the eyes in it, the peek, out and greeting, a duck, the talk and
## the gifts of two players, and the goodbye. `-- stirrer` (dipper, match) takes that one's alone.

const LODGERS: Dictionary[StringName, StringName] = {&"stirrer": &"castle_corridor", &"match": &"castle_corridor", &"dipper": &"castle_kitchen"}
## Where two wizards stand, from its home's feet: away, and before it.
const AWAY: Array[Vector2] = [Vector2(190, 40), Vector2(220, 30)]
const BEFORE: Array[Vector2] = [Vector2(-58, 58), Vector2(44, 62)]
## The Kitchen's stands at the table's very edge: beside it there.
const BESIDE: Dictionary[StringName, Array] = {&"dipper": [[Vector2(170, -70), Vector2(200, -40)], [Vector2(-82, 2), Vector2(-54, -62)]]}

var _who: StringName = &""


func take() -> void:
	_flow = root.get_node("Flow")
	for who: StringName in LODGERS:
		if not OS.get_cmdline_user_args().is_empty() and not OS.get_cmdline_user_args().has(String(who)):
			continue
		_who = who
		_room = StringName(String(who) + "_trial")
		if not await _enter(2):
			return
		await _film()


func _is_in() -> bool:
	return _flow.get("mode") == &"run" and _flow.get("biome") != null and _flow.get("biome").map.room_templates[0] == LODGERS[_who] and _wizard(1) != null


func _film() -> void:
	var lives: CupLodger = _flow.get("lodger") as CupLodger
	if lives.id != _who or not lives.home().is_finite():
		fail("%s does not live in the cup" % _who)
		return
	_stand(lives.home(), false)
	await _wait(20)
	await _shoot("0_fight")
	_light(PackedInt32Array([]))
	# The fight comes in groups: each falls as it stands.
	var won := func() -> bool:
		for foe: Actor in _foes():
			foe.queue_free()
		return lives.is_awake()
	if not await wait_for(won, 1200):
		fail("the room was not won")
		return
	await _wait(125)
	await _shoot("1_eyes")
	await _wait(75)
	await _shoot("2_peek")
	_stand(lives.home(), true)
	await _wait(28)
	await _shoot("3_climbs")
	await _wait(62)
	await _shoot("4_greets")
	_moves().step(0.001, Vector2(-40, 20), true)
	await _wait(8)
	await _shoot("5_ducks")
	await _until(func() -> bool: return _says(_lodger().giving), 900)
	await _wait(40)
	await _shoot("6_gives")
	await _until(func() -> bool: return _says(_lodger().talk), 900)
	await _wait(40)
	await _shoot("7_talks")
	_stand(lives.home(), false)
	await _until(func() -> bool: return _says(_lodger().parting), 900)
	await _wait(30)
	await _shoot("8_goodbye")


## Up to `frames` of the game until `there` says so, none of them drawn but the last few.
func _until(there: Callable, frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	await wait_for(there, frames)
	RenderingServer.render_loop_enabled = true
	await settle(5)


func _stand(home: Vector2, near: bool) -> void:
	var places: Array = BESIDE[_who][int(near)] if BESIDE.has(_who) else (BEFORE if near else AWAY)
	for seat in places.size():
		_wizard(seat).set_place(home + (places[seat] as Vector2))


func _moves() -> RefCounted:
	return root.get_node("Feel").get("_lodgers").show_now().moves


func _lodger() -> LodgerBase:
	return _moves().get("lodger") as LodgerBase


func _says(lines: Array[String]) -> bool:
	return lines.has(_moves().get("line")) and float(_moves().get("shown")) >= 1.0


func _shoot(what: String) -> void:
	await shot("lodger_%s_%s" % [_who, what])
	# Where its home is in the picture, for whoever cuts a strip of it.
	print("AT lodger_%s_%s %s" % [_who, what, root.canvas_transform * (_flow.get("lodger") as CupLodger).home()])
