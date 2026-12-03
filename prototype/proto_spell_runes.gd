extends "res://tests/screenshots/proto_hub_v10.gd"
## THROWAWAY: the rune field answering spells (the owner's answer 21): a real fire bolt cast by a
## hub wizard over the awakened field, its runes lit behind it in fire's colours, and a fire blast's
## ripple ring going out through the runes.

const BOLT_SPEED := 220.0
const FRAMES := 30


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Feel"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_feel = root.get_node("Feel")
	var events: EventBus = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	_input.call("add_virtual_device", 1)
	await wait_for(func() -> bool: return _flow.call("get_wizard", 1) != null)
	await settle()
	_build()
	_build_v10()
	_keeper_look(2)
	_circle_look(1)
	_state(-1.0, 0, -1.0, -1.0, 1)
	var caster_at := Vector2(690.0, 660.0)
	_place(0, caster_at)
	_place(1, Vector2(760.0, 720.0))
	await settle(20)
	var actor := _flow.call("get_wizard", 0) as Actor
	actor.caster.set_staff(0, [&"fire", &"bolt"] as Array[StringName])
	actor.aim = Vector2(1.0, -0.12).normalized()
	await settle(4)
	actor.caster.cast(0)
	var blast_at := Vector2(880.0, 670.0)
	var blasted := false
	var elem_base: Vector3 = _v("e0592f")
	var elem_light: Vector3 = _v("ffa23c")
	_mat.set_shader_parameter("elem_base", elem_base)
	_mat.set_shader_parameter("elem_light", elem_light)
	var projectiles: Node = root.get_node("Projectiles")
	var history: Array[Vector2] = []
	for frame in FRAMES:
		if frame == 10 and not blasted:
			blasted = true
			events.emit_signal(&"cue_shown", 0, &"blast", blast_at, Vector2.ZERO, 40.0, Color("e0592f"), 0)
		var pos: PackedVector2Array = projectiles.get("_pos")
		var alive: PackedByteArray = projectiles.get("_alive")
		var n_all: int = int(projectiles.get("_count"))
		for k in n_all:
			if k < alive.size() and alive[k] != 0:
				history.append(pos[k])
				break
		var pts: Array[Vector2] = []
		var ages := PackedFloat32Array()
		for i in 12:
			var idx: int = history.size() - 1 - i * 2
			if idx < 0:
				break
			pts.append(history[idx])
			ages.append(i / 12.0)
		var p := PackedVector2Array(pts)
		var n: int = p.size()
		p.resize(12); ages.resize(12)
		_mat.set_shader_parameter("shot_trail", p)
		_mat.set_shader_parameter("shot_age", ages)
		_mat.set_shader_parameter("shot_count", n)
		if blasted:
			_mat.set_shader_parameter("ripple_o", blast_at)
			_mat.set_shader_parameter("ripple_r", minf((frame - 10) * 3.4, 64.0))
		await physics_frame
	print("BOLT ", history.slice(-3))
	var img: Image = await grab()
	save(img, "proto_spell_runes")
	save_crop(img, on_screen(Vector2(800.0, 650.0)), "proto_spell_runes_4x", Vector2i(160, 90), 4)
	_flow.call("stop_run")
	await settle(3)
