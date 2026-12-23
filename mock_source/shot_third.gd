extends "res://tests/support/screenshot.gd"
var _registry: Node
var _flow: Node
var _input: Node
var _wizards: Array[Actor] = []
var _spots: Array[Vector2] = []

func _init() -> void:
	pin_room = false
	settle_frames = 5

func take() -> void:
	_registry = root.get_node("Registry")
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	EventBus.of(root).emit_signal("enemy_telegraphs_changed", true)
	root.get_node("Feel").call("set_spell_light", true)
	for name in OS.get_cmdline_user_args():
		await call("_" + name)

func _start(room_id: String, count: int, spots: Array[Vector2], fill: StringName) -> void:
	_flow.call("stop_run")
	await settle(3)
	_wizards.clear()
	_spots = spots
	for i in count:
		_input.call("add_virtual_device", i)
	var room := (_registry.call("get_resource", &"rooms", StringName(room_id)) as RoomBase).duplicate() as RoomBase
	room.id = StringName(room_id + "_mock")
	_flow.set("run_id_to_play", PinnedRun.pin(_registry, room, &"third", fill))
	_flow.call("start_run", 0)
	await wait_for(func() -> bool: return _flow.call("get_wizard", count - 1) != null, 400)
	for i in count:
		var w := _flow.call("get_wizard", i) as Actor
		Downed.of(w).protect(3600.0)
		_wizards.append(w)
	_hold()
	await settle(5)

func _hold() -> void:
	for i in _wizards.size():
		_wizards[i].set_place(_spots[i])

func _add(id: String, at: Vector2, look: Vector2 = Vector2.LEFT) -> Actor:
	var d := _registry.call("get_resource", &"enemies", StringName(id)) as EnemyBase
	if d == null:
		d = _registry.call("get_resource", &"bosses", StringName(id)) as EnemyBase
	if d == null:
		fail("no enemy " + id)
		return null
	var body := d.scene.instantiate() as Actor
	body.data = d
	(body.get_node(^"AIController") as AIController).profile = d.profile
	_wizards[0].get_parent().add_child(body)
	body.set_place(at)
	body.health.protect(3600.0)
	body.aim = look
	_foes.append(body)
	_at.append(at)
	return body

var _foes: Array[Actor] = []
var _at: Array[Vector2] = []

func _cast(a: Actor, dir: Vector2, staff: int = 0) -> void:
	a.aim = dir.normalized()
	a.caster.set_mana(staff, a.caster.max_mana_of(staff))
	if not a.caster.cast(staff, true, true):
		print("refused ", a.data.id)

func _eyes(on: bool) -> void:
	for w in _wizards:
		var own := w.find_child("Face", true, false) as Face
		if own != null: own.lift_eyes(3900, Color.WHITE)
	for f in _foes:
		var face := f.get_node_or_null(^"Face") as Face
		if face == null: continue
		if on: face.lift_eyes(3900, face.glow)

func _run(frames: int, each: Callable = Callable()) -> void:
	for f in frames:
		_hold()
		for k in _foes.size():
			if is_instance_valid(_foes[k]): _foes[k].set_place(_at[k])
		if each.is_valid():
			each.call(f)
		await physics_frame
		await process_frame

func _frame(mid: Vector2) -> void:
	var cam: Camera2D = root.get_viewport().get_camera_2d()
	root.get_node("Feel").set_process(false)
	cam.limit_enabled = false
	cam.global_position = mid

func _clear() -> void:
	_foes.clear()
	_at.clear()

func _pack() -> void:
	_add("m_pail", Vector2(470, 190))
	_add("m_douser", Vector2(520, 262))
	_add("storm_fork", Vector2(590, 160))
	_add("bone_husk", Vector2(430, 262))
	_add("crypt_mite", Vector2(392, 150))
	_add("crypt_mite", Vector2(412, 168))
	_add("rime_crook", Vector2(530, 180))

func _dark() -> void:
	_clear()
	await _start("cellar_dark", 1, [Vector2(214, 214)] as Array[Vector2], RoomKind.FILL_NONE)
	_pack()
	_wizards[0].caster.set_staff(0, Array([&"fire", &"bolt"], TYPE_STRING_NAME, &"", null))
	await _run(150)
	await _run(46, func(i: int) -> void:
		_eyes(true)
		if i == 2: _cast(_foes[2], Vector2(-1, 0.12))
		_input.call("send_virtual_aim", 0, Vector2(1, 0.0))
		_input.call("send_virtual", 0, &"staff_1", 1.0))
	save(await grab(), "third_dark")
	_input.call("send_virtual", 0, &"staff_1", 0.0)

func _lit() -> void:
	_clear()
	await _start("cellar_lit", 1, [Vector2(290, 226)] as Array[Vector2], RoomKind.FILL_NONE)
	_pack()
	_add("m_taper", Vector2(330, 300))
	_wizards[0].caster.set_staff(0, Array([&"fire", &"bolt"], TYPE_STRING_NAME, &"", null))
	await _run(150)
	await _run(46, func(i: int) -> void:
		if i == 2: _cast(_foes[2], Vector2(-1, 0.12))
		if i == 1: _cast(_foes[1], Vector2(-1, 0.1))
		if i == 4: _cast(_foes[7], Vector2(-1, -1))
		_input.call("send_virtual_aim", 0, Vector2(1, 0.0))
		_input.call("send_virtual", 0, &"staff_1", 1.0))
	save(await grab(), "third_lit")
	_input.call("send_virtual", 0, &"staff_1", 0.0)

func _boss() -> void:
	_clear()
	await _start("cellar_boss", 2, [Vector2(206, 262), Vector2(450, 300)] as Array[Vector2], RoomKind.FILL_BOSS)
	var got: Array = []
	await wait_for(func() -> bool:
		got.clear()
		for n in root.find_children("*", "Node2D", true, false):
			if n is Actor and (n as Actor).data != null and (n as Actor).data.id == &"m_snuffer": got.append(n)
		return not got.is_empty(), 400)
	var b := got[0] as Actor
	b.health.protect(3600.0)
	_foes.append(b)
	_at.append(Vector2(336, 236))
	(b.get_node(^"Face") as Node2D).scale = Vector2(2.4, 2.4)
	(b.get_node(^"Face") as Node2D).position = Vector2(-11, 60)
	await _run(320)
	await _run(110, func(i: int) -> void:
		(b.get_node(^"Face") as Face).set(&"_blink_left", 0.0)
		_eyes(true)
		if i == 0 or i == 55: _cast(b, Vector2(-1, 0.2 if i == 0 else 0.6))
		_input.call("send_virtual_aim", 0, Vector2(1, -0.4))
		_input.call("send_virtual_aim", 1, Vector2(-1, -0.9))
		_input.call("send_virtual", 0, &"staff_1", 1.0 if i > 80 else 0.0)
		_input.call("send_virtual", 1, &"staff_1", 1.0 if i > 80 else 0.0))
	save(await grab(), "third_boss")

func _glass() -> void:
	_clear()
	await _start("glass_room", 1, [Vector2(262, 214)] as Array[Vector2], RoomKind.FILL_NONE)
	_add("storm_fork", Vector2(540, 200))
	_add("bone_scepter", Vector2(400, 230))
	_add("splinter", Vector2(430, 170))
	_add("splinter", Vector2(450, 190))
	var m := _add("m_mirror_shot", Vector2(354, 132))
	m.visible = false
	m.add_to_group(&"no_shadow")
	_wizards[0].caster.set_staff(0, Array([&"frost", &"beam"], TYPE_STRING_NAME, &"", null))
	m.caster.set_staff(0, Array([&"frost", &"beam"], TYPE_STRING_NAME, &"", null))
	for n in root.find_children("*", "Node2D", true, false):
		if n is Actor and (n as Actor).get(&"prop") != null and ((n as Actor).get(&"prop") as Resource).get(&"id") == &"m_bigmirror" and (n as Node2D).global_position.y < 200.0:
			(n as Node2D).visible = false
	var glass := Sprite2D.new()
	glass.texture = load("res://art/mock/bigmirror@2x.png")
	glass.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glass.scale = Vector2(0.5, 0.5)
	glass.position = Vector2(352, 88)
	m.get_parent().add_child(glass)
	await _run(150)
	await _run(52, func(i: int) -> void:
		if i == 6: _cast(_foes[0], Vector2(-1, 0.1))
		if i == 22: _cast(m, Vector2(1, 0.62))
		_input.call("send_virtual_aim", 0, Vector2(1, -0.95))
		_input.call("send_virtual", 0, &"staff_1", 1.0))
	save(await grab(), "third_glass")
	_input.call("send_virtual", 0, &"staff_1", 0.0)

func _compost() -> void:
	_clear()
	await _start("compost_room", 1, [Vector2(256, 214)] as Array[Vector2], RoomKind.FILL_NONE)
	_add("spitter", Vector2(540, 180))
	_add("tomb_cudgel", Vector2(470, 260))
	_add("crypt_mite", Vector2(430, 170))
	_add("crypt_mite", Vector2(450, 184))
	_add("ember_imp", Vector2(560, 240))
	_wizards[0].caster.set_staff(0, Array([&"fire", &"bolt"], TYPE_STRING_NAME, &"", null))
	await _run(150)
	await _run(50, func(i: int) -> void:
		if i == 6: _cast(_foes[4], Vector2(-1, -0.1))
		_input.call("send_virtual_aim", 0, Vector2(1, 0.1))
		_input.call("send_virtual", 0, &"staff_1", 1.0))
	save(await grab(), "third_compost")
	_input.call("send_virtual", 0, &"staff_1", 0.0)

func _arm(seat: int, list: Array) -> void:
	_wizards[seat].caster.set_staff(0, Array(list, TYPE_STRING_NAME, &"", null))

func _fire(seat: int, dir: Vector2, on: bool) -> void:
	_input.call("send_virtual_aim", seat, dir)
	_input.call("send_virtual", seat, &"staff_1", 1.0 if on else 0.0)

func _hidden(at: Vector2, list: Array) -> Actor:
	var m := _add("m_shoot", at)
	m.visible = false
	m.add_to_group(&"no_shadow")
	m.caster.set_staff(0, Array(list, TYPE_STRING_NAME, &"", null))
	return m

func _find_boss(id: StringName, at: Vector2, face_at: Vector2, size: float) -> Actor:
	var got: Array = []
	await wait_for(func() -> bool:
		got.clear()
		for n in root.find_children("*", "Node2D", true, false):
			if n is Actor and (n as Actor).data != null and (n as Actor).data.id == id: got.append(n)
		return not got.is_empty(), 400)
	var b := got[0] as Actor
	b.health.protect(3600.0)
	_foes.append(b)
	_at.append(at)
	(b.get_node(^"Face") as Node2D).scale = Vector2(size, size)
	(b.get_node(^"Face") as Node2D).position = face_at
	return b

func _beach() -> void:
	_clear()
	await _start("beach_room", 2, [Vector2(400, 292), Vector2(340, 330)] as Array[Vector2], RoomKind.FILL_NONE)
	_add("m_paddle", Vector2(590, 330))
	_add("m_rod", Vector2(640, 262))
	_add("splinter", Vector2(520, 300))
	_add("splinter", Vector2(540, 286))
	_add("m_blow", Vector2(540, 200))
	_arm(0, [&"fire", &"bolt"])
	_arm(1, [&"bolt"])
	await _run(150)
	await _run(50, func(i: int) -> void:
		if i == 49: _frame(Vector2(480, 352))
		if i == 34: _cast(_foes[0], Vector2(-1, 0.05))
		if i == 14: _cast(_foes[4], Vector2(-1, 0.6))
		_fire(0, Vector2(1, 0.0), true)
		_fire(1, Vector2(1, -0.1), true))
	save(await grab(), "third_beach")

func _jungle() -> void:
	_clear()
	await _start("jungle_room", 1, [Vector2(372, 326)] as Array[Vector2], RoomKind.FILL_NONE)
	_add("m_rain", Vector2(640, 380))
	_add("m_blow", Vector2(610, 300))
	_add("spitter", Vector2(560, 350))
	_add("crypt_mite", Vector2(450, 300))
	_add("crypt_mite", Vector2(440, 380))
	_arm(0, [&"fire", &"bolt"])
	await _run(150)
	await _run(50, func(i: int) -> void:
		if i == 49: _frame(Vector2(480, 330))
		if i == 24: _cast(_foes[0], Vector2(-1, -0.1))
		if i == 34: _cast(_foes[1], Vector2(-1, 0.2))
		_fire(0, Vector2(1, 0.0), true))
	save(await grab(), "third_jungle")

func _castaway() -> void:
	_clear()
	await _start("beach_boss", 2, [Vector2(360, 330), Vector2(610, 330)] as Array[Vector2], RoomKind.FILL_NONE)
	var b := _add("m_castaway", Vector2(480, 322))
	(b.get_node(^"Face") as Node2D).scale = Vector2(2.4, 2.4)
	(b.get_node(^"Face") as Node2D).position = Vector2(0, 40)
	_arm(0, [&"fire", &"bolt"])
	_arm(1, [&"triple", &"bolt"])
	await _run(320)
	await _run(110, func(i: int) -> void:
		if i == 109: _frame(Vector2(480, 340))
		if i == 0 or i == 55: _cast(b, Vector2(-1, 0.2 if i == 0 else 0.6))
		_fire(0, Vector2(1, -0.35), i > 80)
		_fire(1, Vector2(-1, -0.2), i > 80))
	save(await grab(), "third_castaway")

func _garden() -> void:
	_clear()
	EventBus.of(root).emit_signal("enemy_telegraphs_changed", false)
	await _start("garden_room", 1, [Vector2(362, 330)] as Array[Vector2], RoomKind.FILL_NONE)
	_add("m_rake", Vector2(596, 316))
	_add("m_can", Vector2(620, 374))
	_add("m_topiary", Vector2(668, 326))
	var a := _hidden(Vector2(446, 330), [&"fire", &"bolt"])
	var c := _hidden(Vector2(530, 372), [&"frost", &"bolt"])
	_arm(0, [&"bolt"])
	await _run(150)
	await _run(50, func(i: int) -> void:
		if i == 49: _frame(Vector2(480, 330))
		if i == 2: _cast(a, Vector2(1, 0.0))
		if i == 4: _cast(c, Vector2(-1, -0.1))
		if i == 8: _cast(_foes[1], Vector2(-1, 0.0))
		_fire(0, Vector2(1, 0.0), i > 34))
	save(await grab(), "third_garden")

func _castle() -> void:
	_clear()
	await _start("castle_room", 2, [Vector2(370, 390), Vector2(600, 400)] as Array[Vector2], RoomKind.FILL_NONE)
	var b := _add("m_fav", Vector2(480, 312))
	(b.get_node(^"Face") as Node2D).scale = Vector2(1.8, 1.8)
	(b.get_node(^"Face") as Node2D).position = Vector2(0, 66)
	_add("m_cane", Vector2(330, 280))
	_add("m_duster", Vector2(640, 290))
	_arm(0, [&"fire", &"bolt"])
	_arm(1, [&"triple", &"bolt"])
	await _run(340)
	await _run(60, func(i: int) -> void:
		if i == 59: _frame(Vector2(480, 300))
		_eyes(true)
		if i == 0 or i == 28: _cast(b, Vector2(-1, 0.4 if i == 0 else 0.8))
		_fire(0, Vector2(1, -0.7), i > 36)
		_fire(1, Vector2(-1, -0.7), i > 36))
	save(await grab(), "third_castle")
