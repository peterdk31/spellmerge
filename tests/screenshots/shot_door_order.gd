extends "res://tests/support/screenshot.gd"
## Screenshots of who is drawn over whom at a chamber run's doors (gameplay/feel/chamber_door_looks.gd,
## "Who is over whom"): a room of three doors, one up, one at the side and one down, its party's four
## wizards on, before and beside each lit door in turn (door_order_<way>), and its foes at a shut one
## (door_order_foes).

const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const ROOM: int = 2
const CROP := Vector2i(90, 64)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	for seat in 4:
		input.call("add_virtual_device", seat)
	var map: ChamberMap = ChamberMaps.made(
		[&"crypt_start", &"arena_05", &"arena_01", &"crypt_shop", &"arena_05", &"arena_05"] as Array[StringName],
		[&"start", &"chamber_cards", &"chamber_coins", &"shop", &"chamber_fire", &"chamber_staff"] as Array[StringName],
		[Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5)] as Array[Vector2i])
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.of([&"ember_imp", &"ember_imp", &"ember_imp"] as Array[StringName]) if room == ROOM else RoomFight.new())
	if not flow.call("start_biome", 0, map, fights):
		fail("the chamber run did not start")
		return
	await settle()
	var doors: ChamberDoors = flow.get("chamber_doors") as ChamberDoors
	for step in 2:
		var on: Vector2 = doors.zone_of(step).get_center()
		_stand(flow, [on, on, on, on])
		await settle(150)
	if doors.room != ROOM:
		fail("the party did not move on")
		return
	var here: PackedInt32Array = doors.doors_here()
	var foes: Array = (flow.get("_enemies") as Array).duplicate()
	var last: Rect2 = doors.zone_of(here[here.size() - 1])
	var inside: Vector2 = last.get_center() - _way(doors, here[here.size() - 1]) * 60.0
	_stand(flow, [inside, inside + Vector2(30.0, 0.0), inside - Vector2(30.0, 0.0), inside + Vector2(60.0, 0.0)])
	await settle(60)
	for n in foes.size():
		(foes[n] as Actor).set_place(last.get_center() + Vector2(24.0 * float(n) - 24.0, 8.0 * float(n)))
	await settle(2)
	await snap(last.get_center(), "door_order_foes", CROP, 2)
	flow.call("stand_all_now")
	for foe: Node in foes:
		(foe as Actor).die(-1)
	await settle(150)
	for door: int in here:
		var zone: Rect2 = doors.zone_of(door)
		var way: Vector2 = _way(doors, door)
		var side: Vector2 = Vector2(absf(way.y), absf(way.x))
		var lip: Vector2 = zone.get_center() + way * (absf(zone.size.dot(way)) * 0.5 - 2.0)
		# In the doorway, at each post, and one inside, off the door's floor, so the vote is not over at once.
		_stand(flow, [lip, lip + side * 24.0, lip - side * 24.0, zone.get_center() - way * 50.0])
		await settle(90)
		await snap(lip, "door_order_%s" % ("up" if way.y < 0.0 else ("down" if way.y > 0.0 else "side")), CROP, 2)


func _way(doors: ChamberDoors, door: int) -> Vector2:
	return (doors.get("_ways") as PackedVector2Array)[doors.doors_here().find(door)]


func _stand(flow: Node, places: Array) -> void:
	for seat in 4:
		(flow.call("get_wizard", seat) as Actor).set_place(places[seat])
