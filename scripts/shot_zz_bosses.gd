extends "res://tests/screenshots/shot_flyers.gd"
## Scratch: one boss in its own place: at rest, winding up, mid-fight.
const Told := preload("res://tests/support/told_controller.gd")
const ROOM := {"spade": "res://content/rooms/graveyard/grave_open/grave_open.tres", "fishing_rod": "res://content/rooms/shore/shore_trial/shore_trial.tres", "last_mourner": "res://content/rooms/graveyard/grave_open/grave_open.tres"}
const HAND := {"spade": 3, "fishing_rod": 0, "last_mourner": 0}

func take() -> void:
	var id: String = OS.get_environment("BOSS")
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	if not await _start(load(ROOM[id])):
		return
	_wizard.health.invincible = true
	if id == "fishing_rod":
		_wizard.set_place(Vector2(540.0, 430.0))
	await settle(30)
	var home: Vector2 = _wizard.place()
	var data: EnemyBase = load("res://content/bosses/%s/%s.tres" % [id, id])
	var way := Vector2(-118.0, 12.0) if id == "fishing_rod" else Vector2(80.0, 25.0)
	var boss: Actor = _foe(data, _wizard.place() + way)
	await settle(420)
	if id != "last_mourner":
		await wait_for(func() -> bool: return boss.seen.is_telegraphing() and boss.seen.telegraph_progress() > 0.8, 900)
		await shot("zz_%s_fight" % id)
	var told := Told.new()
	root.add_child(told)
	boss.drive(told)
	await settle(100)
	_wizard.set_place(home)
	boss.set_place(home + way)
	await settle(90)
	await shot("zz_%s_rest" % id)
	print("AT ", on_screen(boss.global_position))
	if id == "last_mourner":
		return
	told.press(boss, HAND[id], (_wizard.place() - boss.place()).normalized())
	await wait_for(func() -> bool: return told.telegraph_progress() > 0.7, 200)
	await shot("zz_%s_windup" % id)
	for i in 1:
		await settle(5)
		await shot("zz_%s_strike_%d" % [id, i])
