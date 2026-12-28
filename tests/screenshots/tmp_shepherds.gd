extends "res://tests/support/screenshot.gd"
const RIME: EnemyBase = preload("res://content/enemies/rime_crook/rime_crook.tres")
const PALM: EnemyBase = preload("res://content/enemies/palm_crook/palm_crook.tres")
const LAMP: EnemyBase = preload("res://content/enemies/grave_lantern/grave_lantern.tres")
const LOOKS: Array[PackedScene] = [preload("res://content/enemies/shepherd_a/shepherd_a.tscn"), preload("res://content/enemies/shepherd_b/shepherd_b.tscn"), preload("res://content/enemies/shepherd_c/shepherd_c.tscn")]
const BIOME: StringName = &"gardens"
var _flow: Node = null

func _init() -> void:
	pin_room = false

func take() -> void:
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	var wizard: Actor = await _start()
	if wizard == null:
		return
	var home: Vector2 = wizard.global_position + Vector2(230.0, 12.0)
	var datas: Array[EnemyBase] = []
	for scene in LOOKS:
		var d := RIME.duplicate() as EnemyBase
		d.scene = scene
		d.elite_staff = null
		d.staffs = [RIME.elite_staff] as Array[StaffCards]
		datas.append(d)
	datas.append_array([RIME, PALM, LAMP] as Array[EnemyBase])
	var all: Array[Actor] = []
	for i in datas.size():
		all.append(_foe(datas[i], home + Vector2(-116.0 + 46.0 * float(i) + (46.0 if i > 2 else 0.0), 0.0), true))
	Actor.set_place_of(wizard, home + Vector2(22.0, 0.0))
	await settle(120)
	var img: Image = await grab()
	save(img, "sh_room")
	save(crop_round(img, on_screen(home + Vector2(20.0, -16.0)), Vector2i(168, 44)), "sh_row_1x")
	save_crop(img, on_screen(home + Vector2(20.0, -16.0)), "sh_row", Vector2i(168, 44), 3)
	for body in all:
		body.queue_free()
	await settle(30)
	Actor.set_place_of(wizard, home)
	wizard.health.protect(100000.0)
	for n in 3:
		var at: Vector2 = home + Vector2(-90.0, 0.0)
		var body: Actor = _foe(datas[n], at)
		body.mover.speed = 0.0
		var frames: Array[Image] = [crop_round(await grab(), on_screen(at + Vector2(0, -22)), Vector2i(36, 36))]
		if not await wait_for(func() -> bool: return body.seen.is_telegraphing(), 900):
			fail("no wind-up")
			return
		for share: float in [0.3, 0.6, 0.95]:
			await wait_for(func() -> bool: return not body.seen.is_telegraphing() or body.seen.telegraph_progress() >= share, 200)
			frames.append(crop_round(await grab(), on_screen(at + Vector2(0, -22)), Vector2i(36, 36)))
		await wait_for(func() -> bool: return not body.seen.is_telegraphing(), 90)
		for k in 3:
			await settle(3)
			frames.append(crop_round(await grab(), on_screen(at + Vector2(0, -22)), Vector2i(36, 36)))
		var size: Vector2i = frames[0].get_size()
		var sheet := Image.create_empty((size.x + 2) * frames.size(), size.y, false, frames[0].get_format())
		for i in frames.size():
			sheet.blit_rect(frames[i], Rect2i(Vector2i.ZERO, size), Vector2i((size.x + 2) * i, 0))
		sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
		save(sheet, "sh_wind_%d" % n)
		body.queue_free()
		await settle(200)

func _start() -> Actor:
	for item: Resource in root.get_node("Registry").call("get_all", &"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != BIOME or not room.hosts(&"fight"):
			continue
		_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
		if not _flow.call("start_run", 0):
			break
		await settle(90)
		var wizard := _flow.call("get_wizard", 0) as Actor
		await settle(200)
		return wizard
	fail("no room")
	return null

func _foe(data: EnemyBase, at: Vector2, idle: bool = false) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	if idle:
		body.get_node(^"AIController").free()
	root.add_child(body)
	body.set_place(at)
	return body
