extends "res://tests/support/screenshot.gd"
## Screenshots of a seat joining a chamber run midway (docs/milestones/chamber-runs.md, CH1e), on the
## hand-made map (tests/support/hand_made_chambers.gd): it joins as the party stands past the start room,
## its corner panel saying it comes in with the next room (chamber_join_waits); then beside the party in
## that room, in play (chamber_join_arrived).

const ChamberMaps := preload("res://tests/support/hand_made_chambers.gd")


## Seat 0's wizard to door `door`; true once the party's room is `room`.
func _through(flow: Node, door: int, room: int) -> bool:
	var doors: ChamberDoors = flow.get("chamber_doors")
	Actor.set_place_of(flow.call("get_wizard", 0) as Node2D, doors.zone_of(door).get_center())
	for _i in 60:
		await settle(5)
		if doors.room == room:
			return true
	fail("the party did not come to room %d" % room)
	return false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Hud"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	input.call("join", int(input.get("KEYBOARD")))
	var map: ChamberMap = ChamberMaps.forked()
	if not flow.call("start_biome", 0, map, ChamberMaps.fights(map, [&"ember_imp"] as Array[StringName])):
		fail("the run did not start")
		return
	await settle()
	if not await _through(flow, ChamberMaps.TO_SHOP, ChamberMaps.SHOP):
		return
	await settle(60)
	input.call("add_virtual_device", 1)
	await settle(20)
	if flow.call("get_wizard", 1) != null:
		fail("the joiner got a wizard at once")
		return
	await shot("chamber_join_waits")
	if not await _through(flow, ChamberMaps.SHOP_ON, ChamberMaps.BOSS):
		return
	await settle(60)
	if flow.call("get_wizard", 1) == null:
		fail("the joiner did not arrive")
		return
	await shot("chamber_join_arrived")
