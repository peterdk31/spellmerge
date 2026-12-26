extends "res://tests/support/screenshot.gd"
## The wizard's castle as its place in the world is laid (docs/milestones/wizards-castle.md, CS8c), in the run of it alone
## (`wizards_castle_trial`), every fight done and every candle lit:
##
## - `castle_whole`: every room and the ways between them at their places, put together from a picture of each, a quarter
##   the size;
## - `castle_doors_<room>`: a room with its doorways and what of the ways on is seen from it.
##
## CASTLE_SEED=<n> takes another castle.

const RUN: StringName = &"wizards_castle_trial"
const DOORS: Array[StringName] = [&"castle_corridor", &"castle_kitchen", &"castle_wax", &"castle_post", &"castle_stairs", &"castle_roof", &"castle_shop"]
## The world a picture shows, and how much smaller the whole is.
const VIEW := Vector2(1280, 720)
const SMALLER: int = 4
const VOID := Color(0.055, 0.047, 0.094)

var _flow: Node
var _whole: Image
var _corner: Vector2


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Hud"]):
		return
	_flow = root.get_node("Flow")
	SessionRules.machine().boss_intros = 0
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var told: String = OS.get_environment("CASTLE_SEED")
	seed(int(told) if told != "" else 5)
	_flow.set("run_id_to_play", RUN)
	if not _flow.call("start_run", 0):
		fail("the castle did not start")
		return
	await settle(60)
	var biome := _flow.get("biome") as BiomeWorld
	var life := _flow.get("life") as RoomLife
	var last: int = biome.map.room_templates.find(&"wizards_room")
	for room in biome.map.rooms():
		# The wizard's room is left as it is: its boss down ends the run.
		if room != last:
			life.set_flag(room, RoomLife.ENTERED, true)
			life.set_flag(room, RoomLife.CLEARED, true)
		(_flow.get("party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	_flow.call("_tell_seen", false)
	_flow.call("_follow_joins")
	(root.get_node("Hud") as CanvasLayer).visible = false
	var all: Rect2 = biome.room_rect(0)
	for room in biome.map.rooms():
		all = all.merge(biome.room_rect(room))
	all = all.grow(64.0)
	_corner = all.position
	_whole = Image.create(ceili(all.size.x / SMALLER), ceili(all.size.y / SMALLER), false, Image.FORMAT_RGBA8)
	_whole.fill(VOID)
	for bridge in biome.map.bridges():
		await _add(biome.bridge_rect(bridge), biome.map.end_room(bridge, 0))
	for room in biome.map.rooms():
		var rect: Rect2 = biome.room_rect(room)
		await _add(rect, room if room != last else room - 1)
		if DOORS.has(biome.map.room_templates[room]):
			await _look(rect.get_center())
			await shot("castle_doors_%s" % String(biome.map.room_templates[room]).trim_prefix("castle_"))
	save(_whole, "castle_whole")
	_flow.call("stop_run")
	await settle(5)


## What stands at `rect`, seen with P1 in room `from`, put into the whole picture: in as many pictures as it needs.
func _add(rect: Rect2, from: int) -> void:
	var biome := _flow.get("biome") as BiomeWorld
	var player := _flow.call("get_wizard", 0) as Actor
	var stand: Rect2 = biome.room_rect(from)
	player.health.invincible = true
	player.set_place(stand.get_center() + Vector2(0, stand.size.y * 0.25))
	root.get_node("Feel").process_mode = Node.PROCESS_MODE_INHERIT
	await settle(40)
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).prop != null and (body as Actor).prop.states != null and (body as Actor).prop.states.on_entry == &"lit":
			(body as Actor).state_triggers.enter(&"lit")
	await settle(80)
	var y: float = rect.position.y
	while y < rect.end.y:
		var part := Rect2(rect.position.x, y, rect.size.x, minf(VIEW.y, rect.end.y - y))
		var middle: Vector2 = part.get_center()
		await _look(middle)
		var image: Image = await grab()
		var scale: float = float(image.get_width()) / VIEW.x
		image.convert(Image.FORMAT_RGBA8)
		var cut := Rect2i(Rect2((part.position - middle + VIEW * 0.5) * scale, part.size * scale))
		var piece: Image = image.get_region(cut)
		piece.resize(maxi(roundi(part.size.x / SMALLER), 1), maxi(roundi(part.size.y / SMALLER), 1), Image.INTERPOLATE_LANCZOS)
		_whole.blit_rect(piece, Rect2i(Vector2i.ZERO, piece.get_size()), Vector2i((part.position - _corner) / SMALLER))
		y += VIEW.y


## The camera held with `middle` in the middle of the picture, VIEW of the world in it.
func _look(middle: Vector2) -> void:
	# Feel is held for it: its party camera eases back every frame.
	root.get_node("Feel").process_mode = Node.PROCESS_MODE_DISABLED
	var camera: Camera2D = root.get_viewport().get_camera_2d()
	camera.limit_enabled = false
	Actor.set_place_of(camera, middle)
	camera.offset = Vector2.ZERO
	camera.zoom = Vector2.ONE * (640.0 / VIEW.x * float(PictureGrid.scale_in(root)))
	camera.reset_smoothing()
	await settle(3)
