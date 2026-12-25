extends "res://tests/support/screenshot.gd"
## The Pallbearer (content/enemies/pallbearer/): a slow stray behind a slab of stone.
##
## - `pallbearer_sheet`: its body and the ways its slab faces, from its files, enlarged; the last row
##   is the slab going down into the ground.
## - `pallbearer_turns`: it stands in a graveyard room, seen facing eight ways.
## - `pallbearer_front`: it walks at a wizard whose bolts end on the slab; `pallbearer_room` is the
##   whole picture of that moment.
## - `pallbearer_hammer`: its hammer, moment by moment: the slab going down, the wind-up, the strike,
##   the pause after it, and the slab back up.

const BEARER := preload("res://content/enemies/pallbearer/pallbearer.tres")
const POST := preload("res://content/enemies/profiles/post.tres")
const SLAB: Texture2D = preload("res://content/enemies/pallbearer/slab@2x.png")
const ROOM: StringName = &"grave_open"
const TURNS: int = 48
const STAGES: int = 5
const COLUMNS: int = 16
const WAYS: int = 8
const FRAME: Vector2i = Vector2i(60, 88)
## The body in its parts' picture.
const BODY: Rect2i = Rect2i(66, 8, 60, 88)
const MOMENT: Vector2i = Vector2i(44, 44)
## Frames after its wind-up starts that the hammer is shown at.
const HAMMER_FRAMES: Array[int] = [2, 10, 18, 40, 56, 62, 72, 110, 134, 150]
const FRONT_FRAMES: int = 70

var _flow: Node = null
var _input: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Events"]):
		return
	_flow = root.get_node("Flow")
	_input = root.get_node("PlayerInput")
	_input.call("add_virtual_device", 0)
	_sheet()
	var room := root.get_node("Registry").call("get_resource", &"rooms", ROOM) as RoomBase
	seed(5)
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0):
		fail("the run did not start")
		return
	await settle(30)
	var wizard := _flow.call("get_wizard", 0) as Actor
	await _turns(wizard)
	await _front(wizard)
	await _hammer(wizard)


func _sheet() -> void:
	var foe: Node = BEARER.scene.instantiate()
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(foe.get_node(^"Sprite") as Sprite2D, parts)
	for part in parts:
		part.take_rest()
	# Its parts at rest, laid over each other; its feet are in the picture's middle.
	var body: Image = PartsPicture.of(foe.get_node(^"Sprite") as Sprite2D).get_image().get_region(BODY)
	foe.free()
	var slab: Image = SLAB.get_image()
	body.convert(Image.FORMAT_RGBA8)
	slab.convert(Image.FORMAT_RGBA8)
	var out: Image = Image.create(FRAME.x * (WAYS + 1) + 10, FRAME.y * 3, false, Image.FORMAT_RGBA8)
	out.fill(Color("4a4663").darkened(0.35))
	out.blend_rect(body, Rect2i(Vector2i.ZERO, body.get_size()), Vector2i(0, 0))
	for at in WAYS * 2 + STAGES:
		var index: int = at * TURNS / (WAYS * 2) if at < WAYS * 2 else (at - WAYS * 2) * TURNS + TURNS / 4
		var from := Vector2i(index % COLUMNS, index / COLUMNS) * FRAME
		out.blend_rect(slab, Rect2i(from, FRAME), Vector2i(FRAME.x * (at % WAYS + 1) + 10, FRAME.y * (at / WAYS)))
	out.resize(out.get_width() * 2, out.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(out, "pallbearer_sheet")


func _bearer(at: Vector2, profile: AIProfile) -> Actor:
	var body := BEARER.scene.instantiate() as Actor
	body.data = BEARER
	(body.get_node(^"AIController") as AIController).profile = profile
	root.add_child(body)
	body.set_place(at)
	return body


func _turns(wizard: Actor) -> void:
	var body: Actor = _bearer(wizard.global_position + Vector2(0.0, -70.0), POST)
	var moments: Array[Image] = []
	for way in WAYS:
		body.controller = null
		body.aim = Vector2.RIGHT.rotated(TAU * way / WAYS)
		await settle(20)
		moments.append(crop_round(await grab(), on_screen(body.global_position - Vector2(0.0, 16.0)), MOMENT))
	_strip(moments, "pallbearer_turns", 4)
	body.queue_free()
	await settle(4)


func _front(wizard: Actor) -> void:
	var body: Actor = _bearer(wizard.global_position + Vector2(110.0, -20.0), BEARER.profile)
	body.aim = wizard.global_position - body.global_position
	var blocked: Array[Vector2] = []
	var on_blocked := func(_by: int, at: Vector2, _tag: int, _shot: int) -> void: blocked.append(at)
	EventBus.of(root).connect("shot_blocked", on_blocked)
	# A plain bolt on its first staff, whatever the run dealt.
	wizard.caster.set_staff(0, [&"bolt"] as Array[StringName])
	_input.call("send_virtual", 0, &"staff_1", 1.0)
	var seen: int = 0
	var moments: Array[Image] = []
	for frame in FRONT_FRAMES * 4:
		_input.call("send_virtual_aim", 0, (body.global_position + body.body_offset - wizard.aim_pivot()).normalized())
		await physics_frame
		if blocked.size() > seen and moments.size() < 4 and frame > FRONT_FRAMES:
			seen = blocked.size()
			await settle(2)
			var image: Image = await grab()
			if moments.is_empty():
				save(image, "pallbearer_room")
			moments.append(crop_round(image, on_screen((body.global_position + wizard.global_position) * 0.5 - Vector2(0.0, 12.0)), Vector2i(84, 44)))
	_input.call("send_virtual", 0, &"staff_1", 0.0)
	EventBus.of(root).disconnect("shot_blocked", on_blocked)
	if moments.is_empty():
		fail("the slab stopped no shot")
		return
	_strip(moments, "pallbearer_front", 2)
	body.queue_free()
	await settle(30)


func _hammer(wizard: Actor) -> void:
	var body: Actor = _bearer(wizard.global_position + Vector2(-26.0, 4.0), BEARER.profile)
	body.aim = Vector2.RIGHT
	if not await wait_for(func() -> bool: return body.caster.is_winding(0), 240):
		fail("it did not wind up its hammer")
		return
	var moments: Array[Image] = []
	var frame: int = 0
	for at: int in HAMMER_FRAMES:
		while frame < at:
			await physics_frame
			frame += 1
		moments.append(crop_round(await grab(), on_screen(body.global_position + Vector2(8.0, -14.0)), MOMENT))
	_strip(moments, "pallbearer_hammer", 5)


## `moments` in rows of `across`.
func _strip(moments: Array[Image], called: String, across: int) -> void:
	var size: Vector2i = moments[0].get_size()
	var out: Image = Image.create((size.x + 2) * across, (size.y + 2) * ceili(float(moments.size()) / across), false, moments[0].get_format())
	for i in moments.size():
		out.blit_rect(moments[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % across * (size.x + 2), i / across * (size.y + 2)))
	save(out, called)
