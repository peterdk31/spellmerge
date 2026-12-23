extends "res://tests/support/screenshot.gd"
## Screenshots of a chamber run's doors (docs/milestones/chamber-runs.md, CH1d): a cleared fight's room with
## its two lit doors (chamber_doors_lit); a vote under way, three of four at the doors, the leading one's
## count half run (chamber_doors_vote); the same doors shut in the fight (chamber_doors_shut).

const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const DOOR_A: int = 1
const DOOR_B: int = 2


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	for seat in 4:
		input.call("add_virtual_device", seat)
	# The start room, a fight whose two doors lead to a shop and a fight.
	var map: ChamberMap = ChamberMaps.made(
		[&"crypt_start", &"arena_05", &"crypt_shop", &"arena_05"] as Array[StringName],
		[&"start", &"fight", &"shop", &"fight"] as Array[StringName],
		[Vector2i(0, 1), Vector2i(1, 2), Vector2i(1, 3)] as Array[Vector2i])
	var problems: PackedStringArray = ChamberMaps.problems(root.get_node("Registry"), map)
	if not problems.is_empty() or not flow.call("start_biome", 0, map, ChamberMaps.fights(map, [&"ember_imp"] as Array[StringName])):
		fail("the chamber run did not start: %s" % [problems])
		return
	await settle()
	var doors: ChamberDoors = flow.get("chamber_doors") as ChamberDoors
	_stand(flow, [doors.zone_of(0).get_center()], 4)
	await settle(200)
	if doors.room != 1:
		fail("the party did not move on")
		return
	var a: Vector2 = doors.zone_of(DOOR_A).get_center()
	var b: Vector2 = doors.zone_of(DOOR_B).get_center()
	var middle: Vector2 = (a + b) * 0.5 - Vector2(72.0, -20.0)
	_stand(flow, [middle, middle + Vector2(24.0, 0.0), middle + Vector2(0.0, 24.0), middle + Vector2(24.0, 24.0)], 4)
	await settle(60)
	await shot("chamber_doors_shut")
	flow.call("stand_all_now")
	for enemy: Node in (flow.get("_enemies") as Array).duplicate():
		(enemy as Actor).die(-1)
	await settle(150)
	await shot("chamber_doors_lit")
	_stand(flow, [a, a + Vector2(0.0, 18.0), b, b + Vector2(-140.0, 110.0)], 4)
	await settle(230)
	await shot("chamber_doors_vote")


## The first `count` seats' wizards at `places` (the last for those over).
func _stand(flow: Node, places: Array, count: int) -> void:
	for seat in count:
		(flow.call("get_wizard", seat) as Actor).set_place(places[mini(seat, places.size() - 1)] + (Vector2(float(seat) * 4.0, 0.0) if places.size() == 1 else Vector2.ZERO))
