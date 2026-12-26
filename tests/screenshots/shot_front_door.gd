extends "res://tests/support/screenshot.gd"
## The castle's front door and its front hall (CS8a, docs/milestones/wizards-castle.md), each entered from its trial run:
##
## - `door_shut`: the doorstep as the party comes to it, the flap down; `door_players_4`: four of them on it; `flap_strip`: it goes up;
## - `hall_empty`: the front hall with nobody in it but one; `door_whole`, `hall_whole`: the rooms whole; `hall_fight`: the pair's fight, four players in it.
##
## - `flap_mirrored`, `hall_mirrored`: both laid mirrored across, as a world may lay them; `flap_both`: the open flap in both layings.
##
## DOOR=<part of a name> takes only those.

const OUT: StringName = &"front_door_trial"
const IN: StringName = &"duo_trial"

## The moments of the flap's strip (s; below 0: the cat's look, that far in).
const FLAPS: PackedFloat32Array = [-2.4, 0.0, 0.62, 1.5, 2.05, 2.7, 3.4, 6.5]

const WARNED: int = 4

var _flow: Node = null
var _wanted: String = OS.get_environment("DOOR")


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Hud"]):
		return
	_flow = root.get_node("Flow")
	if _wants("door_shut") and await _enter(OUT, "castle_doorstep", 1):
		_wizard(0).set_place(Vector2(470, 274))
		await _pass(90)
		await shot("door_shut")
		_whole(Vector2(960, 512))
		await settle(5)
		save(await grab(), "door_whole")
	if _wants("flap") and await _enter(OUT, "castle_doorstep", 1):
		await _flap()
		_open_flap(3.4)
		var as_drawn: Image = await grab()
		if await _lay_mirrored("castle_doorstep"):
			_wizard(0).set_place(Vector2(480, 274))
			await _pass(90)
			_open_flap(3.4)
			await settle(3)
			var across: Image = await grab()
			save(across, "flap_mirrored")
			_side_by_side(as_drawn, across, "flap_both")
	if _wants("hall_mirrored") and await _enter(IN, "castle_hall", 1) and await _lay_mirrored("castle_hall"):
		(root.get_node("Hud") as CanvasLayer).visible = false
		_wizard(0).set_place(Vector2(512, 330))
		await _pass(60)
		_whole(Vector2(1024, 640))
		await settle(5)
		save(await grab(), "hall_mirrored")
	if _wants("hall_empty") and await _enter(IN, "castle_hall", 1):
		# Nobody in it: the pair not there yet, no title and no bars over it.
		for foe: Node in _flow.get("_enemies") as Array:
			(foe as Actor).visible = false
			foe.process_mode = Node.PROCESS_MODE_DISABLED
		(root.get_node("Hud") as CanvasLayer).visible = false
		_wizard(0).set_place(Vector2(512, 330))
		await settle(8)
		await shot("hall_empty")
		_whole(Vector2(1024, 640))
		await settle(5)
		save(await grab(), "hall_whole")
	if _wants("door_players_4") and await _enter(OUT, "castle_doorstep", 4):
		_stand([Vector2(400, 264), Vector2(560, 268), Vector2(620, 294), Vector2(350, 290)])
		await _pass(90)
		await shot("door_players_4")
	if _wants("hall_fight") and await _enter(IN, "castle_hall", 4):
		_stand([Vector2(380, 430), Vector2(640, 440), Vector2(520, 500), Vector2(460, 350)])
		await _pass(260)
		await shot("hall_fight")
		await _warnings()


## Their warnings on the chequered marble: WARNED pictures, each as one shows.
func _warnings() -> void:
	var lanes := root.get_node("Feel").call("lanes") as Node2D
	RenderingServer.render_loop_enabled = false
	for i in WARNED:
		if await wait_for(func() -> bool: return int(lanes.get("count")) >= 1, 1500):
			await _pass(10)
			await shot("hall_warnings_%d" % i)
			await _pass(80)
			RenderingServer.render_loop_enabled = false
	RenderingServer.render_loop_enabled = true


## The flap going up, in FLAPS pictures side by side as one strip, then each of the cat's looks.
func _flap() -> void:
	_wizard(0).set_place(Vector2(480, 274))
	await _pass(90)
	var plays := get_first_node_in_group(&"last_door").get_node(^"Plays") as AnimationPlayer
	var strip := Image.create_empty(320 * 4, 360 * 2, false, Image.FORMAT_RGB8)
	for i in FLAPS.size():
		plays.play(&"opens" if FLAPS[i] >= 0.0 else &"peeks")
		plays.seek(absf(FLAPS[i]), true)
		plays.pause()
		await settle(3)
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGB8)
		image.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		strip.blit_rect(image, Rect2i(160, 0, 320, 360), Vector2i(320 * (i % 4), 360 * (i / 4)))
		if is_equal_approx(FLAPS[i], 3.4):
			save(await grab(), "flap_open")
	save(strip, "flap_strip")


func _open_flap(at: float) -> void:
	var plays := get_first_node_in_group(&"last_door").get_node(^"Plays") as AnimationPlayer
	plays.play(&"opens")
	plays.seek(at, true)
	plays.pause()


## Room `id` alone, laid mirrored across at the world's origin.
func _lay_mirrored(id: String) -> bool:
	var map := BiomeMap.new()
	map.biome = &"castle"
	map.add_room(StringName(id), Vector2.ZERO, PieceShape.MIRROR_X, &"start")
	map.work_out_depths()
	if not _flow.call("start_biome", 0, map, [RoomFight.new()] as Array[RoomFight]):
		fail("%s mirrored did not start" % id)
		return false
	await _pass(60)
	_wizard(0).health.invincible = true
	return true


## The middles of two pictures beside each other.
func _side_by_side(left: Image, right: Image, named: String) -> void:
	var both := Image.create_empty(1280, 720, false, Image.FORMAT_RGB8)
	var at: int = 0
	for image: Image in [left, right]:
		image.convert(Image.FORMAT_RGB8)
		both.blit_rect(image, Rect2i(320, 0, 640, 720), Vector2i(at, 0))
		at += 640
	save(both, named)


## `frames` go by undrawn (llvmpipe draws slowly; it needs `--fixed-fps`), the last few drawn.
func _pass(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	await settle(frames)
	RenderingServer.render_loop_enabled = true
	await settle(8)


## The camera over the whole room, `size` big: Feel goes on, so it is put back at each picture.
func _whole(size: Vector2) -> void:
	var camera: Camera2D = root.get_viewport().get_camera_2d()
	camera.limit_enabled = false
	Actor.set_place_of(camera, size * 0.5)
	camera.offset = Vector2.ZERO
	camera.zoom = Vector2.ONE * (minf(640.0 / size.x, 360.0 / size.y) * float(PictureGrid.scale_in(root)))
	camera.reset_smoothing()


func _wants(shot_name: String) -> bool:
	return _wanted.is_empty() or shot_name.contains(_wanted)


func _stand(places: Array[Vector2]) -> void:
	for seat in places.size():
		_wizard(seat).set_place(places[seat])


func _enter(trial: StringName, room: String, players: int) -> bool:
	_flow.call("stop_run")
	for seat in players:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	EventBus.of(root).hub_requested.emit(0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", players - 1) != null, 300):
		fail("the hub did not start")
		return false
	await _pass(30)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, trial])
	if not await wait_for(func() -> bool: return _is_in(room), 900):
		fail("%s did not start" % trial)
		return false
	await _pass(150)
	for seat in players:
		_wizard(seat).health.invincible = true
	return true


func _is_in(room: String) -> bool:
	return _flow.get("mode") == &"run" and _flow.get("biome") != null and String(_flow.get("biome").map.room_templates[0]) == room and _wizard(0) != null


func _wizard(seat: int) -> Actor:
	return _flow.call("get_wizard", seat) as Actor
