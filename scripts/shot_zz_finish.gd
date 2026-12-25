extends "res://tests/screenshots/shot_flyers.gd"
## Scratch: a boss in its own hall: mid-fight, at rest, winding up, and each later stage.
const Told := preload("res://tests/support/told_controller.gd")
const HALLS: Dictionary = {
	"castaway": ["res://content/rooms/shore/boss_castaway/boss_castaway.tres", "res://content/bosses/castaway/castaway.tres"],
	"bound_three": ["res://content/rooms/crypt/crypt_lair/crypt_lair.tres", "res://content/bosses/bound_three/bound_three.tres"],
	"last_mourner": ["res://content/rooms/graveyard/boss_mourner/boss_mourner.tres", "res://content/bosses/last_mourner/last_mourner.tres"],
	"rake": ["res://content/rooms/shore/boss_castaway/boss_castaway.tres", "res://content/bosses/rake/rake.tres"],
}

func take() -> void:
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	for id: String in OS.get_environment("BOSSES").split(","):
		if id == "pieces":
			await _pieces()
		else:
			await _film(id)

func _film(id: String) -> void:
	if not await _start(load(HALLS[id][0])):
		return
	var home: Vector2 = _wizard.place()
	if id == "castaway" or id == "rake":
		home = Vector2(600.0, 330.0)
		_wizard.set_place(home)
	await settle(60)
	var data: EnemyBase = load(HALLS[id][1])
	var at: Vector2 = home + Vector2(100.0, 25.0)
	var boss: Actor = _foe(data, at)
	boss.health.max_health = 1.0e6
	boss.health.health = 1.0e6
	await settle(150)
	var still: bool = id == "last_mourner" or id == "rake"
	if not still:
		await wait_for(func() -> bool: return boss.seen.is_telegraphing() and boss.seen.telegraph_progress() > 0.8, 900)
		await settle(14)
		await _snap(boss, id + "_fight")
	var told := Told.new()
	root.add_child(told)
	boss.drive(told)
	await settle(200)
	_wizard.set_place(home)
	boss.set_place(at)
	await settle(90)
	await _snap(boss, id + "_rest")
	if still:
		return
	told.press(boss, 0, (_wizard.place() - boss.place()).normalized())
	await wait_for(func() -> bool: return told.telegraph_progress() > 0.5, 200)
	await _snap(boss, id + "_windup")
	await settle(150)
	for phase in data.phases.size():
		boss.set_place(at)
		boss.health.health = boss.health.max_health * (data.phases[phase].health_below - 0.01)
		await wait_for(func() -> bool: return not is_instance_valid(boss) or boss.phases.current == phase, 300)
		await settle(110)
		await _snap(boss, "%s_stage%d_a" % [id, phase + 2])
		await settle(70)
		await _snap(boss, "%s_stage%d" % [id, phase + 2])


# Drawing is off while it only waits (the runs are --fixed-fps, so game time is the same), and on for a shot's last frames.
func settle(frames: int = 3) -> void:
	if frames > 10:
		RenderingServer.render_loop_enabled = false
		await super(frames - 6)
		RenderingServer.render_loop_enabled = true
		await super(6)
	else:
		await super(frames)


func wait_for(done: Callable, frames: int = 600) -> bool:
	RenderingServer.render_loop_enabled = false
	var met: bool = await super(done, frames)
	RenderingServer.render_loop_enabled = true
	await super.settle(3)
	return met


func _snap(boss: Actor, shot_name: String) -> void:
	await settle()
	var image: Image = await grab()
	save(image, shot_name)
	if is_instance_valid(boss):
		save(crop_round(image, on_screen(boss.place() + Vector2(0.0, -62.0)), Vector2i(75, 80)), "near_" + shot_name)


func _pieces() -> void:
	if not await _start(load(HALLS["bound_three"][0])):
		return
	var bodies: Array[Actor] = []
	var names: Array[String] = ["flare_staff", "cairn_staff", "rime_staff"]
	for i in 3:
		bodies.append(_foe(load("res://content/bosses/bound_three/%s/%s.tres" % [names[i], names[i]]), _wizard.place() + Vector2(60.0 + 50.0 * i, 20.0)))
		var told := Told.new()
		root.add_child(told)
		bodies[i].drive(told)
	await settle(150)
	for i in 3:
		bodies[i].set_place(_wizard.place() + Vector2(60.0 + 50.0 * i, 20.0))
	await settle(20)
	await _snap(bodies[1], "bound_three_apart")
