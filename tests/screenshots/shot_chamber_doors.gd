extends "res://tests/support/screenshot.gd"
## Screenshots of a chamber run's doors (docs/milestones/chamber-runs.md, CH3), four players in a room of
## three doors: shut in its fight (chamber_doors_shut); lit as it is cleared (chamber_doors_lit); a vote
## under way, two at one door and one at another, the count half run (chamber_doors_vote), and held by a
## revive (chamber_doors_held); the party spread out over the room (chamber_doors_spread); and
## the held Y map in that room (chamber_map_open) and the large map, its line saying nobody teleports
## here (chamber_map_full); and the screen in four, every door's sign in each (chamber_doors_split).

const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")
const ROOM: int = 2


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	for seat in 4:
		input.call("add_virtual_device", seat)
	# The start room, a fight, then a fight for coins whose three doors lead to a shop, fire and a staff.
	var map: ChamberMap = ChamberMaps.made(
		[&"crypt_start", &"arena_05", &"arena_01", &"crypt_shop", &"arena_05", &"arena_05"] as Array[StringName],
		[&"start", &"chamber_cards", &"chamber_coins", &"shop", &"chamber_fire", &"chamber_staff"] as Array[StringName],
		[Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(2, 4), Vector2i(2, 5)] as Array[Vector2i])
	var problems: PackedStringArray = ChamberMaps.problems(root.get_node("Registry"), map)
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.of([&"ember_imp"] as Array[StringName]) if room == ROOM else RoomFight.new())
	if not problems.is_empty() or not flow.call("start_biome", 0, map, fights):
		fail("the chamber run did not start: %s" % [problems])
		return
	await settle()
	var doors: ChamberDoors = flow.get("chamber_doors") as ChamberDoors
	for step in 2:
		_stand(flow, [doors.zone_of(step).get_center()])
		await settle(150)
	if doors.room != ROOM:
		fail("the party did not move on")
		return
	var at: PackedVector2Array = PackedVector2Array()
	for door: int in doors.doors_here():
		at.append(doors.zone_of(door).get_center())
	print("doors at ", at)
	var middle: Vector2 = (at[0] + at[1] + at[2]) / 3.0
	_stand(flow, [middle])
	await settle(60)
	await shot("chamber_doors_shut")
	flow.call("stand_all_now")
	for enemy: Node in (flow.get("_enemies") as Array).duplicate():
		(enemy as Actor).die(-1)
	await settle(150)
	await shot("chamber_doors_lit")
	_stand(flow, [at[0], at[0] + Vector2(18.0, 0.0), at[1], middle])
	await settle(210)
	await shot("chamber_doors_vote")
	_stand(flow, [at[0], at[1], at[2], middle + Vector2(260.0, 0.0)])
	await settle(100)
	await shot("chamber_doors_spread")
	_stand(flow, [middle])
	await settle(60)
	# Only a seat played on this machine opens its map: the first holds the keyboard for it.
	var device: int = input.call("device_of", 0)
	_play_by(input, int(input.get("KEYBOARD")))
	_hold_map(input, true)
	await settle(40)
	var party_map: Node = root.get_node("Feel").call("party_map")
	if int(party_map.call("stage_of", 0)) == 0:
		fail("the map did not open")
	await shot("chamber_map_open")
	_hold_map(input, false)
	await settle(30)
	_hold_map(input, true)
	await settle(3)
	_hold_map(input, false)
	await settle(60)
	await shot("chamber_map_full")
	for down: bool in [true, false]:
		_key(input, KEY_E, down)
	await settle(30)
	_play_by(input, device)
	# (Parted past the room's edge: one picture holds the party in it.)
	root.get_node("Feel").call("set_split_mode", SplitScreenSetting.EQUAL)
	var room := Rect2(at[0], Vector2.ZERO).expand(at[1]).expand(at[2])
	var far := Vector2(330.0, 0.0)
	_stand(flow, [room.position + Vector2(30.0, 30.0), Vector2(room.end.x, room.position.y + 60.0) + far, Vector2(room.position.x + 30.0, room.end.y - 40.0), room.end + far - Vector2(0.0, 40.0)])
	await settle(150)
	await shot("chamber_doors_split")
	root.get_node("Feel").call("set_split_mode", SplitScreenSetting.DYNAMIC)
	# The fourth goes down by the two at the door: its revive holds the count.
	_stand(flow, [at[0], at[0] + Vector2(18.0, 0.0), at[1], at[0] + Vector2(34.0, 30.0)])
	await settle(120)
	var hurt := flow.call("get_wizard", 3) as Actor
	hurt.health.take(hurt.health.health + 100.0)
	await settle(50)
	await shot("chamber_doors_held")


## Each seat's wizard at its place of `places` (one place: all four round it).
func _stand(flow: Node, places: Array) -> void:
	for seat in 4:
		var near: Vector2 = Vector2(float(seat % 2) * 20.0 - 10.0, float(seat / 2) * 20.0 - 10.0) if places.size() == 1 else Vector2.ZERO
		(flow.call("get_wizard", seat) as Actor).set_place(places[mini(seat, places.size() - 1)] + near)


## Seat 0's device from now on, its wizard staying.
func _play_by(input: Node, device: int) -> void:
	(input.get("_devices") as Array)[0] = device


func _hold_map(input: Node, down: bool) -> void:
	_key(input, KEY_M, down)


func _key(input: Node, key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	press.pressed = down
	input.call("handle_event", press)
