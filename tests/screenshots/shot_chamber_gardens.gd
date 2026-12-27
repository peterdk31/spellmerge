extends "res://tests/support/screenshot.gd"
## The way from the Lost Shore into the castle gardens in the chamber run (content/runs/chambers.tres;
## docs/milestones/castle-gardens.md, "In the chamber runs"), walked by one wizard whose health holds, every
## foe before it felled at once: the Castaway's hall, its door on (chamber_gardens_door); the gardens' first
## room (chamber_gardens_arrival); each room of the level as the party stands in it
## (chamber_gardens_<row>_<room>). Another level's script says which it walks (`_level`, `_named`).

const FlowScript := preload("res://gameplay/flow/flow.gd")
const RUN: StringName = &"chambers"
const SEED: int = 11
## The run walked: that one from the level before on.
const SHORT: StringName = &"shot_chamber_level"

var _flow: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Rewards", "Frames"]):
		return
	settle_frames = 30
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_flow = root.get_node("Flow")
	SessionRules.machine().boss_intros = 0
	var short: RunDefinition = (root.get_node("Registry").call("get_resource", &"runs", RUN) as RunDefinition).copied()
	short.id = SHORT
	short.chambers = short.chambers.slice(_level() - 1, _level() + 1)
	root.get_node("Registry").call("add", &"runs", short)
	_flow.set("run_id_to_play", SHORT)
	seed(SEED)
	if not _flow.call("start_run", 0):
		fail("the run did not start")
		return
	await settle(120)
	var doors: ChamberDoors = _flow.get("chamber_doors") as ChamberDoors
	var map: ChamberMap = (_flow.get("biome") as BiomeWorld).map as ChamberMap
	if map == null:
		fail("no chamber map")
		return
	var first: int = map.first_room(1)
	while true:
		var here: int = doors.room
		if here >= first:
			_stand((_flow.get("biome") as BiomeWorld).room_rect(here).get_center() + Vector2(0.0, 60.0))
			await settle(100)
			await shot("%s_arrival" % _named() if here == first else "%s_%02d_%s" % [_named(), map.row_of(here), map.room_templates[here]])
		if not await _clear(here):
			fail("room %d (%s) was not cleared" % [here, map.room_templates[here]])
			return
		if map.leads_to(here).is_empty():
			await _at_the_end()
			break
		# Any door but the Magician's: his room is no fight.
		var way: int = doors.doors_here()[0]
		for door: int in doors.doors_here():
			if map.room_kinds[map.door_to(door)] != &"magician":
				way = door
				break
		if here == first - 1:
			await _at_the_door(doors, way, "door")
		elif here >= first:
			await _won(doors, way, map.row_of(here), map.room_templates[here])
		_stand(doors.zone_of(way).get_center())
		if not await wait_for(func() -> bool: return doors.room != here, 900):
			fail("the party did not leave room %d (%s)" % [here, map.room_templates[here]])
			return
		await settle(30)
	_flow.call("stop_run")
	await settle(4)


## The level's number in the run, and what its pictures are called.
func _level() -> int:
	return 3


func _named() -> String:
	return "chamber_gardens"


## The wizard a few steps before the door `way`, all of them on.
func _at_the_door(doors: ChamberDoors, way: int, named: String) -> void:
	var world := _flow.get("biome") as BiomeWorld
	_stand(doors.zone_of(way).get_center() - world.socket_way(doors.room, (world.map as ChamberMap).door_socket(way)) * 80.0)
	await settle(200)
	await shot("%s_%s" % [_named(), named])


## A room of the level is won, its doors on; `way` is the one taken next.
func _won(_doors: ChamberDoors, _way: int, _row: int, _room: StringName) -> void:
	pass


## The last boss fell.
func _at_the_end() -> void:
	pass


func _stand(at: Vector2) -> void:
	var wizard := _flow.call("get_wizard", 0) as Actor
	wizard.health.hold(true)
	wizard.set_place(at)


## Room `room` cleared, each foe felled as it stands.
func _clear(room: int) -> bool:
	var life: RoomLife = _flow.get("life") as RoomLife
	for _i in 200:
		if life.has(room, RoomLife.CLEARED):
			return true
		var foes: Array = _flow.get("_enemies")
		for at in range(foes.size() - 1, -1, -1):
			if at < foes.size() and is_instance_valid(foes[at]):
				var body := foes[at] as Actor
				if body != null and not body.is_dying():
					body.health.empty(0)
		await settle(10)
	return life.has(room, RoomLife.CLEARED)
