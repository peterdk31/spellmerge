extends "res://tests/support/screenshot.gd"
## Screenshots of the rescue room (docs/milestones/rescue-room.md), on a hand-made chamber map: the two doors out of the
## start room, the rescue room's among them (`rescue_door`); the room as it is entered, its cage guarded
## (`rescue_room`); its guards down and who is in the cage calling (`rescue_loose`); the cage broken, frame by frame, as
## a strip (`rescue_strip`), and the gift's sign (`rescue_gift_<folk>`). `SHOTS_PART=binder`, say: that folk's gift, the
## Scribe's by default.

const HandMade := preload("res://tests/support/hand_made_chambers.gd")
const ROOM: int = 1
## The frames of the strip after the cage breaks.
const STRIP: Array[int] = [1, 6, 12, 20, 40, 70, 116, 136, 146, 200, 218, 232]
const HALF: Vector2i = Vector2i(128, 72)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Run", "Events"]):
		return
	settle_frames = 30
	var folk: StringName = &"scribe" if OS.get_environment("SHOTS_PART").is_empty() else StringName(OS.get_environment("SHOTS_PART"))
	for seat in 2:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	var flow: Node = root.get_node("Flow")
	var map: ChamberMap = HandMade.made(
		[&"crypt_start", &"crypt_rescue", &"arena_05", &"arena_01", &"arena_06"] as Array[StringName],
		[&"start", &"rescue", &"chamber_relic", &"chamber_cards", &"chamber_fire"] as Array[StringName],
		[Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 3), Vector2i(1, 4)] as Array[Vector2i])
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.of([&"splinter", &"crypt_mite", &"crypt_mite", &"splinter"] as Array[StringName]) if room == ROOM else RoomFight.new())
	if not flow.call("start_biome", 0, map, fights):
		fail("the chamber run did not start: %s" % [HandMade.problems(root.get_node("Registry"), map)])
		return
	var run: Node = root.get_node("Run")
	(run.get(&"cages") as Array[CagedFolk]).append(CagedFolk.of(ROOM, folk, true))
	(flow.get(&"run_props") as RunProps).add(ROOM, FolkBase.cage_of(folk))
	await settle()
	var doors: ChamberDoors = flow.get("chamber_doors") as ChamberDoors
	_stand(flow, (doors.zone_of(0).get_center() + doors.zone_of(1).get_center()) * 0.5)
	await settle(150)
	if folk == &"scribe":
		await shot("rescue_door")
	_stand(flow, doors.zone_of(0).get_center())
	if not await wait_for(func() -> bool: return doors.room == ROOM, 300):
		fail("the party did not come to the rescue room")
		return
	if not await wait_for(func() -> bool: return _cage(flow) != null, 300):
		fail("no cage stands in the rescue room")
		return
	var cage: Actor = _cage(flow)
	var at: Vector2 = cage.place()
	_stand(flow, at + Vector2(0.0, 70.0))
	await settle(70)
	if folk == &"scribe":
		await shot("rescue_room")
	for _i in 30:
		if (flow.get("life") as RoomLife).has(ROOM, RoomLife.CLEARED):
			break
		for enemy: Node in (flow.get("_enemies") as Array).duplicate():
			var body := enemy as Actor
			if body != null and is_instance_valid(body) and not body.is_dying():
				body.health.empty(0)
		await settle(10)
	await settle(60)
	if folk == &"scribe":
		await shot("rescue_loose")
	_stand(flow, at + Vector2(0.0, 70.0))
	await settle(20)
	EventBus.of(root).hit_landed.emit((flow.call("get_wizard", 0) as Actor).id, cage, 10.0, at, &"shot", -1, &"bolt")
	var frames: Array[Image] = []
	var done: int = 0
	for frame: int in STRIP:
		await settle(frame - done)
		done = frame
		frames.append(crop_round(await grab(), on_screen(at + Vector2(0.0, -16.0)), HALF))
		if frame == 136:
			await shot("rescue_gift_%s" % folk)
	if folk == &"scribe":
		_strip(frames)
	flow.call("stop_run")
	await settle(4)


func _cage(flow: Node) -> Actor:
	for node: Node in flow.call("room_props"):
		var prop := node as Actor
		if prop != null and FolkBase.is_cage(prop.prop.id):
			return prop
	return null


## The pictures of `frames` in rows of three.
func _strip(frames: Array[Image]) -> void:
	var size: Vector2i = frames[0].get_size()
	var sheet := Image.create(size.x * 3, size.y * ceili(frames.size() / 3.0), false, Image.FORMAT_RGBA8)
	for i in frames.size():
		frames[i].convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(frames[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % 3 * size.x, floori(i / 3.0) * size.y))
	save(sheet, "rescue_strip")


func _stand(flow: Node, at: Vector2) -> void:
	for seat in 2:
		(flow.call("get_wizard", seat) as Actor).set_place(at + Vector2(float(seat) * 22.0 - 11.0, 0.0))
