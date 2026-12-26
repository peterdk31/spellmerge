extends "res://tests/support/screenshot.gd"
## Screenshots of a world's last place (the wizard's castle CS8b; gameplay/flow/README.md, "The last
## place"), in the trial run that has one (`last_place_trial`).
##
## Shots: P1 before its door, sealed while bosses outside it stand (last_place_shut), and the Y map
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
	for join in joins.joins():
		if joins.is_last_door(join):
			door = joins.bridges[join]
	var near_end: int = 0 if biome.map.biome_of(biome.map.end_room(door, 0)) != joins.bosses.last else 1
	var near: int = biome.map.end_room(door, near_end)
	# The boss in the hall before the door is down (its fight would shut the hall), one outside stands.
	life.set_flag(near, RoomLife.ENTERED, true)
	life.set_flag(near, RoomLife.CLEARED, true)
	var mouth: Rect2 = biome.mouth_rect(door, near_end)
	Actor.set_place_of(flow.call("get_wizard", 0) as Actor, biome.room_rect(near).get_center().lerp(mouth.get_center(), 0.7))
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
	await settle(90)
	await shot("last_place_open")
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
