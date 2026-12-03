extends "res://tests/screenshots/proto_hub_awakening.gd"
## THROWAWAY prototype, v10 of the hub awakening's mockups (never in a PR): the small island (a
## throwaway shape baked by the real ground tool, no rifts), the void's depth layers, the places
## close together with stand-ins for the Armory and the campfire, and hit 3's explosion with a
## stepped flash. `-- small` takes every shot; `-- subs` and `-- grown` only the growth overviews.

const ARMORY := Vector2(595.0, 525.0)
const CAMPFIRE := Vector2(640.0, 690.0)
const ALTAR := Vector2(960.0, 690.0)
const DUMMIES: Array[Vector2] = [Vector2(990.0, 530.0), Vector2(1045.0, 575.0), Vector2(985.0, 600.0)]
const SPAWNS: Array[Vector2] = [Vector2(754.0, 456.0), Vector2(782.0, 458.0), Vector2(818.0, 458.0), Vector2(846.0, 456.0)]

var _variant: String = "small"
var _mode: String = "runes"
var _flash: ColorRect = null


func take() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_variant = args[0]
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
	if _variant != "small":
		_keeper_look(2)
		_circle_look(1)
		_state(-1.0, 0, -1.0, -1.0, 1)
		_place(0, SPAWNS[0]); _place(1, SPAWNS[3])
		await settle(20)
		await _overview("proto_growth_" + _variant, 1.0)
		_flow.call("stop_run")
		await settle(3)
		return
	# 1. The dark: two staffs just landed, only eyes and the Runekeeper's faint rune.
	_dark(true)
	_lit_places(false)
	_place(0, SPAWNS[0]); _place(1, SPAWNS[3])
	_state(-1.0, 0, -1.0, -1.0, 0)
	_keeper_look(0)
	_circle_look(0)
	await settle(20)
	await shot("proto_a_dark")
	# 2. Hit 1: a short ring, the runes it passed dim.
	_keeper_look(1)
	_state(104.0, 1, 90.0, -1.0, 0)
	var b1: Control = await _bubble("Mm? ...Again.", "", Color8(79, 214, 220))
	await settle(6)
	await shot("proto_b_hit1")
	b1.queue_free()
	# 3. Hit 3, the explosion: the third frame of the flash (two steps up toward white, stepping
	# back down), the void-and-fire burst off the Runekeeper, the ring tearing out with its motes,
	# the dark still ahead of it.
	_keeper_look(2)
	_dark(false)
	_lit_places(true)
	_state(150.0, 3, 120.0, 320.0, 0)
	_circle_look(1)
	var veil := _veil(150.0)
	for seat in 2:
		_face_up(seat, true)
	events.emit_signal(&"cue_shown", 0, &"nova", KEEPER + Vector2(0, -30), Vector2.ZERO, 70.0, Color("a0309a"), 0)
	events.emit_signal(&"cue_shown", 0, &"blast", KEEPER + Vector2(0, -30), Vector2.ZERO, 46.0, Color("e0592f"), 0)
	for i in 5:
		await physics_frame
	await shot("proto_e_explosion")
	# The flash's frames, each a step down (4, 3, 2, 1 of four toward Bone's light), as a strip.
	var strip := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	_flash.visible = true
	for k in 4:
		(_flash.material as ShaderMaterial).set_shader_parameter("steps", 4 - k)
		await frame_drawn()
		await frame_drawn()
		var f: Image = await grab()
		f.convert(Image.FORMAT_RGBA8)
		f.resize(640, 360, Image.INTERPOLATE_NEAREST)
		strip.blit_rect(f, Rect2i(0, 0, 640, 360), Vector2i((k % 2) * 640, (k / 2) * 360))
	save(strip, "proto_e_flash_steps")
	_flash.visible = false
	veil.queue_free()
	for seat in 2:
		_face_up(seat, false)
	# 4. Revealed: the small island against the enormous void, from the pulled-out view.
	_state(-1.0, 0, -1.0, -1.0, 1)
	await settle(30)
	await _overview("proto_overview", 1.0)
	# 5. A player's view of the lit small island.
	_place(0, Vector2(740, 600)); _place(1, Vector2(870, 610))
	await settle(20)
	await shot("proto_c_lit")
	# 6. The field close up: two wizards walking, their trails.
	_place(0, Vector2(880, 760)); _place(1, Vector2(720, 770))
	var trail: Array[Vector2] = []
	var ages: Array[float] = []
	for i in 8:
		trail.append(Vector2(880 - i * 9.0, 760 + i * 2.0)); ages.append(i / 8.0)
		trail.append(Vector2(720 + i * 7.0, 770 - i * 4.0)); ages.append(i / 8.0)
	_trail(trail, ages)
	await settle(12)
	var img: Image = await grab()
	save_crop(img, on_screen(Vector2(800, 760)), "proto_g_trails", Vector2i(160, 90), 4)
	_trail([], [])
	# 7. The great rune circle open, four staffs in it.
	_input.call("add_virtual_device", 2); _input.call("add_virtual_device", 3)
	await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null)
	_place(0, CIRCLE + Vector2(-34, -8)); _place(1, CIRCLE + Vector2(34, -6))
	_place(2, CIRCLE + Vector2(-26, 30)); _place(3, CIRCLE + Vector2(28, 32))
	_circle_look(2)
	await settle(30)
	await shot("proto_d_circle")
	# 8. The Runekeeper talking to P1.
	_circle_look(1)
	for seat in 4:
		_place(seat, SPAWNS[seat] + Vector2(0, 8))
	var b2: Control = await _bubble("This is the Landing. Everyone\nthe wizard drops ends up here.", "2 of 5   A next   walk off: skip", Color8(79, 214, 220))
	await settle(30)
	await shot("proto_f_keeper")
	b2.queue_free()
	_flow.call("stop_run")
	await settle(3)


func _build_v10() -> void:
	# The comparison (the owner, 2026-12-03): `-- small motes` draws the mote field in place of the runes.
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_mode = args[1] if args.size() > 1 else "runes"
	if _mode == "hybrid":
		_ground.texture = _tex("ground_black.png")
		_field.texture = _tex("hybrid_mask.png")
		_mat.set_shader_parameter("mask", _field.texture)
		_mat.set_shader_parameter("mode", 2)
		_mat.set_shader_parameter("t", 0.4)
	if _mode == "motes":
		_ground.texture = _tex("ground_black.png")
		_field.texture = _tex("mote_mask.png")
		_mat.set_shader_parameter("mask", _field.texture)
		_mat.set_shader_parameter("mode", 1)
		_mat.set_shader_parameter("t", 0.4)
	# The void's depth: far stars, huge slow shapes and far debris, near motes, over the room's void.
	var void_node: Sprite2D = null
	for n: Node in root.find_children("Void", "Sprite2D", true, false):
		void_node = n as Sprite2D
	var host: Node = void_node.get_parent()
	var at: int = void_node.get_index() + 1
	for layer: String in ["void_far", "void_shapes", "void_near"]:
		var sp := Sprite2D.new()
		sp.texture = _tex(layer + ".png")
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.centered = false
		sp.scale = Vector2(0.5, 0.5)
		sp.position = Vector2(-100, -106)
		sp.z_index = void_node.z_index
		host.add_child(sp)
		host.move_child(sp, at)
		at += 1
	if _variant == "subs":
		var br := Sprite2D.new()
		br.texture = _tex("bridges.png")
		br.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		br.centered = false
		br.scale = Vector2(0.5, 0.5)
		br.z_index = void_node.z_index
		host.add_child(br)
		host.move_child(br, at)
	# The places moved close together: the altar, the dummies; stand-ins for the Armory and campfire.
	for node: Node in root.find_children("*", "", true, false):
		var prop: Variant = node.get("prop")
		if prop is PropBase and (prop as PropBase).id == &"hub_altar":
			Actor.set_place_of(node as Node2D, ALTAR)
	var olds: Array[Vector2] = [Vector2(416, 496), Vector2(368, 576), Vector2(464, 576)]
	for n: Node in root.find_children("*", "", true, false):
		if n is Actor:
			for k in 3:
				if (n as Node2D).global_position.distance_to(olds[k]) < 12.0:
					Actor.set_place_of(n as Node2D, DUMMIES[k])
	for i in 4:
		_sprite("stand_%d.png" % i, ARMORY + Vector2(-48 + i * 32, -4 if i % 3 == 0 else -12), _bodies, 0)
		_sprite("stand_glow_%d.png" % i, ARMORY + Vector2(-48 + i * 32, -4 if i % 3 == 0 else -12), _bodies, EMISSIVE_Z).set_meta(&"lit", true)
	_sprite("campfire.png", CAMPFIRE, _bodies, 0)
	_sprite("campfire_flame.png", CAMPFIRE + Vector2(0, -8), _bodies, EMISSIVE_Z).set_meta(&"lit", true)
	for spot_at: Vector2 in [CAMPFIRE + Vector2(0, -10), ARMORY + Vector2(0, -20)]:
		var spot := Marker2D.new()
		spot.add_to_group(&"light_spot")
		spot.set_meta(&"light_reach", 70.0)
		spot.set_meta(&"light_tint", Color8(255, 190, 120) if spot_at.y > 600 else Color8(200, 220, 255))
		spot.position = spot_at
		spot.set_meta(&"lit", true)
		_bodies.add_child(spot)
	# The flash: every pixel lifted `steps` of four whole steps toward Bone's light, then back down.
	var layer := CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	_flash = ColorRect.new()
	_flash.size = Vector2(4000, 3000)
	_flash.visible = false
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform sampler2D screen : hint_screen_texture, filter_nearest; uniform int steps = 0; void fragment(){ vec3 c = texture(screen, SCREEN_UV).rgb; vec3 w = vec3(0.957, 0.945, 0.918); COLOR = vec4(mix(c, w, float(steps) / 4.0), 1.0); }"
	m.shader = sh
	_flash.material = m
	layer.add_child(_flash)


func _lit_places(on: bool) -> void:
	for n: Node in _bodies.get_children():
		if n.has_meta(&"lit") and n is CanvasItem:
			(n as CanvasItem).visible = on
			if n is Marker2D:
				if on:
					n.add_to_group(&"light_spot")
				else:
					n.remove_from_group(&"light_spot")


func _face_up(seat: int, on: bool) -> void:
	var w := _flow.call("get_wizard", seat) as Node2D
	if w == null:
		return
	var face := w.get_node("Face") as Node2D
	face.z_as_relative = not on
	face.z_index = EMISSIVE_Z if on else 0


func _veil(r: float) -> ColorRect:
	var veil := ColorRect.new()
	veil.size = Vector2(1600, 1088)
	veil.z_as_relative = false
	veil.z_index = EMISSIVE_Z - 4
	var vm := ShaderMaterial.new()
	var vs := Shader.new()
	vs.code = "shader_type canvas_item; uniform vec2 o; uniform float r; void fragment(){ vec2 w = floor(UV * vec2(1600.0,1088.0) / 4.0) * 4.0; vec2 d = w - o; d.y /= 0.9; float k = length(d); float h = fract(sin(dot(w, vec2(12.9898,78.233))) * 43758.5453); if (k < r - 18.0 || (k < r && h > (k - r + 18.0) / 18.0)) { discard; } COLOR = vec4(0.0, 0.0, 0.01, 0.985); }"
	vm.shader = vs
	vm.set_shader_parameter("o", KEEPER + Vector2(0, -30))
	vm.set_shader_parameter("r", r)
	veil.material = vm
	_bodies.add_child(veil)
	return veil


## The whole room through a view of the shot's own, scaled to 1280 x 720 (the island small in it).
func _overview(shot_name: String, _zoom: float) -> void:
	var size := Vector2(1600, 900)
	var whole := SubViewport.new()
	whole.size = Vector2i(size)
	whole.world_2d = root.get_viewport().world_2d
	whole.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var lens := Camera2D.new()
	lens.position = Vector2(800, 560)
	whole.add_child(lens)
	root.add_child(whole)
	lens.make_current()
	await settle(20)
	await frame_drawn()
	var island: Image = whole.get_texture().get_image()
	island.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	save(island, shot_name)
	whole.queue_free()
	await settle(2)
