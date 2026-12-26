extends "res://tests/support/screenshot.gd"
## The live long shades with trial lights and shades, set here and not in the content (gameplay/feel/lit_shades.gd):
## a crypt room with a candle bank burning at its north wall, its pillars' shades running from it, before one breaks,
## as it does and after; the graveyard's rows under a low light in the north, each stone's shade its own shape, one
## breaking; a room of the gardens, whose hedges' shades are not theirs; and bare rooms in all four mirrorings with
## shades over one another (`mirrored`), where it fails if a pixel is darker than one shade makes it, or a shade
## lies past the floor's edge. `SHOTS_PART`: `crypt`, `graveyard`, `gardens`, `mirrored` alone.

const LitShadesScript := preload("res://gameplay/feel/lit_shades.gd")
const ShadeFieldScript := preload("res://gameplay/feel/shade_field.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const FLOOR_SHADER: Shader = preload("res://gameplay/feel/ground/lit_floor.gdshader")
const STONE: Texture2D = preload("res://content/props/tombstone_ring/intact@2x.png")
const PinnedRunScript := preload("res://bench/pinned_run.gd")
const CRYPT: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const GRAVES: RoomBase = preload("res://content/rooms/graveyard/grave_rows/grave_rows.tres")
const MAZE: RoomBase = preload("res://content/rooms/gardens/gardens_maze/gardens_maze.tres")
## Each kind of thing that casts one here: how high it stands, and whether in its own shape.
const BOXES: Dictionary[PropBase, float] = {preload("res://content/props/crypt_pillar/crypt_pillar.tres"): 61.0, preload("res://content/props/cracked_pillar/cracked_pillar.tres"): 47.0}
const SHAPES: Dictionary[PropBase, float] = {
	preload("res://content/props/tombstone_ring/tombstone_ring.tres"): 38.0,
	preload("res://content/props/tombstone_round/tombstone_round.tres"): 38.0,
	preload("res://content/props/tombstone_slab/tombstone_slab.tres"): 38.0,
	preload("res://content/props/iron_lantern/iron_lantern.tres"): 48.0,
	preload("res://content/props/iron_fence/iron_fence.tres"): 30.0,
	preload("res://content/props/broken_ring_stuck/broken_ring_stuck.tres"): 34.0,
	preload("res://content/props/broken_crook_stuck/broken_crook_stuck.tres"): 34.0,
	preload("res://content/props/broken_claw_stuck/broken_claw_stuck.tres"): 34.0,
	preload("res://content/props/bare_tree/bare_tree.tres"): 90.0,
}
## The frames of a break filmed: how many frames of the game apart, and how many.
const APART: int = 5
const FILMED: int = 8


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Cover"]):
		return
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var asked: String = OS.get_environment("SHOTS_PART")
	if asked == "" or asked == "gardens":
		await _room("gardens", MAZE, [])
	if asked == "" or asked == "mirrored":
		await _mirrored()
	_cast_in(BOXES, false)
	_cast_in(SHAPES, true)
	if asked == "" or asked == "crypt":
		_give(CRYPT, _light(Color8(16, 12, 11, 165), 8.0, 1.0, 0.03))
		var layout: Node = CRYPT.build()
		var wide: float = PieceShape.of_room(CRYPT).size.x
		layout.free()
		_burn(CRYPT, Vector2(wide * 0.5, 40.0))
		await _room("crypt", CRYPT, [&"crypt_pillar", &"cracked_pillar"])
	if asked == "" or asked == "graveyard":
		var low: ShadeLight = _light(Color8(16, 8, 28, 175), 2.7, 0.35, 0.0)
		low.way = Vector2(-0.12, 1.0)
		low.away = 560.0
		_give(GRAVES, low)
		await _room("graveyard", GRAVES, [&"tombstone_ring"])


func _give(room: RoomBase, light: ShadeLight) -> void:
	room.shade_light = light


func _light(colour: Color, long: float, fade: float, soft: float) -> ShadeLight:
	var light := ShadeLight.new()
	light.colour = colour
	light.long = long
	light.fade = fade
	light.soft = soft
	return light


## What still stands of each of `props` casts a shade (a state named `rubble` casts none).
func _cast_in(props: Dictionary[PropBase, float], shaped: bool) -> void:
	for prop: PropBase in props:
		for look: PropStateLook in prop.looks:
			if look.state_id != &"rubble":
				look.casts = props[prop]
				look.casts_shape = shaped


## A light burning at `at` in `room`'s scene.
func _burn(room: RoomBase, at: Vector2) -> void:
	var scene: Node = room.scene.instantiate()
	var marker := Marker2D.new()
	marker.name = "Bank"
	marker.position = at
	marker.add_to_group(ShadeLight.GROUP, true)
	scene.add_child(marker)
	marker.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	scene.free()
	room.scene = packed


## The whole of `room` in one picture; then the first of the props `breaks` broken, filmed.
func _room(shot_name: String, room: RoomBase, breaks: Array[StringName]) -> void:
	var flow: Node = root.get_node("Flow")
	flow.set("run_id_to_play", PinnedRunScript.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not flow.call("start_run", 0):
		fail("the run did not start in %s" % room.id)
		return
	# The run's start is played, not drawn, but for its last frames (the floors' bakes): needs --fixed-fps, as the runner has it.
	RenderingServer.render_loop_enabled = false
	await settle(80)
	RenderingServer.render_loop_enabled = true
	await settle(40)
	var wizard := flow.call("get_wizard", 0) as Actor
	var middle: Vector2 = PieceShape.of_room(room).size * 0.5
	_look(middle, PieceShape.of_room(room).size)
	await settle(3)
	await shot("long_shades_%s" % shot_name)
	var found: Actor = null
	for node: Node in root.find_children("*", "", true, false):
		var body := node as Actor
		if body != null and body.prop != null and breaks.has(body.prop.id) and (found == null or body.global_position.distance_to(middle) < found.global_position.distance_to(middle)):
			found = body
	if found != null:
		found.health.empty()
		for n in FILMED:
			_look(middle, PieceShape.of_room(room).size)
			await settle(APART)
			# No settling besides (`shot`): the break is over in under a second.
			save(await grab(), "long_shades_%s_break_%d" % [shot_name, n])
	if wizard != null:
		flow.call("stop_run")
	await settle(10)


func _look(middle: Vector2, size: Vector2) -> void:
	# Feel goes on, or no shade would: its camera is put back each time.
	var camera: Camera2D = root.get_viewport().get_camera_2d()
	camera.limit_enabled = false
	Actor.set_place_of(camera, middle)
	camera.offset = Vector2.ZERO
	camera.zoom = Vector2.ONE * (minf(640.0 / size.x, 360.0 / size.y) * float(PictureGrid.scale_in(root)))
	camera.reset_smoothing()


## Four bare rooms, one a mirroring, a light in the north of each: boxes and stones in rows, one behind the
## other, on a floor of one grey that ends short of the room's far side.
func _mirrored() -> void:
	var feel: Node = root.get_node("Feel")
	feel.process_mode = Node.PROCESS_MODE_DISABLED
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color8(200, 200, 200)
	back.size = Vector2(1280, 720)
	# As the baked floors are drawn: they darken themselves.
	back.material = ShaderMaterial.new()
	(back.material as ShaderMaterial).shader = FLOOR_SHADER
	layer.add_child(back)
	# The layer is scaled, not a node: a shade and the floor read places in the world.
	layer.transform = Transform2D.IDENTITY.scaled(Vector2.ONE * float(PictureGrid.scale_in(root)))
	var shades := LitShadesScript.new()
	layer.add_child(shades)
	var field := ShadeFieldScript.new()
	var layouts: Array[Node2D] = []
	var things := Node2D.new()
	layer.add_child(things)
	CastShade.take_changed()
	# A room at (0, 0) of a picture 640 by 360 world px, as the game is shown.
	var light: ShadeLight = _light(Color8(20, 10, 40, 160), 2.5, 0.4, 0.03)
	for n in 4:
		var flip := Vector2i(n % 2, n / 2)
		var layout := Node2D.new()
		layout.position = Vector2(320.0 * flip.x, 176.0 * flip.y)
		layout.set_meta(PieceShape.GROUND_MIRROR_META, flip)
		var ground := Node2D.new()
		ground.name = String(PieceShape.GROUND_NODE)
		layout.add_child(ground)
		var baked := Node2D.new()
		baked.name = FloorBakeScript.SHOWN
		ground.add_child(baked)
		var body := StaticBody2D.new()
		ground.add_child(body)
		var side := CollisionShape2D.new()
		side.shape = RectangleShape2D.new()
		(side.shape as RectangleShape2D).size = Vector2(320, 24)
		side.position = Vector2(160, 164)
		body.add_child(side)
		var bank := Marker2D.new()
		bank.position = Vector2(90, 10)
		bank.add_to_group(ShadeLight.GROUP)
		layout.add_child(bank)
		var room := RoomBase.new()
		room.shade_light = light
		shades.lay(n, room, layout)
		for k in 12:
			var at := Vector2(40.0 + 60.0 * (k % 4) + 14.0 * (k / 4), 50.0 + 34.0 * (k / 4))
			var shade := CastShade.new()
			shade.ground = Rect2(-10, -8, 20, 8)
			shade.height = 34.0
			shade.art = STONE if k % 2 == 0 else null
			shade.position = layout.position + Vector2(320.0 - at.x if flip.x != 0 else at.x, 176.0 - at.y if flip.y != 0 else at.y)
			things.add_child(shade)
		layouts.append(layout)
	for n in 60:
		shades.step(1.0 / 30.0)
		field.step(1.0 / 30.0, shades, null, null, null, null, null, false)
		field.finish()
	if shades.count() != 48:
		fail("%d shades of 48" % shades.count())
	await settle(3)
	var image: Image = await grab()
	save(image, "long_shades_mirrored")
	# In the picture's own pixels, whatever the world is scaled by.
	var pixel: float = float(PictureGrid.scale_in(root))
	var darkest: float = Color8(200, 200, 200).lerp(light.colour, light.colour.a).r
	var least: float = 1.0
	var past: int = 0
	for y in range(0, image.get_height()):
		for x in range(0, image.get_width(), 2):
			var red: float = image.get_pixel(x, y).r
			least = minf(least, red)
			var up: float = float(y) / pixel
			if (up > 152.5 and up < 199.5) and red < 0.76:
				past += 1
	if least < darkest - 0.01 or least > 0.7:
		fail("the darkest pixel is %.3f, one shade alone makes %.3f" % [least, darkest])
	if past > 0:
		fail("%d pixels past the floor's edge are shaded" % past)
	print("SHOT: mirrored: darkest %.3f, one shade %.3f, %d past the edge" % [least, darkest, past])
	field.let_go()
	for layout: Node2D in layouts:
		layout.free()
	layer.queue_free()
	feel.process_mode = Node.PROCESS_MODE_INHERIT
	await settle(2)
