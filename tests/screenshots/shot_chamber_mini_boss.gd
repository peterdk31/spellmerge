extends "res://tests/support/screenshot.gd"
## Screenshots of a chamber level's mini boss (docs/milestones/chamber-runs.md, "The mini boss halfway"),
## two players: the shop before it, its one door's sign the mini boss's (chamber_mini_boss_door), and
## beside it a boss's, to be told apart (chamber_mini_boss_signs); the room as they arrive, the Bound
## Three with its bar (chamber_mini_boss_room); its foes down, a chest each and the doors on
## (chamber_mini_boss_chest).

const HandMade := preload("res://tests/support/hand_made_chambers.gd")
const MiniBossMap := preload("res://tests/support/mini_boss_chambers.gd")


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Rewards"]):
		return
	settle_frames = 30
	for seat in 2:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	var flow: Node = root.get_node("Flow")
	var map: ChamberMap = MiniBossMap.with_a_boss_beside()
	if not flow.call("start_biome", 0, map, MiniBossMap.fights(map)):
		fail("the chamber run did not start: %s" % [HandMade.problems(root.get_node("Registry"), map)])
		return
	await settle()
	var doors: ChamberDoors = flow.get("chamber_doors") as ChamberDoors
	_stand(flow, doors.zone_of(0).get_center() - Vector2(90.0, 0.0))
	await settle(150)
	await shot("chamber_mini_boss_signs")
	flow.call("stop_run")
	await settle(30)
	map = MiniBossMap.made()
	if not flow.call("start_biome", 0, map, MiniBossMap.fights(map)):
		fail("the chamber run did not start: %s" % [HandMade.problems(root.get_node("Registry"), map)])
		return
	await settle()
	_stand(flow, doors.zone_of(0).get_center())
	if not await wait_for(func() -> bool: return doors.room == MiniBossMap.SHOP, 300):
		fail("the party did not come to the shop")
		return
	await settle(120)
	_stand(flow, doors.zone_of(doors.doors_here()[0]).get_center() - Vector2(110.0, 0.0))
	await settle(90)
	await shot("chamber_mini_boss_door")
	_stand(flow, doors.zone_of(doors.doors_here()[0]).get_center())
	if not await wait_for(func() -> bool: return doors.room == MiniBossMap.MINI, 300):
		fail("the party did not come to the mini boss")
		return
	# Well into the room, so the picture holds it whole.
	_stand(flow, (flow.get("biome") as BiomeWorld).room_rect(MiniBossMap.MINI).get_center() - Vector2(60.0, 70.0))
	await settle(60)
	await shot("chamber_mini_boss_room")
	var life: RoomLife = flow.get("life") as RoomLife
	for _i in 30:
		if life.has(MiniBossMap.MINI, RoomLife.CLEARED):
			break
		for enemy: Node in (flow.get("_enemies") as Array).duplicate():
			var body := enemy as Actor
			if body != null and is_instance_valid(body) and not body.is_dying():
				body.health.empty(0)
		await settle(20)
	if not life.has(MiniBossMap.MINI, RoomLife.CLEARED):
		fail("the mini boss's room was not cleared")
		return
	await settle(150)
	await shot("chamber_mini_boss_chest")
	flow.call("stop_run")
	await settle(4)


func _stand(flow: Node, at: Vector2) -> void:
	for seat in 2:
		(flow.call("get_wizard", seat) as Actor).set_place(at + Vector2(float(seat) * 22.0 - 11.0, 0.0))
