extends "res://tests/support/screenshot.gd"
var _registry: Node
var _flow: Node
var _input: Node
var _wizards: Array[Actor] = []
var _spots: Array[Vector2] = []
const WHERE := {"rest":"","vigil":"","waking":"","ghost":"","rites":"","crowd":"","room":"","looks":"","spirits":"","beams":"","moves":"","low":"","clip":""}

func _init() -> void:
	pin_room = false
	settle_frames = 5

func take() -> void:
	AIController.hush = true
	_registry = root.get_node("Registry")
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	EventBus.of(root).emit_signal("enemy_telegraphs_changed", true)
	for name in OS.get_cmdline_user_args():
		await call("_" + name)

func _start(room_id: String, biome: StringName, count: int, spots: Array[Vector2], fill: StringName = &"boss") -> void:
	_flow.call("stop_run")
	await settle(3)
	_wizards.clear()
	_spots = spots
	for i in count:
		_input.call("add_virtual_device", i)
	var low: bool = room_id == "yard_low"
	var room: RoomBase = load("res://content/rooms/crypt/yard_low/yard_low.tres") if low else load("res://content/rooms/crypt/yard_boss/yard_boss.tres") if room_id == "yard_boss" else load("res://content/rooms/crypt/yard_room/yard_room.tres")
	room = room.duplicate()
	room.id = StringName(room_id + String(biome) + str(count))
	_flow.set("run_id_to_play", PinnedRun.pin(_registry, room, biome, fill))
	_flow.call("start_run", 0)
	await wait_for(func() -> bool: return _flow.call("get_wizard", count - 1) != null, 400)
	for i in count:
		var w := _flow.call("get_wizard", i) as Actor
		if w == null:
			print("NO WIZARD ", i)
			continue
		Downed.of(w).protect(3600.0)
		_wizards.append(w)
	_hold()
	if low: # today's camera: only the biome's bounds stop it, far past this room
		var c: Camera2D = root.get_viewport().get_camera_2d()
		c.limit_left = -2000; c.limit_top = -2000; c.limit_right = 3000; c.limit_bottom = 3000
		await settle(5)
		return
	var cam: Camera2D = root.get_viewport().get_camera_2d()
	var size := Vector2i(768, 448) if room_id == "yard_boss" else Vector2i(704, 416)
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = size.x
	cam.limit_bottom = size.y
	await settle(5)

func _hold() -> void:
	for i in _wizards.size():
		_wizards[i].set_place(_spots[i])

func _of(id: StringName) -> Array[Actor]:
	var out: Array[Actor] = []
	for n in root.find_children("*", "Node2D", true, false):
		if n is Actor and (n as Actor).data != null and (n as Actor).data.id == id and not (n as Actor).is_leaving():
			out.append(n)
	return out

func _boss(id: StringName, at: Vector2) -> Actor:
	var got: Array = []
	await wait_for(func() -> bool: got.assign(_of(id)); return not got.is_empty(), 400)
	if got.is_empty():
		fail("no boss " + id)
		return null
	var b: Actor = got[0]
	b.set_place(at)
	b.health.protect(3600.0)
	return b

func _add(path: String, at: Vector2) -> Actor:
	var d := _registry.call("get_resource", &"enemies", StringName(path)) as EnemyBase
	var body := d.scene.instantiate() as Actor
	body.data = d
	(body.get_node(^"AIController") as AIController).profile = d.profile
	_wizards[0].get_parent().add_child(body)
	body.set_place(at)
	return body

func _cast(a: Actor, staff: int, dir: Vector2) -> void:
	a.aim = dir.normalized()
	a.caster.set_mana(staff, a.caster.max_mana_of(staff))
	if not a.caster.cast(staff, true, true):
		print("cast refused ", a.data.id, " ", staff, " has ", a.caster.has_staff(staff), " winding ", a.caster.is_winding(staff), " cards ", a.caster.cards_of(staff), " cd ", a.spells.cooldown_left(a.caster.number, staff), " may ", a.caster.may_cast(staff))

func _run(frames: int, each: Callable = Callable()) -> void:
	for f in frames:
		_hold()
		if each.is_valid():
			each.call(f)
		await physics_frame
		await process_frame

func _count() -> int:
	var p: Node = root.get_node("Projectiles")
	var seen: Dictionary = {}
	for i in 1000:
		if p.is_alive(i):
			var key := "v%.0f r%.1f" % [p.get_velocity_of(i).length(), (p.get(&"_radius") as PackedFloat32Array)[i]]
			seen[key] = int(seen.get(key, 0)) + 1
	print(seen)
	return int(p.call("get_count"))


const MID := Vector2(384, 262)

func _tombs(share: Dictionary) -> void:
	# index -> share of its health to take (1: gone)
	var got: Array[Actor] = []
	for n in root.find_children("*", "Node2D", true, false):
		if n is Actor and (n as Actor).get(&"prop") != null and String(((n as Actor).get(&"prop") as Resource).get(&"id")).begins_with("tombstone"):
			got.append(n)
	got.sort_custom(func(a: Actor, b: Actor) -> bool: return a.global_position.y * 1000 + a.global_position.x < b.global_position.y * 1000 + b.global_position.x)
	print("tombs ", got.size())
	for k: int in share:
		if k < got.size():
			root.get_node("Combat").call("hit", -1, got[k], got[k].health.max_health * float(share[k]))

func _clean() -> void:
	for n in root.find_children("D*", "Sprite2D", true, false):
		if Vector2(n.position) in [Vector2(384, 142)]:
			n.visible = false
	# the title over a boss as it arrives is not in the picture
	await _run(300)

func _rest() -> void:
	await _start("yard_boss", &"yard", 1, [Vector2(384, 400)] as Array[Vector2])
	await _boss(&"mourner_veil", MID)
	await _clean()
	save(await grab(), "arena_rest")
	var cam: Camera2D = root.get_viewport().get_camera_2d()
	root.get_node("Feel").set_process(false)
	cam.limit_enabled = false
	cam.zoom *= 0.8
	cam.global_position = Vector2(384, 212)
	await settle(3)
	save(await grab(), "arena_wide")
	root.get_node("Feel").set_process(true)

func _vigil() -> void:
	await _start("yard_boss", &"yard", 1, [Vector2(262, 372)] as Array[Vector2])
	var b := await _boss(&"mourner_veil", MID)
	await _clean()
	var way := Vector2(-1, 0.12).normalized()
	var f := func(i: int) -> void:
		b.set_place(MID)
		b.aim = way
		if i == 0: _cast(b, 0, way)
		if i > 50 and not b.caster.is_winding(1) and b.spells.cooldown_left(b.caster.number, 1) <= 0.0: _cast(b, 1, way)
	await _go(0, 24, f)
	var marks: Array[Line2D] = []
	for side: float in [-14.0, 14.0]:
		var l := Line2D.new()
		var from: Vector2 = MID + Vector2(0, -34) - way * 34.0 + way.orthogonal() * side
		l.points = PackedVector2Array([from, from - way * 160.0])
		l.width = 1.0
		l.default_color = Color(1, 1, 1, 0.6)
		b.get_parent().add_child(l)
		marks.append(l)
	save(await grab(), "vigil_warning")
	for l in marks: l.queue_free()
	await _go(24, 300, f)
	save(await grab(), "vigil")
	print("shots ", _count())

func _go(from: int, to: int, f: Callable) -> void:
	for i in range(from, to):
		await _run(1, func(_x: int) -> void: f.call(i))

var _staffs: Array[Actor] = []
var _posts: Array[Vector2] = [Vector2(190, 228), Vector2(590, 198), Vector2(200, 394)]
func _wake() -> void:
	_staffs.clear()
	for n in root.find_children("D*", "Sprite2D", true, false):
		if Vector2(n.position) in [Vector2(190, 206), Vector2(590, 176), Vector2(200, 372)]:
			n.visible = false
	_staffs.append(_add("fallen_fire", Vector2(190, 228)))
	_staffs.append(_add("fallen_frost", Vector2(590, 198)))
	_staffs.append(_add("fallen_arc", Vector2(200, 394)))

func _waking_step(b: Actor) -> Callable:
	var way := Vector2(-1, 0.45).normalized()
	return func(i: int) -> void:
		b.set_place(MID)
		b.aim = way
		if i == 0: _cast(b, 0, way)
		if i > 40 and not b.caster.is_winding(1) and b.spells.cooldown_left(b.caster.number, 1) <= 0.0: _cast(b, 1, way)
		for k in _staffs.size():
			_staffs[k].set_place(_posts[k])
			if i % 150 == 20 + k * 40: _cast(_staffs[k], 0, Vector2.from_angle(0.4 * k + 0.35 * floorf(i / 150.0)))

func _waking() -> void:
	await _start("yard_boss", &"yard_waking", 1, [Vector2(300, 396)] as Array[Vector2])
	var b := await _boss(&"mourner_waking", MID)
	await _clean()
	_tombs({1: 1.0, 4: 0.5, 7: 0.8, 9: 0.4, 5: 1.0})
	_wake()
	await _go(0, 330, _waking_step(b))
	save(await grab(), "waking")
	print("shots ", _count())

func _ghost() -> void:
	await _start("yard_boss", &"yard_waking", 1, [Vector2(330, 380)] as Array[Vector2])
	var b := await _boss(&"mourner_waking", MID)
	await _clean()
	_tombs({1: 1.0, 4: 0.5, 7: 0.8, 9: 0.4, 5: 1.0})
	_wake()
	(b.get_node(^"Sprite") as Sprite2D).self_modulate = Color(0.6, 1.2, 1.4, 0.42)
	var tints: Array[Color] = [Color(1, 0.635, 0.235), Color(0.45, 0.9, 1), Color(0.75, 0.95, 0.3)]
	var world: Node = b.get_parent()
	for k in 3:
		for pass_ in 2:
			var line := Line2D.new()
			var from: Vector2 = _staffs[k].global_position + Vector2(0, -32)
			var to: Vector2 = MID + Vector2(0, -62)
			for n in 25:
				var t: float = n / 24.0
				line.add_point(from.lerp(to, t) + Vector2(0, -26.0 * sin(PI * t)))
			line.width = 5.0 if pass_ == 0 else 1.5
			line.default_color = Color(tints[k], 0.22 if pass_ == 0 else 0.85)
			line.z_index = 1
			var mat := CanvasItemMaterial.new()
			mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			line.material = mat
			world.add_child(line)
		var glow := Sprite2D.new()
		glow.texture = load("res://gameplay/ai/soul_glow.tres")
		glow.material = load("res://gameplay/ai/soul_glow_blend.tres")
		glow.modulate = Color(tints[k], 0.7)
		glow.scale = Vector2(1.6, 1.6)
		glow.global_position = _staffs[k].global_position + Vector2(0, -28)
		world.add_child(glow)
	await _go(0, 250, func(i: int) -> void:
		b.set_place(MID)
		for k in 3:
			_staffs[k].set_place(_posts[k])
			if i % 120 == 10 + k * 40: _cast(_staffs[k], 0, Vector2.from_angle(0.4 * k + 0.4 * floorf(i / 120.0))))
	save(await grab(), "ghost")
	print("shots ", _count())

func _rites_step(b: Actor) -> Callable:
	return func(i: int) -> void:
		b.set_place(MID)
		for k in _staffs.size():
			if not is_instance_valid(_staffs[k]):
				continue
			var a: float = TAU * k / _staffs.size() + i / 60.0 * 0.35
			_staffs[k].set_place(MID + Vector2(0, -22) + Vector2(cos(a), sin(a)) * 92.0)
			_staffs[k].aim = Vector2.from_angle(a)
			if (i + (k % 2) * 54) % 108 == 0: _cast(_staffs[k], 0, Vector2.from_angle(a))

func _rites() -> void:
	await _start("yard_boss", &"yard_rites", 1, [Vector2(196, 330)] as Array[Vector2])
	var b := await _boss(&"mourner_rites", MID)
	await _clean()
	_tombs({1: 1.0, 0: 1.0, 2: 1.0, 3: 0.5, 7: 0.8, 9: 1.0, 5: 1.0, 6: 1.0, 8: 1.0, 11: 0.8})
	for n in root.find_children("D*", "Sprite2D", true, false):
		if Vector2(n.position) in [Vector2(190, 206), Vector2(590, 176), Vector2(272, 232), Vector2(502, 238), Vector2(200, 372), Vector2(566, 378), Vector2(436, 176), Vector2(350, 318), Vector2(304, 176)]:
			n.visible = false
	for width: float in [7.0, 2.0]:
		var ring := Line2D.new()
		for n in 65:
			ring.add_point(MID + Vector2(0, -26) + Vector2.from_angle(TAU * n / 64.0) * 92.0)
		ring.width = width
		ring.default_color = Color(0.45, 0.9, 1, 0.14 if width > 3.0 else 0.5)
		b.get_parent().add_child(ring)
	_staffs.clear()
	for k in 8:
		_staffs.append(_add(["fallen_fire", "fallen_frost", "fallen_arc"][k % 3], MID + Vector2.from_angle(TAU * k / 8.0) * 92.0))
		_staffs[k].caster.set_staff(0, Array([&"plus_two", &"bigger", &"slow", &"bolt"], TYPE_STRING_NAME, &"", null))
	await _go(0, 420, _rites_step(b))
	save(await grab(), "rites")
	print("shots ", _count())

func _crowd() -> void:
	await _start("yard_boss", &"yard_waking", 4, [Vector2(300, 396), Vector2(130, 270), Vector2(640, 280), Vector2(470, 404)] as Array[Vector2])
	var b := await _boss(&"mourner_waking", MID)
	await _clean()
	_tombs({1: 1.0, 4: 0.5, 7: 0.8, 9: 0.4, 5: 1.0})
	_wake()
	for k in _staffs: k.health.protect(3600.0)
	var w := _waking_step(b)
	var builds: Array = [[&"triple", &"fire", &"bolt", &"bolt", &"bolt"], [&"homing", &"plus_two", &"wisps"], [&"lightning", &"beam"], [&"plus_two", &"frost", &"bolt"]]
	for i in _wizards.size():
		_wizards[i].caster.set_staff(0, Array(builds[i], TYPE_STRING_NAME, &"", null))
	await _go(0, 330, func(i: int) -> void:
		w.call(i)
		for k in _wizards.size():
			var goal: Vector2 = MID + Vector2(0, -60)
			if k == 1: goal = _staffs[0].global_position + Vector2(0, -20)
			if k == 2: goal = _staffs[1].global_position + Vector2(0, -20)
			_input.call("send_virtual_aim", k, _wizards[k].global_position.direction_to(goal))
			_input.call("send_virtual", k, &"staff_1", 1.0))
	save(await grab(), "crowd")
	print("shots ", _count())

func _room() -> void:
	await _start("yard_room", &"crypt", 1, [Vector2(250, 214)] as Array[Vector2], &"enemies")
	await _run(120)
	var foes: Array[Actor] = []
	for e: Array in [["ember_imp", Vector2(430, 200)], ["tomb_cudgel", Vector2(380, 270)], ["rime_crook", Vector2(500, 150)], ["crypt_mite", Vector2(330, 160)], ["crypt_mite", Vector2(350, 180)]]:
		foes.append(_add(e[0], e[1]))
	_staffs.clear()
	_staffs.append(_add("fallen_frost", Vector2(470, 250)))
	await _go(0, 75, func(i: int) -> void:
		if i == 20: _cast(_staffs[0], 0, Vector2(-1, 0.3))
		_input.call("send_virtual_aim", 0, Vector2(1, 0.1))
		_input.call("send_virtual", 0, &"staff_1", 1.0 if i % 20 < 10 else 0.0))
	save(await grab(), "room")
	var cam: Camera2D = root.get_viewport().get_camera_2d()

func _looks() -> void:
	for look in ["crook", "spade", "veil"]:
		await _start("yard_boss", &"yard" if look == "veil" else StringName("yard_" + look), 1, [Vector2(560, 400)] as Array[Vector2])
		await _boss(StringName("mourner_" + look), MID)
		await _clean()
		var glow := Sprite2D.new()
		await snap(MID + Vector2(0, -62), "look_" + look, Vector2i(70, 84), 3)
		await settle(3)

func _clip() -> void:
	await _start("yard_boss", &"yard_waking", 1, [Vector2(300, 396)] as Array[Vector2])
	var b := await _boss(&"mourner_waking", MID)
	await _clean()
	_tombs({1: 1.0, 5: 1.0})
	_wake()
	var w := _waking_step(b)
	for i in 480:
		_spots[0] = Vector2(300, 396) + Vector2(minf(i, 300) * 0.45, -20.0 * sin(i * 0.02))
		await _go(i, i + 1, w)
		if i % 3 == 0:
			(await grab()).save_png("%s/clip_%03d.png" % [SHOTS_DIR, i / 3])

const Spirit := preload("res://tests/screenshots/spirit.gd")
var _sp: Node2D
func _spirit(b: Actor, look: int) -> void:
	(b.get_node(^"Sprite") as CanvasItem).visible = false
	_sp = Spirit.new()
	_sp.look = look
	b.get_parent().add_child(_sp)
	_sp.global_position = b.global_position + Vector2(0, -66)

func _follow_spirit(b: Actor) -> void:
	_sp.global_position = b.global_position + Vector2(0, -66 + 3.0 * sin(_sp.t * 1.7))
	_sp.step(1.0 / 60.0)

func _spirits() -> void:
	await _start("yard_boss", &"yard", 1, [Vector2(400, 404)] as Array[Vector2])
	var b := await _boss(&"mourner_veil", MID)
	await _clean()
	for look in 3:
		_spirit(b, look)
		await _run(90, func(_i: int) -> void: b.set_place(MID); _follow_spirit(b))
		save(await grab(), "sp%d_arena" % look)
		var g := _sp
		for i in 40:
			await _run(1, func(_i: int) -> void: b.set_place(MID); g.ghost = minf(1.0, i / 30.0); _follow_spirit(b))
		save(await grab(), "sp%d_ghost" % look)
		_sp.queue_free()
		await _run(3)

func _beams() -> void:
	for look in 3:
		await _start("yard_boss", &"yard_waking", 1, [Vector2(400, 404)] as Array[Vector2])
		var b := await _boss(&"mourner_waking", MID)
		await _clean()
		_spirit(b, look)
		b.caster.set_staff(0, Array([&"nova", &"slow", &"slow", &"orbit", [&"frost", &"lightning", &"fire"][look], &"beam"], TYPE_STRING_NAME, &"", null))
		await _go(0, 170, func(i: int) -> void:
			b.set_place(MID)
			b.aim = Vector2(-1, 0.45).normalized()
			if i == 40: _cast(b, 0, b.aim)
			_follow_spirit(b))
		save(await grab(), "sp%d_beams" % look)

func _moves() -> void:
	await _start("yard_boss", &"yard", 1, [Vector2(400, 404)] as Array[Vector2])
	var b := await _boss(&"mourner_veil", MID)
	await _clean()
	for look in [1]:
		_spirit(b, look)
		var was := MID
		for i in 480:
			var s: float = i / 60.0
			var x: float = 0.0
			if s > 1.5: x = 120.0 * smoothstep(1.5, 3.2, s) - 240.0 * smoothstep(3.7, 5.6, s) + 120.0 * smoothstep(6.0, 7.6, s)
			var at := MID + Vector2(x, 14.0 * sin(s * 1.1))
			_sp.vel = (at - was) * 60.0
			was = at
			await _run(1, func(_f: int) -> void: b.set_place(at); _follow_spirit(b))
			if i % 2 == 0:
				(await grab()).save_png("%s/mv%d_%03d.png" % [SHOTS_DIR, look, i / 2])
		_sp.queue_free()
		await _run(3)

const LOW := Vector2(336, 256)
func _low() -> void:
	for look in 3:
		var id: StringName = &"mourner_waking"
		await _start("yard_low", &"yard_waking", 1, [Vector2(332, 180)] as Array[Vector2])
		var b := await _boss(id, LOW)
		await _clean()
		(b.get_node(^"Sprite") as CanvasItem).visible = false
		_sp = Spirit.new(); _sp.look = look
		b.get_parent().add_child(_sp)
		b.set(&"hand_offset", Vector2(0, -42)); b.set(&"body_offset", Vector2(0, -42))
		var f := func(_i: int) -> void:
			b.set_place(LOW); _sp.global_position = LOW + Vector2(0, -44 + 2.5 * sin(_sp.t * 1.7)); _sp.step(1.0 / 60.0)
		_spots[0] = Vector2(250, 250)
		await _run(150, f)
		save(await grab(), "low%d_arena" % look)
		if look == 0:
			for at: Array in [["south", Vector2(300, 314)], ["corner", Vector2(600, 306)], ["north", Vector2(360, 60)]]:
				_spots[0] = at[1]
				await _run(150, f)
				save(await grab(), "low_from_%s" % at[0])
			_spots[0] = Vector2(250, 250)
			await _run(120, f)
		var g := _sp
		await _go(0, 40, func(i: int) -> void: g.ghost = minf(1.0, i / 30.0); f.call(i))
		save(await grab(), "low%d_ghost" % look)
		_sp.ghost = 0.0
		b.caster.set_staff(0, Array([&"nova", &"slow", &"slow", &"orbit", [&"frost", &"lightning", &"fire"][look], &"beam"], TYPE_STRING_NAME, &"", null))
		await _go(0, 130, func(i: int) -> void:
			b.aim = Vector2(-1, 0.45).normalized()
			if i == 2: _cast(b, 0, b.aim)
			f.call(i))
		save(await grab(), "low%d_beams" % look)
