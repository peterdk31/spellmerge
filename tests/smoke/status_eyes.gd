extends "res://tests/support/screenshot.gd"
## No status hides a body's eyes: each look that is not see-through is drawn alone, on nothing, over a
## wizard, a stray and a boss as they stand in a room, for FRAMES frames, and no pixel of it may fall in
## the box the eyes are drawn in. Prints `STATUS EYES OK`, or fails naming the look and the body. All the
## statuses at once too. Needs a display:
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility --script res://tests/smoke/status_eyes.gd

const StatusLooksScript := preload("res://gameplay/feel/status_looks.gd")
const StatusBodiesScript := preload("res://gameplay/feel/status_bodies.gd")
const BODIES: Dictionary[StringName, StringName] = {&"rime_crook": &"enemies", &"splinter": &"enemies", &"old_broom": &"bosses", &"fishing_rod": &"bosses", &"last_mourner": &"bosses", &"spade": &"bosses"}
const FRAMES: int = 40
const VIEW: int = 256
const STRENGTHS: Dictionary[StringName, float] = {&"burn": 6.0, &"chill": 40.0, &"soak": 50.0, &"static": 60.0, &"gust": 100.0, &"hex": 25.0}

var _combat: Node = null
var _view: SubViewport = null
## What was found wrong, each told at the end.
var _wrong: PackedStringArray = PackedStringArray()


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	var flow: Node = root.get_node("Flow")
	_combat = root.get_node("Combat")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), PINNED_ROOM, &"", RoomKind.FILL_NONE))
	if not flow.call("start_run", 0):
		fail("no run")
		return
	await settle(60)
	_view = SubViewport.new()
	_view.size = Vector2i(VIEW, VIEW)
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	var bodies: Array[Actor] = [wizard]
	for id: StringName in BODIES:
		var data := root.get_node("Registry").call("get_resource", BODIES[id], id) as EnemyBase
		var body := data.scene.instantiate() as Actor
		body.data = data
		body.get_node(^"AIController").free()
		root.add_child(body)
		body.set_place(wizard.global_position + Vector2(-140.0 + 70.0 * float(bodies.size() - 1), -60.0))
		body.health.protect(100000.0)
		bodies.append(body)
	await settle(60)
	for one: Array in [[&"burn"], [&"chill"], [&"soak"], [&"static"], [&"gust"], [&"hex"], [&"chill", &"static", &"hex", &"gust"]]:
		for body in bodies:
			for id: StringName in one:
				_combat.call("apply_status", wizard.id, body, id, 1.5, STRENGTHS[id])
		await settle(30)
		for body in bodies:
			await _look_at(body, one)
		await settle(130)
	for one in _wrong:
		fail(one)
	if not _failed:
		print("STATUS EYES OK")


## The looks alone round `body`, its eyes' box in the middle of the view.
func _look_at(body: Actor, ids: Array) -> void:
	var looks: Node = root.get_node("Feel").call("status_looks") as Node
	# (Feel's own: the rows name the kinds as it counts them.)
	var bodies := looks.get("_bodies") as StatusBodiesScript
	var drawn: int = 0
	var worst: int = 0
	for frame in ceili(float(FRAMES) / 4.0):
		var at: int = bodies.line_of(body)
		var box: Rect2 = bodies.eyes[at]
		if not box.has_area():
			fail("the eyes of %s are not found" % body.name)
			return
		var middle: Vector2 = box.get_center()
		_view.canvas_transform = Transform2D(Vector2(2.0, 0.0), Vector2(0.0, 2.0), Vector2(VIEW, VIEW) * 0.5 - middle * 2.0)
		for child in looks.get_children():
			var from := child as MultiMeshInstance2D
			# (What lies on the floor is under the body: only what is over it can hide it.)
			if from != null and from.visible and from.z_index >= 0:
				var copy := MultiMeshInstance2D.new()
				var batch: MultiMesh = from.multimesh.duplicate() as MultiMesh
				# (Its own alone: another's may cross it.)
				for n in batch.visible_instance_count:
					if floori(batch.get_instance_color(n).r / 16.0) != bodies.kind[at]:
						batch.set_instance_transform_2d(n, Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
					else:
						drawn += 1
				copy.multimesh = batch
				copy.material = from.material
				_view.add_child(copy)
		await frame_drawn()
		var image: Image = _view.get_texture().get_image()
		var half: Vector2 = box.size
		var over: int = 0
		for y in range(ceili(VIEW * 0.5 - half.y), floori(VIEW * 0.5 + half.y)):
			for x in range(ceili(VIEW * 0.5 - half.x), floori(VIEW * 0.5 + half.x)):
				var pixel: Color = image.get_pixel(x, y)
				over += 1 if maxf(pixel.a, maxf(pixel.r, maxf(pixel.g, pixel.b))) > 0.02 else 0
		for child in _view.get_children():
			child.free()
		worst = maxi(worst, over)
	if worst > 0:
		_wrong.append("%s: %d pixels over the eyes of %s" % [ids, worst, body.name])
	elif drawn == 0:
		_wrong.append("%s: nothing drawn on %s to look at" % [ids, body.name])
