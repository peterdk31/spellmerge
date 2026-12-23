extends "res://tests/support/screenshot.gd"
## Every body made of strands (`BrushBody`, gameplay/actor/README.md) of the registry's bosses, posed by
## hand on the crypt's floor with no run, so it is quick: a strip a move (`brush_<id>_<move>`), CELLS
## frames of it side by side. How the game itself moves it: `shot_boss_looks.gd`.
##
## godot --path . --fixed-fps 60 --script res://tests/screenshots/shot_brush_bodies.gd [-- --only=sweep]

const Pose := BodyPose.Pose
const CELLS: int = 8
const CELL: Vector2 = Vector2(150.0, 150.0)
const STEP: float = 1.0 / 60.0
## Each move's seconds.
const MOVES: Dictionary[StringName, float] = {&"idle": 3.0, &"sweep": 1.5, &"up_down": 1.6, &"stagger": 2.0, &"catch": 2.4, &"burning": 1.5}


func _init() -> void:
	warm_first = false
	pin_room = false


func take() -> void:
	if not need(["Registry"]):
		return
	var only: StringName = &""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = StringName(arg.trim_prefix("--only="))
	for layer: Node in root.get_children():
		if layer is CanvasLayer:
			(layer as CanvasLayer).visible = false
		elif layer.name != &"Registry" and layer.has_method("hide"):
			layer.call("hide")
	lay_floor()
	for found: Resource in root.get_node("Registry").call("get_all", &"bosses"):
		var data := found as EnemyBase
		if data == null or not _has_strands(data):
			continue
		for move: StringName in MOVES:
			if only == &"" or only == move:
				await _film(data, move)


static func _has_strands(data: EnemyBase) -> bool:
	var state: SceneState = data.scene.get_state()
	for node in state.get_node_count():
		for at in state.get_node_property_count(node):
			var value: Variant = state.get_node_property_value(node, at)
			if value is Script and (value as Script).get_global_name() == &"BrushBody":
				return true
	return false


func _film(data: EnemyBase, move: StringName) -> void:
	# The body's art alone: its sprite and parts, taken out of its scene.
	var scene: Node = data.scene.instantiate()
	var sprite := scene.get_node("Sprite") as Sprite2D
	var face := scene.get_node_or_null("Face") as Face
	sprite.owner = null
	scene.remove_child(sprite)
	var holder := Node2D.new()
	holder.scale = Vector2.ONE * float(sheet_scale())
	root.add_child(holder)
	holder.add_child(sprite)
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(sprite, parts)
	var eyes: Node2D = _face_of(face, parts, move) if face != null else null
	var body := BodyPose.new()
	if move in [&"catch", &"burning"]:
		for part in parts:
			for phase: EnemyPhase in data.phases:
				part.take_phase(phase.look, move == &"burning")
	var seconds: float = MOVES[move]
	var ticks: int = roundi(seconds / STEP)
	var film: Image = null
	var taken: int = 0
	var from := Vector2(320.0, 230.0)
	var last := Vector2.ZERO
	for tick in ticks:
		var at: Vector2 = _pose(body, move, tick * STEP, seconds)
		holder.position = (from + at) * float(sheet_scale())
		var velocity: Vector2 = (at - last) / STEP if tick > 0 else Vector2.ZERO
		last = at
		body.time += STEP
		body.going = move_toward(body.going, minf(velocity.length() / 220.0, 1.0), BodyPose.GOING_RATE * STEP)
		body.swish_time += STEP * body.going
		var target: Vector2 = (velocity / 220.0).limit_length(1.0)
		if body.pose == Pose.WINDUP:
			target = -body.aim * BodyPose.REAR
		body._spring(target, STEP)
		for part in parts:
			part.show_pose(body)
		if tick * CELLS / ticks >= taken:
			var image: Image = await grab()
			var size := Vector2i(CELL * float(sheet_scale()))
			if film == null:
				film = Image.create(size.x * CELLS, size.y, false, image.get_format())
			film.blit_rect(image, Rect2i(Vector2i(holder.position) - Vector2i(size.x / 2, size.y * 4 / 5), size), Vector2i(taken * size.x, 0))
			taken += 1
	save(film, "brush_%s_%s" % [data.id, move])
	if eyes != null:
		eyes.queue_free()
	holder.queue_free()
	scene.free()
	await process_frame


## Its eyes and brows, on the part that carries them.
func _face_of(face: Face, parts: Array[BodyPart], move: StringName) -> Node2D:
	for part in parts:
		if part.carries_face and face.art != null:
			var on := Node2D.new()
			part.add_child(on)
			part.take_rest()
			var here: Vector2 = part.to_local(part.get_parent().to_global(part.position))
			on.position = here
			for sheet: Texture2D in [face.art.eyes, face.art.brows]:
				var layer := Sprite2D.new()
				layer.centered = false
				Face._draw_sheet(layer, sheet, face.art.eyes_origin if sheet == face.art.eyes else face.art.brows_origin, face.art.frame)
				layer.scale = Vector2.ONE
				var row: int = 2 if move == &"burning" else (1 if move == &"catch" else (face.art.dazed_row if move == &"stagger" else 0))
				layer.frame_coords = Vector2i(4 if sheet == face.art.eyes else (4 if move == &"stagger" else 2), mini(row, layer.vframes - 1))
				# The anchor from the actor's feet, in the part's own art pixels.
				layer.position = (face.anchor - Vector2(0.0, _rest_y(part))) * 2.0
				on.add_child(layer)
			return on
	return null


static func _rest_y(part: BodyPart) -> float:
	var y: float = 0.0
	var node: Node = part
	while node is BodyPart:
		var on := node.get_parent() as Sprite2D
		y += (node as BodyPart).position.y / (float(ArtDetail.of(on.texture)) if on.texture != null else 1.0)
		node = node.get_parent()
	return y


## What the body does `at` seconds into `move`; returns where it is from its start.
func _pose(body: BodyPose, move: StringName, at: float, seconds: float) -> Vector2:
	body.pose = Pose.IDLE
	body.progress = 0.0
	body.aim = Vector2.RIGHT
	match move:
		&"sweep", &"burning":
			if at < 0.7:
				body.pose = Pose.WINDUP
				body.progress = at / 0.7
				return Vector2(-90.0, 0.0)
			body.pose = Pose.MOVE
			var gone: float = minf((at - 0.7) * 420.0, 180.0)
			if gone >= 180.0:
				body.pose = Pose.IDLE
			return Vector2(-90.0 + gone, 0.0)
		&"up_down":
			body.pose = Pose.MOVE
			return Vector2(0.0, -40.0 + 80.0 * absf(fmod(at / 0.8, 2.0) - 1.0))
		&"stagger":
			body.pose = Pose.HURT if at < 0.25 else Pose.IDLE
			body.daze = smoothstep(0.1, 0.4, at)
		&"catch":
			body.pose = Pose.TRANSITION if at < 2.0 else Pose.IDLE
	return Vector2.ZERO
