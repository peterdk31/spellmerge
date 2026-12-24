extends "res://tests/support/screenshot.gd"
## The Fishing Rod in its own room, by its trial run: `fishing_rod_room` (how it comes in, and how it goes, from
## left to right), `fishing_rod_asleep`, `fishing_rod_fight`, `fishing_rod_splash` (a hook that misses, into the sea).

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
		found.append(crop_round(await grab(), on_screen(at + Vector2(-60.0, -62.0)), Vector2i(190, 128)))
	await wait_for(func() -> bool: return not rod.is_spawning(), 300)
	await settle(500)
	await shot("fishing_rod_fight")
	await _splash(rod)
	at = rod.global_position
	_wizard.set_place(at + Vector2(-90.0, 30.0))
	rod.health.health = 0.5
	root.get_node("Combat").call("hit", _wizard.id, rod.id, 5.0)
	for n in 10:
		found.append(crop_round(await grab(), on_screen(at + Vector2(-60.0, -62.0)), Vector2i(190, 128)))
		await settle(27)
	var cell: Vector2i = found[0].get_size() + Vector2i(2, 2)
	var sheet := Image.create_empty(cell.x * 5, cell.y * 4, false, found[0].get_format())
	for n in found.size():
		sheet.blit_rect(found[n], Rect2i(Vector2i.ZERO, found[n].get_size()), Vector2i(n % 5, n / 5) * cell)
	save(sheet, "fishing_rod_room")


## Its hook cast at a wizard who stands at the sea and steps aside: where it comes down, and on its way back.
func _splash(rod: Actor) -> void:
	var sea := Vector2(rod.global_position.x - 330.0, rod.global_position.y)
	var winds: Callable = func() -> bool:
		if not rod.caster.is_winding(0):
			rod.set_place(sea + Vector2(150.0, 0.0))
			_wizard.set_place(sea)
		return rod.caster.is_winding(0) and rod.caster.wind_left(0) < 0.15
	if not await wait_for(winds, 900):
		fail("it cast no hook at the sea")
		return
	_wizard.set_place(sea + Vector2(20.0, 90.0))
	await wait_for(func() -> bool: return rod.hooks.states[0] != Hooks.State.NONE, 60)
	var cuts: Array[Image] = []
	for n in 6:
		cuts.append(crop_round(await grab(), on_screen(sea + Vector2(20.0, -20.0)), Vector2i(190, 100)))
		await settle(5)
	var size: Vector2i = cuts[0].get_size()
	var strip := Image.create_empty((size.x + 2) * 3, (size.y + 2) * 2, false, cuts[0].get_format())
	for n in cuts.size():
		strip.blit_rect(cuts[n], Rect2i(Vector2i.ZERO, size), Vector2i(n % 3, n / 3) * (size + Vector2i(2, 2)))
	save(strip, "fishing_rod_splash")
