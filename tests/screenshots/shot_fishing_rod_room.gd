extends "res://tests/support/screenshot.gd"
## The Fishing Rod in its own room, by its trial run: `fishing_rod_room` (how it comes in, and how it goes, from
## left to right), `fishing_rod_asleep`, `fishing_rod_fight`.

var _flow: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat", "Projectiles"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_flow.set("run_id_to_play", &"rod_trial")
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 900):
		fail("its trial did not start")
		return
	_wizard = _flow.call("get_wizard", 0) as Actor
	_wizard.health.invincible = true
	await settle(180)
	var rod: Actor = _flow.get("entrances").bodies[0] as Actor
	var at: Vector2 = rod.global_position
	await shot("fishing_rod_asleep")
	_wizard.set_place(at + Vector2(-170.0, 0.0))
	var found: Array[Image] = []
	for n in 10:
		await settle(13)
		found.append(crop_round(await grab(), on_screen(at + Vector2(-60.0, -40.0)), Vector2i(190, 100)))
	await wait_for(func() -> bool: return not rod.is_spawning(), 300)
	await settle(500)
	await shot("fishing_rod_fight")
	at = rod.global_position
	_wizard.set_place(at + Vector2(-90.0, 30.0))
	rod.health.health = 0.5
	root.get_node("Combat").call("hit", _wizard.id, rod.id, 5.0)
	for n in 10:
		found.append(crop_round(await grab(), on_screen(at + Vector2(-60.0, -40.0)), Vector2i(190, 100)))
		await settle(27)
	var cell: Vector2i = found[0].get_size() + Vector2i(2, 2)
	var sheet := Image.create_empty(cell.x * 5, cell.y * 4, false, found[0].get_format())
	for n in found.size():
		sheet.blit_rect(found[n], Rect2i(Vector2i.ZERO, found[n].get_size()), Vector2i(n % 5, n / 5) * cell)
	save(sheet, "fishing_rod_room")
