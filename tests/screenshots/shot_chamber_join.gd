extends "res://tests/support/screenshot.gd"
## Screenshot of a new seat joining a chamber run midway, on the hand-made map
## (tests/support/hand_made_chambers.gd): the party stands past the start room, no wizard waits to be picked,
## and it comes in at once beside the party (the owner, 2026-12-30: chamber_join_arrived). With wizards to
## pick from: shot_join_run.gd.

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
	await settle(60)
	if flow.call("get_wizard", 1) == null:
		fail("the joiner did not come in at once")
		return
	await shot("chamber_join_arrived")
