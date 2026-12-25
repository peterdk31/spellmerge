extends "res://tests/screenshots/shot_flyers.gd"
## Scratch: the Shears in its own hall: mid-fight, at rest, winding up, split.
const Told := preload("res://tests/support/told_controller.gd")

func take() -> void:
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not await _start(load("res://content/rooms/gardens/boss_shears/boss_shears.tres")):
		return
	_wizard.set_place(_wizard.global_position + Vector2(190.0, 0.0))
	await settle(60)
	var data: EnemyBase = load("res://content/bosses/shears/shears.tres")
	var boss: Actor = _foe(data, _wizard.global_position + Vector2(95.0, 25.0))
	await settle(120)
	await wait_for(func() -> bool: return boss.seen.is_telegraphing() and boss.seen.telegraph_progress() > 0.8, 900)
	await settle(14)
	await shot("rework_fight")
	var told := Told.new()
	root.add_child(told)
	boss.drive(told)
	await settle(150)
	boss.set_place(_wizard.place() + Vector2(95.0, 35.0))
	await settle(90)
	await shot("rework_rest")
	told.press(boss, 0, (_wizard.place() - boss.place()).normalized())
	await wait_for(func() -> bool: return told.telegraph_progress() > 0.5, 200)
	await shot("rework_windup")
	await settle(150)
	boss.set_place(_wizard.place() + Vector2(95.0, 35.0))
	boss.health.health = boss.health.max_health * data.phases[0].health_below
	await wait_for(func() -> bool: return boss.phases.current == 0, 300)
	await settle(108)
	for i in 6:
		await settle(12)
		await shot("rework_split_%d" % i)
