extends "res://tests/support/screenshot.gd"
## Screenshots of a world's last place (the wizard's castle CS8b; gameplay/flow/README.md, "The last
## place"), in the trial run that has one (`last_place_trial`).
##
## Shots: P1 before its door, a dark skull a boss outside it (last_place_shut), and the Y map then, nothing
## behind the door (last_place_map_shut); half of them down, the newest flaring (last_place_flare), then
## at rest (last_place_half, last_place_map_half); the last one down, all blazing (last_place_blaze), and the
## door open (last_place_open), the row at a place of its own (last_place_own_spot), with the place on the map (last_place_map_open).

const SEED: int = 0xca57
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
	# The boss in the hall before the door is down (its fight would shut the hall).
	life.set_flag(near, RoomLife.ENTERED, true)
	life.set_flag(near, RoomLife.CLEARED, true)
	var mouth: Rect2 = biome.mouth_rect(door, near_end)
	Actor.set_place_of(flow.call("get_wizard", 0) as Actor, biome.room_rect(near).get_center().lerp(mouth.get_center(), 0.7))
	# The far move's loading screen first.
	await settle(400)
	# The first pictures with none down: that boss told as standing too.
	var bus: EventBus = flow.get("events") as EventBus
	var none := PackedByteArray()
	none.resize(joins.bosses.outside_down(life).size())
	bus.last_door_shown.emit(near, mouth, biome.socket_way(near, biome.map.end_socket(door, near_end)), none, true)
	# Every room but the last place's on the map.
	for room in biome.map.first_room(joins.bosses.last):
		(flow.get("party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	flow.call("_tell_seen", false)
	await settle(120)
	await shot("last_place_shut")
	await _map_shot("last_place_map_shut", near)
	# That boss told down as it is, so the next one's skull flares alone.
	bus.last_door_shown.emit(near, mouth, biome.socket_way(near, biome.map.end_socket(door, near_end)), joins.bosses.outside_down(life), true)
	var outside: Array[int] = []
	for at in joins.bosses.rooms.size():
		if joins.bosses.places[at] != joins.bosses.last:
			outside.append(joins.bosses.rooms[at])
	# The hall's own is down; a second falls, its skull lighting.
	for at in outside.size():
		if outside[at] == near:
			continue
		life.set_flag(outside[at], RoomLife.CLEARED, true)
		flow.call("_follow_joins")
		var down: int = 0
		for boss: int in outside:
			down += 1 if life.has(boss, RoomLife.CLEARED) else 0
		if down == outside.size():
			await settle(22)
			await shot("last_place_blaze")
		elif down == outside.size() / 2:
			await settle(14)
			await shot("last_place_flare")
		await settle(120)
		if down == outside.size() / 2:
			await shot("last_place_half")
			await _map_shot("last_place_map_half", near)
	await shot("last_place_open")
	# At a place of their own, as a room before the door may keep one (`BossSkulls.SPOT_GROUP`).
	var spot := Marker2D.new()
	spot.position = mouth.get_center() + Vector2(0.0, -40.0)
	spot.add_to_group(&"last_door_skulls")
	root.add_child(spot)
	await settle(30)
	await shot("last_place_own_spot")
	spot.queue_free()
	for room in biome.map.rooms():
		if biome.map.biome_of(room) == joins.bosses.last:
			(flow.get("party_map") as PartyMap).seen[room] = PartyMap.ENTERED
	flow.call("_tell_seen", false)
	await _map_shot("last_place_map_open", near)
	flow.call("stop_run")
	await settle(5)


## The large map with its cursor on room `room`.
func _map_shot(name: String, room: int) -> void:
	await _tap_map()
	await settle(60)
	(root.get_node("Flow").get("events") as EventBus).map_pick_changed.emit(0, room, PackedInt32Array([-1, -1, -1, -1]))
	await settle(90)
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
