extends "res://tests/support/screenshot.gd"
## Joining a run that is going (the owner, 2026-12-30): four played, three left, and two press to join again in
## the middle of a fight. Shots: `join_run_one`, seat 1 choosing in its corner, its own wizard first;
## `join_run_scroll`, sliding on to the next; `join_run_two`, seat 2 choosing too, a hurt wizard and a downed one;
## `join_run_in`, seat 1's pick come in beside the one who plays.

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const FOES: Array[StringName] = [&"ember_imp", &"ember_imp", &"crypt_mite", &"crypt_mite"]


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Registry", "Hud", "Tick"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	input.call("join", int(input.get("KEYBOARD")))
	for seat in [1, 2, 3]:
		input.call("add_virtual_device", seat)
	var map: BiomeMap = BiomeMaps.split(root.get_node("Registry"))
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	fights[1].enemies = FOES
	if not flow.call("start_biome", 0, map, fights):
		fail("the biome did not start")
		return
	await settle(20)
	(flow.call("get_wizard", 2) as Actor).health.reset(34.0)
	(flow.call("get_wizard", 3) as Actor).health.take(10000.0)
	await settle(4)
	for seat in [1, 2, 3]:
		input.call("leave", seat)
	await settle(10)
	var wizard := flow.call("get_wizard", 0) as Actor
	wizard.health.hold(true)
	wizard.set_local_place((flow.get("biome") as BiomeWorld).room_rect(1).get_center())
	await settle(60)
	input.call("add_virtual_device", 1)
	await settle(30)
	if flow.call("get_wizard", 1) != null:
		fail("seat 1 did not choose")
		return
	await shot("join_run_one")
	input.call("send_virtual", 1, &"move_right", 1.0)
	await settle(4)
	input.call("send_virtual", 1, &"move_right", 0.0)
	save(await grab(), "join_run_scroll")
	input.call("add_virtual_device", 2)
	await settle(30)
	input.call("send_virtual", 2, &"move_right", 1.0)
	await settle(3)
	input.call("send_virtual", 2, &"move_right", 0.0)
	await settle(20)
	await shot("join_run_two")
	input.call("send_virtual", 1, &"accept", 1.0)
	await settle(3)
	input.call("send_virtual", 1, &"accept", 0.0)
	await settle(50)
	if flow.call("get_wizard", 2) == null:
		fail("the wizard picked is not there")
		return
	await shot("join_run_in")
