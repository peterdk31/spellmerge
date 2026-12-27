extends "res://tests/support/screenshot.gd"
## The line at the door to the Favourite's fight while the wizard is awake (docs/milestones/wizard-boss.md): two wizards
## at the doorway to its gate in the world (last_door_line_world) and at the last door of a chamber run (last_door_line_chambers).

const SEED: int = 0xca57

var _flow: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	SessionRules.machine().boss_intros = 0
	_flow = root.get_node("Flow")
	var meta := RunMeta.everything()
	meta.add(RunMeta.DEEDS, &"favourite_downed")
	root.get_node("Frames").call("hold_meta", meta)
	for seat in 2:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	await _in(&"crypt", _to_the_gate, "last_door_line_world")
	await _in(&"chambers", _to_the_last_door, "last_door_line_chambers")


func _in(run: StringName, way: Callable, named: String) -> void:
	_flow.set("run_id_to_play", run)
	seed(SEED)
	if not bool(_flow.call("start_run", 0)) or not await wait_for(func() -> bool: return _wizard(1) != null and not _wizard(1).is_spawning(), 1200):
		fail("no run")
		return
	for seat in 2:
		_wizard(seat).health.invincible = true
	await way.call()
	# The loading cover lifts first.
	await settle(420)
	await shot(named)


func _wizard(seat: int) -> Actor:
	return _flow.call("get_wizard", seat) as Actor


func _to_the_gate() -> void:
	var world: BiomeWorld = _flow.get("biome") as BiomeWorld
	var gates: GatherDoors = _flow.get("gates") as GatherDoors
	var life: RoomLife = _flow.get("life") as RoomLife
	var last: int = world.map.room_templates.find(&"wizards_room")
	for room: int in (_flow.get("world_joins") as WorldJoins).bosses.rooms:
		if room != last:
			life.set_flag(room, RoomLife.CLEARED, true)
	_flow.call("_follow_joins")
	var door: int = gates.door_rooms.find(last)
	var bridge: int = gates.door_bridges[door]
	var end: int = 1 - gates.door_ends[door]
	var mouth: Vector2 = world.mouth_rect(bridge, end).get_center()
	var way: Vector2 = world.socket_way(world.map.end_room(bridge, end), world.map.end_socket(bridge, end))
	for seat in 2:
		_wizard(seat).set_local_place(mouth - way * 120.0 + way.orthogonal() * 40.0 * (seat * 2 - 1))


## The party's room won as it is in play: every foe of it falls.
func _win_the_room(doors: ChamberDoors, life: RoomLife) -> void:
	var room: int = doors.room
	for at in 1500:
		if life.has(room, RoomLife.CLEARED):
			return
		_flow.call("stand_all_now")
		for foe: Variant in (_flow.get("_enemies") as Array).duplicate():
			if is_instance_valid(foe) and not (foe as Actor).is_dying():
				(foe as Actor).die(-1)
		await settle(1)
	fail("room %d is not won" % room)


func _to_the_last_door() -> void:
	var doors: ChamberDoors = _flow.get("chamber_doors") as ChamberDoors
	var map := (_flow.get("biome") as BiomeWorld).map as ChamberMap
	var life: RoomLife = _flow.get("life") as RoomLife
	while not map.is_end(map.door_to(doors.doors_here()[0])):
		await _win_the_room(doors, life)
		var to: int = map.door_to(doors.doors_here()[0])
		for seat in 2:
			_wizard(seat).set_place(doors.zone_of(doors.doors_here()[0]).get_center())
		if not await wait_for(func() -> bool: return doors.room == to, 600):
			fail("stuck in room %d" % doors.room)
			return
	await _win_the_room(doors, life)
	var zone: Vector2 = doors.zone_of(doors.doors_here()[0]).get_center()
	var inward: Vector2 = ((_flow.get("biome") as BiomeWorld).room_rect(doors.room).get_center() - zone).normalized()
	for seat in 2:
		_wizard(seat).set_place(zone + inward * 120.0 + Vector2(50.0 * (seat * 2 - 1), 0))
