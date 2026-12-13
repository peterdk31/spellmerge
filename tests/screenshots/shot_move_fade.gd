extends "res://tests/support/screenshot.gd"
## Screenshots of a far move's short fade (the owner, 2026-12-13: "Short fade"; Flow's `MoveFade`,
## Feel's `view_fades.gd`), on the split test map (the nave the start room, the antechamber west, the
## ossuary court east; tests/support/biome_maps.gd).
##
## Shots: two players on this machine (virtual devices) side by side in the antechamber, one picture;
## P1 teleports from the map to the nave: the picture darkening (move_fade_out, three steps of five:
## P1 is in it), dark (move_fade_dark: P1 moved behind it), then P1 on the nave, the picture
## lightening (move_fade_in, three steps back); then P1 back in the antechamber and P2 parted into the
## ossuary court (split), P2 teleports to the nave: only its view darkens (move_fade_split, four steps
## of five).

const BiomeMaps := preload("res://tests/support/biome_maps.gd")


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Events"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	var feel: Node = root.get_node("Feel")
	var events: EventBus = EventBus.of(root)
	feel.call("set_split_mode", SplitScreenSetting.DYNAMIC)
	input.call("add_virtual_device", 0)
	input.call("add_virtual_device", 1)
	var map: BiomeMap = BiomeMaps.split(registry)
	var west: Vector2 = BiomeMaps.socket_point(registry, map, 1, RoomSocket.Facing.EAST)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle()
	var fades: MoveFade = flow.get("fades")
	var biome: BiomeWorld = flow.get("biome")
	var wizard := flow.call("get_wizard", 0) as Node2D
	var other := flow.call("get_wizard", 1) as Node2D
	if wizard == null or other == null:
		fail("no wizards")
		return
	Actor.set_place_of(wizard, west - Vector2(96.0, 0.0))
	Actor.set_place_of(other, west - Vector2(140.0, 24.0))
	await settle(90)
	events.map_teleport_requested.emit(0, 0)
	if not await wait_for(func() -> bool: return fades.darkness[0] == 3, 30):
		fail("the view did not darken")
		return
	save(await grab(), "move_fade_out")
	if not await wait_for(func() -> bool: return fades.darkness[0] == MoveFade.STEPS and biome.room_rect(0).has_point(wizard.global_position), 30):
		fail("the wizard did not go behind the dark")
		return
	save(await grab(), "move_fade_dark")
	if not await wait_for(func() -> bool: return fades.darkness[0] == 3 and fades.held[0] == 0, 30):
		fail("the view did not lighten")
		return
	save(await grab(), "move_fade_in")
	await settle(60)
	# P1 back in the antechamber, P2 parted from it into the ossuary court, east: the screen splits.
	var antechamber: Rect2 = biome.room_rect(1)
	var court: Rect2 = biome.room_rect(2)
	Actor.set_place_of(wizard, Vector2(antechamber.position.x + 96.0, antechamber.get_center().y))
	Actor.set_place_of(other, Vector2(court.end.x - 96.0, court.get_center().y))
	await settle(150)
	var camera: Object = (feel.get("split_screen") as Object).get("camera")
	if not bool(camera.get("split")):
		fail("parted: not split")
		return
	events.map_teleport_requested.emit(1, 0)
	if not await wait_for(func() -> bool: return fades.darkness[1] == 4, 30):
		fail("P2's view did not darken")
		return
	if fades.darkness[0] != 0:
		fail("P1's view darkened too")
		return
	save(await grab(), "move_fade_split")
