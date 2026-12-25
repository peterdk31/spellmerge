extends "res://tests/support/screenshot.gd"
## The way from the Lost Shore into the castle gardens in the chamber run (content/runs/chambers.tres;
## docs/milestones/castle-gardens.md, "In the chamber runs"), walked by one wizard whose health holds, every
## foe before it felled at once: the Castaway's hall, its door on (chamber_gardens_door); the gardens' first
## room (chamber_gardens_arrival); each room of the level as the party stands in it
## (chamber_gardens_<row>_<room>); the portal home in the Shears's hall (chamber_gardens_home).

const FlowScript := preload("res://gameplay/flow/flow.gd")
const RUN: StringName = &"chambers"
const SEED: int = 11
## The level's number in the run: its last.
const GARDENS: int = 3

var _flow: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Rewards", "Frames"]):
		return
	settle_frames = 30
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	_flow = root.get_node("Flow")
	_flow.set("run_id_to_play", RUN)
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
	var first: int = map.first_room(GARDENS)
	while true:
		var here: int = doors.room
		if here >= first:
			_stand((_flow.get("biome") as BiomeWorld).room_rect(here).get_center() + Vector2(0.0, 60.0))
			await settle(100)
			await shot("chamber_gardens_arrival" if here == first else "chamber_gardens_%02d_%s" % [map.depths[here] - map.depths[first], map.room_templates[here]])
		if not await _clear(here):
			fail("room %d (%s) was not cleared" % [here, map.room_templates[here]])
			return
		if map.leads_to(here).is_empty():
			await settle(240)
			await shot("chamber_gardens_home")
			break
		# Any door but the Magician's: his room is no fight.
		var way: int = doors.doors_here()[0]
		for door: int in doors.doors_here():
			if map.room_kinds[map.door_to(door)] != &"magician":
				way = door
				break
		if here == first - 1:
			_stand(doors.zone_of(way).get_center() - Vector2(80.0, 0.0))
			await settle(200)
			await shot("chamber_gardens_door")
		_stand(doors.zone_of(way).get_center())
		if not await wait_for(func() -> bool: return doors.room != here, 900):
			fail("the party did not leave room %d (%s)" % [here, map.room_templates[here]])
			return
		await settle(30)
	_flow.call("stop_run")
	await settle(4)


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
