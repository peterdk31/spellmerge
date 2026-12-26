extends "res://tests/support/screenshot.gd"
## Screenshots of a world's last place (the wizard's castle CS8b; gameplay/flow/README.md, "The last
## place"), in the trial run that has one (`last_place_trial`).
##
## Shots: P1 before its door, the cat flap on its doorstep, shut while bosses outside it stand (last_place_shut), and the Y map
## then, nothing behind the door (last_place_map_shut); every boss
## outside down, the door open (last_place_open) and the place on the map (last_place_map_open).

const SEED: int = 0xca57
const CURSOR_STEPS: int = 14
const TRIAL: StringName = &"last_place_trial"


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Projectiles", "Hud"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	input.call("join", int(input.get("KEYBOARD")))
	input.call("add_virtual_device", 1)
	var flow: Node = root.get_node("Flow")
	flow.set("run_id_to_play", TRIAL)
	seed(SEED)
	if not flow.call("start_run", 0):
		fail("the trial did not start")
		return
	await settle()
	var biome: BiomeWorld = flow.get("biome") as BiomeWorld
	var joins: WorldJoins = flow.get("world_joins") as WorldJoins
	var life: RoomLife = flow.get("life") as RoomLife
	var door: int = -1
	for bridge in biome.map.bridges():
		if joins.door_room in [biome.map.end_room(bridge, 0), biome.map.end_room(bridge, 1)] and mini(biome.map.end_room(bridge, 0), biome.map.end_room(bridge, 1)) == biome.map.first_room(joins.bosses.last):
			door = bridge
	var near_end: int = 0 if biome.map.end_room(door, 0) != joins.door_room else 1
	var near: int = biome.map.end_room(door, near_end)
	# The boss before the doorstep is down, one outside stands.
	var before: int = joins.bosses.rooms[joins.bosses.places.find(joins.bosses.last) - 1]
	life.set_flag(before, RoomLife.ENTERED, true)
	life.set_flag(before, RoomLife.CLEARED, true)
	flow.call("_follow_joins")
	var mouth: Rect2 = biome.mouth_rect(door, near_end)
	Actor.set_place_of(flow.call("get_wizard", 0) as Actor, mouth.get_center() + Vector2(-10, 50))
	# The far move's loading screen first.
	await settle(400)
	await shot("last_place_shut")
	# Every room but the last place's on the map.
	for room in biome.map.first_room(joins.bosses.last):
		(flow.get("party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	flow.call("_tell_seen", false)
	await settle(120)
	await _map_shot("last_place_map_shut")
	for at in joins.bosses.rooms.size():
		if joins.bosses.places[at] != joins.bosses.last:
			life.set_flag(joins.bosses.rooms[at], RoomLife.CLEARED, true)
	flow.call("_follow_joins")
	await settle(200)
	await shot("last_place_open")
	# In the flap, a second wizard still on the mat: the door counts them, then the hall is next, with the pair in it.
	Actor.set_place_of(flow.call("get_wizard", 1) as Actor, mouth.get_center() + Vector2(60, 60))
	Actor.set_place_of(flow.call("get_wizard", 0) as Actor, mouth.get_center() + Vector2(0, -8))
	await settle(40)
	await shot("last_place_in_the_flap")
	Actor.set_place_of(flow.call("get_wizard", 1) as Actor, mouth.get_center() + Vector2(0, -20))
	Actor.set_place_of(flow.call("get_wizard", 0) as Actor, mouth.get_center() + Vector2(0, -24))
	await settle(90)
	await shot("last_place_hall")
	for room in biome.map.rooms():
		if biome.map.biome_of(room) == joins.bosses.last:
			(flow.get("party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	flow.call("_tell_seen", false)
	await _map_shot("last_place_map_open")
	flow.call("stop_run")
	await settle(5)


func _map_shot(name: String) -> void:
	await _tap_map()
	await settle(60)
	# The cursor from the start room to the far end, where the last place is.
	for step in CURSOR_STEPS:
		await _tap(KEY_D)
	await settle(60)
	await shot(name)
	await _tap_map()
	await settle(30)


func _tap_map() -> void:
	await _tap(KEY_M)


func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await settle(3)
