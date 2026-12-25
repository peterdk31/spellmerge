extends "res://tests/screenshots/shot_flyers.gd"
## Scratch: the Favourite in its own hall: mid-fight, at rest, winding up, each later stage; and the Last Mourner.
const Told := preload("res://tests/support/told_controller.gd")

func take() -> void:
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if OS.get_environment("WHO") == "mourner":
		await _one("graveyard/boss_mourner/boss_mourner", "last_mourner")
	else:
		await _king()

## Undrawn while it waits (only right with --fixed-fps 60; the looks are stepped by the game, not by drawn frames).
func settle(frames: int = -1) -> void:
	var n: int = settle_frames if frames < 0 else frames
	RenderingServer.render_loop_enabled = n <= 6
	for i in n:
		if i == n - 6:
			RenderingServer.render_loop_enabled = true
		await process_frame
	RenderingServer.render_loop_enabled = true

func wait_for(condition: Callable, frames: int = 120) -> bool:
	RenderingServer.render_loop_enabled = false
	var ok: bool = await super.wait_for(condition, frames)
	RenderingServer.render_loop_enabled = true
	return ok

func _clear() -> void:
	for body: Variant in _flow.get("_enemies") as Array:
		if is_instance_valid(body):
			(body as Node).queue_free()
	await settle(30)

func _one(room: String, id: String) -> void:
	if not await _start(load("res://content/rooms/%s.tres" % room)):
		return
	await _clear()
	var boss: Actor = _foe(load("res://content/bosses/%s/%s.tres" % [id, id]), _wizard.global_position + Vector2(95.0, 85.0))
	boss.drive(Told.new())
	await settle(180)
	boss.set_place(_wizard.place() + Vector2(95.0, 85.0))
	await settle(90)
	await shot("king_mourner")

func _king() -> void:
	if not await _start(load("res://content/rooms/castle/wizards_room/wizards_room.tres")):
		return
	await _clear()
	_wizard.set_place(_wizard.global_position + Vector2(60.0, 60.0))
	await settle(60)
	var data: EnemyBase = load("res://content/bosses/favourite/favourite.tres")
	var boss: Actor = _foe(data, _wizard.global_position + Vector2(95.0, 85.0))
	await settle(120)
	await wait_for(func() -> bool: return boss.seen.is_telegraphing() and boss.seen.telegraph_progress() > 0.8, 900)
	await settle(14)
	await shot("king_1_fight")
	var told := Told.new()
	root.add_child(told)
	boss.drive(told)
	await settle(200)
	boss.set_place(_wizard.place() + Vector2(95.0, 85.0))
	await settle(90)
	await shot("king_0_rest")
	told.press(boss, 1, (_wizard.place() - boss.place()).normalized())
	await wait_for(func() -> bool: return told.telegraph_progress() > 0.75, 200)
	await shot("king_2_windup")
	await settle(150)
	for i in 2:
		boss.set_place(_wizard.place() + Vector2(95.0, 85.0))
		boss.health.health = boss.health.max_health * data.phases[i].health_below - 1.0
		await wait_for(func() -> bool: return boss.phases.current == i, 300)
		if i == 1:
			for n in 4:
				await settle([90, 45, 45, 60][n])
				await shot("king_4_undoing_%d" % n)
		await settle(180)
		boss.set_place(_wizard.place() + Vector2(95.0, 85.0))
		await settle(90)
		await shot("king_%s" % ["3_minds", "5_undone"][i])
	boss.health.health = 1.0
	root.get_node("Combat").call("daze", boss.id, 2.0)
	await settle(30)
	await shot("king_6_dazed")
	await wait_for(func() -> bool: return not boss.phases.is_transitioning() if boss.phases.has_method("is_transitioning") else true, 300)
	print("hit ", root.get_node("Combat").call("hit", 0, boss, 1.0e6, Vector2.RIGHT))
	for n in 4:
		await settle([25, 40, 60, 120][n])
		await shot("king_7_dropped_%d" % n)
