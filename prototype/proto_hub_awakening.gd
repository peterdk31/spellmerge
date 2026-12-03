extends "res://tests/support/screenshot.gd"
## THROWAWAY prototype for docs/milestones/hub-awakening.md's mockups (never in a PR): the real hub,
## its real island, void, rim, wizards and Feel's light, with the plan's new pieces drawn over it from
## proto/hub_awakening/ (the rune field's ground and mask, the Runekeeper, the great rune circle, the
## rings) and the dark made by Feel's own spell light at a near-black ambient.

const D := "res://proto/hub_awakening/"
const RingScript := preload("res://proto/hub_awakening/ring.gd")
const FieldShader := preload("res://proto/hub_awakening/field.gdshader")
const KEEPER := Vector2(800.0, 430.0)
const CIRCLE := Vector2(800.0, 560.0)
const EMISSIVE_Z := 40

var _flow: Node = null
var _input: Node = null
var _feel: Node = null
var _bodies: Node2D = null
var _floor: Node2D = null
var _mat: ShaderMaterial = null
var _ground: Sprite2D = null
var _field: Sprite2D = null
var _keeper_glow: Sprite2D = null
var _keeper_eyes: Sprite2D = null
var _keeper: Sprite2D = null
var _circle_glow: Sprite2D = null
var _column: Sprite2D = null
var _ring: Node2D = null
var _spots: Array[Node2D] = []
var _hidden_glow: Array[CanvasItem] = []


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
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 1) != null):
		fail("the second seat did not join")
		return
	await settle()
	_build()
	# 1. The dark: two staffs just landed, the Runekeeper asleep, its rune faint.
	_dark(true)
	_place(0, Vector2(754, 446)); _place(1, Vector2(846, 446))
	_state(-1.0, 0, -1.0, -1.0, 0)
	_keeper_look(0)
	_circle_look(0)
	await settle(20)
	await shot("proto_a_dark")
	# 2. Hit 1: the first ring a short way out, the runes it passed dim.
	_keeper_look(1)
	_state(104.0, 1, 90.0, -1.0, 0)
	var b1: Control = await _bubble("Mm? ...Again.", "", Color8(79, 214, 220))
	await settle(6)
	await shot("proto_b_hit1")
	b1.queue_free()
	# 3. Hit 3 mid-pulse: full light behind the ring's front, the dark ahead of it (a veil with a
	# hole of whole 4-unit blocks the ring's size, standing in for Feel's reveal).
	_keeper_look(2)
	_dark(false)
	_place(0, Vector2(754, 446)); _place(1, Vector2(846, 446))
	_state(250.0, 3, 120.0, 320.0, 0)
	_circle_look(1)
	var veil := ColorRect.new()
	veil.size = Vector2(1600, 1088)
	veil.z_as_relative = false
	veil.z_index = EMISSIVE_Z - 4
	var vm := ShaderMaterial.new()
	var vs := Shader.new()
	vs.code = "shader_type canvas_item; uniform vec2 o; uniform float r; void fragment(){ vec2 w = floor(UV * vec2(1600.0,1088.0) / 4.0) * 4.0; vec2 d = w - o; d.y /= 0.9; float k = length(d); float h = fract(sin(dot(w, vec2(12.9898,78.233))) * 43758.5453); if (k < r - 18.0 || (k < r && h > (k - r + 18.0) / 18.0)) { discard; } COLOR = vec4(0.0, 0.0, 0.01, 0.985); }"
	vm.shader = vs
	vm.set_shader_parameter("o", KEEPER + Vector2(0, -30))
	vm.set_shader_parameter("r", 250.0)
	veil.material = vm
	_bodies.add_child(veil)
	for seat in 2:
		var face := (_flow.call("get_wizard", seat) as Node2D).get_node("Face") as Node2D
		face.z_as_relative = false
		face.z_index = EMISSIVE_Z
	await settle(8)
	await shot("proto_e_pulse")
	veil.queue_free()
	for seat in 2:
		var face := (_flow.call("get_wizard", seat) as Node2D).get_node("Face") as Node2D
		face.z_as_relative = true
		face.z_index = 0
	# 4. The lit hub at a player's view: the field at rest (faint, the places' patterns brighter).
	_state(-1.0, 0, -1.0, -1.0, 1)
	_place(0, Vector2(760, 470)); _place(1, Vector2(860, 480))
	await settle(20)
	await shot("proto_c_lit")
	# 5. The field close up: two wizards walking, their trails of lit runes behind them.
	_place(0, Vector2(700, 640)); _place(1, Vector2(760, 690))
	var trail: Array[Vector2] = []
	var ages: Array[float] = []
	for i in 8:
		trail.append(Vector2(700 + i * 9.0, 640 - i * 2.5)); ages.append(i / 8.0)
		trail.append(Vector2(760 - i * 7.0, 690 + i * 5.0)); ages.append(i / 8.0)
	_trail(trail, ages)
	await settle(12)
	var img: Image = await grab()
	save_crop(img, on_screen(Vector2(728, 664)), "proto_g_trails", Vector2i(160, 90), 4)
	_trail([], [])
	# 6. The great rune circle, everyone in it, its column of light.
	_input.call("add_virtual_device", 2); _input.call("add_virtual_device", 3)
	await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null)
	_place(0, CIRCLE + Vector2(-34, -8)); _place(1, CIRCLE + Vector2(34, -6))
	_place(2, CIRCLE + Vector2(-26, 30)); _place(3, CIRCLE + Vector2(28, 32))
	_circle_look(2)
	await settle(30)
	await shot("proto_d_circle")
	# 7. The Runekeeper talking to P1 (the speech box drawn by the mockup tool over this).
	_circle_look(1)
	_place(0, Vector2(770, 430)); _place(1, Vector2(836, 436)); _place(2, Vector2(720, 452)); _place(3, Vector2(880, 450))
	var b2: Control = await _bubble("This is the Landing. Everyone\nthe wizard drops ends up here.", "2 of 5   A next   walk off: skip", Color8(79, 214, 220))
	await settle(30)
	await shot("proto_f_keeper")
	b2.queue_free()
	# 8. The whole island from above, lit.
	var size := Vector2(1600, 1088)
	var whole := SubViewport.new()
	whole.size = Vector2i(size)
	whole.world_2d = root.get_viewport().world_2d
	whole.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var lens := Camera2D.new()
	lens.position = size * 0.5
	whole.add_child(lens)
	root.add_child(whole)
	lens.make_current()
	await settle(30)
	await frame_drawn()
	var island: Image = whole.get_texture().get_image()
	save(island, "proto_overview_old")
	_flow.call("stop_run")
	await settle(3)


## A speech box over the Runekeeper in the game's HUD theme (the plan's speech box stand-in), edged
## in the seat's colour, at the HUD's scale (a world pixel is two picture pixels).
func _bubble(lines: String, count: String, seat_colour: Color) -> Control:
	var box := PanelContainer.new()
	box.theme = load("res://hud/theme/spellmerge_theme.tres") as Theme
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color8(36, 33, 52)
	sb.border_color = seat_colour
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.set_content_margin_all(5)
	box.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	var head := HBoxContainer.new()
	var who := Label.new(); who.text = "Runekeeper"; who.add_theme_color_override("font_color", Color8(242, 194, 48)); who.add_theme_font_size_override("font_size", 8)
	var n := Label.new(); n.text = count; n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; n.add_theme_color_override("font_color", Color8(122, 118, 148)); n.add_theme_font_size_override("font_size", 8)
	head.add_child(who); head.add_child(n)
	var text := Label.new(); text.text = lines; text.add_theme_color_override("font_color", Color8(244, 241, 234)); text.add_theme_font_size_override("font_size", 10)
	v.add_child(head); v.add_child(text)
	box.add_child(v)
	var edge := ColorRect.new(); edge.color = seat_colour; edge.size = Vector2(4, 2)
	box.z_as_relative = false
	box.z_index = EMISSIVE_Z + 5
	_bodies.add_child(box)
	await process_frame
	box.position = KEEPER + Vector2(14, -58 - box.size.y * 0.5)
	return box


func _tex(name: String) -> ImageTexture:
	return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(D + name)))


func _sprite(name: String, at: Vector2, parent: Node, z: int, feet: bool = true) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _tex(name)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(0.5, 0.5)
	s.position = at
	if feet:
		s.offset = Vector2(0, -s.texture.get_height() * 0.5)
	s.z_as_relative = false
	s.z_index = z
	parent.add_child(s)
	return s


func _build() -> void:
	var wizard := _flow.call("get_wizard", 0) as Node2D
	_bodies = wizard.get_parent() as Node2D
	print("WIZARD PATH ", wizard.get_path())
	for f: Node in root.find_children("Floor", "", true, false):
		print("FLOOR ", f.get_path(), " ", f.get_class())
		if f is Sprite2D and f.get_node_or_null("Detail") != null:
			_floor = f as Node2D
	# The ground: plain dark with its tiny carved runes, over the turf (the coast's lip and seam stay).
	var ground := Sprite2D.new()
	ground.texture = _tex("ground_dark.png")
	_ground = ground
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.centered = false
	ground.scale = Vector2(0.5, 0.5)
	var detail := _floor.get_node("Detail") as Sprite2D
	_floor.add_child(ground)
	_floor.move_child(ground, detail.get_index() + 1)
	ground.position = detail.position
	# The field's light: the mask through the prototype's shader, above the dark.
	var field := Sprite2D.new()
	field.texture = _tex("rune_mask.png")
	_field = field
	field.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	field.centered = false
	field.scale = Vector2(0.5, 0.5)
	field.z_as_relative = false
	field.z_index = EMISSIVE_Z - 2
	_mat = ShaderMaterial.new()
	_mat.shader = FieldShader
	_mat.set_shader_parameter("mask", field.texture)
	_mat.set_shader_parameter("origin", KEEPER + Vector2(0, -30))
	_mat.set_shader_parameter("shadow_c", PackedVector3Array([_v("8f2d2a"), _v("b8801f"), _v("3f6b10"), _v("1f7080"), _v("4a1450")]))
	_mat.set_shader_parameter("base_c", PackedVector3Array([_v("e0592f"), _v("f2c230"), _v("b4e82a"), _v("4fd6dc"), _v("a0309a")]))
	_mat.set_shader_parameter("light_c", PackedVector3Array([_v("ffa23c"), _v("fff3a6"), _v("eeffa6"), _v("c4f6f2"), _v("e08ad8")]))
	field.material = _mat
	_floor.get_parent().add_child(field)
	field.global_position = ground.global_position
	# The Runekeeper (its body among the bodies, its rune and eyes above the dark).
	_keeper = _sprite("keeper.png", KEEPER, _bodies, 0)
	_keeper_glow = _sprite("keeper_glow.png", KEEPER, _bodies, EMISSIVE_Z)
	_keeper_eyes = _sprite("keeper_eyes_dim.png", KEEPER, _bodies, EMISSIVE_Z)
	# The great rune circle: its carving on the floor, its light above the dark when awake.
	_sprite("circle_asleep.png", CIRCLE, _bodies, RoomBase.FLOOR_Z + 1, false)
	_circle_glow = _sprite("circle_glow_awake.png", CIRCLE, _bodies, EMISSIVE_Z - 1, false)
	_column = _sprite("circle_column.png", CIRCLE + Vector2(0, 8), _bodies, EMISSIVE_Z + 1)
	_ring = RingScript.new()
	_ring.position = KEEPER + Vector2(0, -30)
	_ring.z_as_relative = false
	_ring.z_index = EMISSIVE_Z + 2
	_bodies.add_child(_ring)
	# The stone and every prop the yard stands are hidden (the plan has neither); the grass too.
	for node: Node in _bodies.get_parent().find_children("*", "", true, false):
		var prop: Variant = node.get("prop")
		if prop is PropBase and (prop as PropBase).id != &"hub_altar":
			(node as CanvasItem).visible = false
	for node: Node in root.find_children("*", "", true, false):
		var s: Script = node.get_script() as Script
		if s != null and node is CanvasItem and (s.resource_path.ends_with("/cover.gd") or s.resource_path.ends_with("/cover_flat.gd")):
			(node as CanvasItem).visible = false
	# The rack's staffs lie on the ground with their loot pillars and markers (the plan has no rack),
	# and the HUD's stone hint is the old stone's: hidden.
	for node: Node in root.find_children("*", "", true, false):
		var sc: Script = node.get_script() as Script
		if sc != null and node is CanvasItem and (sc.resource_path.ends_with("/ground_items.gd") or sc.resource_path.ends_with("/loot_markers.gd")):
			(node as CanvasItem).visible = false
	var hud: Node = root.get_node_or_null("Hud")
	if hud != null:
		for layer: Node in [hud] + hud.find_children("*", "CanvasLayer", true, false):
			if layer is CanvasLayer:
				(layer as CanvasLayer).visible = false
			elif layer is CanvasItem:
				(layer as CanvasItem).visible = false
	for node: Node in (hud.find_children("*", "Label", true, false) if hud != null else []):
		if (node as Label).text.contains("stone"):
			(node as Label).visible = false
	# Light spots for the lit pieces (Feel's own light): the circle and the Runekeeper's rune.
	for at: Vector2 in [CIRCLE, KEEPER + Vector2(0, -30)]:
		var spot := Marker2D.new()
		spot.add_to_group(&"light_spot")
		spot.set_meta(&"light_reach", 120.0 if at == CIRCLE else 40.0)
		spot.set_meta(&"light_tint", Color8(230, 240, 200))
		spot.position = at
		_spots.append(spot)


func _v(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r, c.g, c.b)


func _dark(on: bool) -> void:
	var spectacle: Node = _feel.get("_spectacle")
	var light: Object = spectacle.get("light") if spectacle != null else null
	if light != null:
		light.call("set_ambient", 0.012 if on else 1.0, Color(0.6, 0.65, 1.0) if on else Color.WHITE)
	for seat in 4:
		var w := _flow.call("get_wizard", seat) as Node2D
		if w != null and w.get_node_or_null("Face") != null:
			var face := w.get_node("Face") as Node2D
			face.z_as_relative = not on
			face.z_index = EMISSIVE_Z if on else 0
	var glow := _floor.get_node("Glow") as CanvasItem
	glow.visible = not on


func _state(ring_r: float, level: int, r1: float, r2: float, awakened: int) -> void:
	_mat.set_shader_parameter("ring_r", ring_r)
	_mat.set_shader_parameter("ring_level", level)
	_mat.set_shader_parameter("r1", r1)
	_mat.set_shader_parameter("r2", r2)
	_mat.set_shader_parameter("awakened", awakened)
	_ring.visible = ring_r >= 0.0
	_ring.set("radius", ring_r)
	_ring.set("level", maxi(1, level))
	_ring.set("motes", 260 if level == 3 else (30 if level == 2 else 0))
	_ring.queue_redraw()


func _trail(points: Array[Vector2], ages: Array[float]) -> void:
	var p := PackedVector2Array(points)
	var a := PackedFloat32Array(ages)
	p.resize(16); a.resize(16)
	_mat.set_shader_parameter("trail", p)
	_mat.set_shader_parameter("trail_age", a)
	_mat.set_shader_parameter("trail_count", points.size())


func _keeper_look(stage: int) -> void:
	_keeper_glow.texture = _tex("keeper_glow.png" if stage == 0 else "keeper_glow_lit.png")
	_keeper_eyes.texture = _tex("keeper_eyes_dim.png" if stage == 0 else "keeper_eyes.png")
	var spot: Node2D = _spots[1]
	if stage > 0 and spot.get_parent() == null:
		_bodies.add_child(spot)


func _circle_look(stage: int) -> void:
	_circle_glow.visible = stage >= 1
	_column.visible = stage >= 2
	var spot: Node2D = _spots[0]
	if stage >= 1 and spot.get_parent() == null:
		_bodies.add_child(spot)


func _place(seat: int, at: Vector2) -> void:
	var w := _flow.call("get_wizard", seat) as Node2D
	if w != null:
		Actor.set_place_of(w, at)
