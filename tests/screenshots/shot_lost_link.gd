extends "res://tests/support/screenshot.gd"
## A friend's machine whose link was lost (docs/milestones/online-runs.md, step 5), on made-up words from net/:
## `lost_link`, trying to get back in over the game that stands still; `lost_link_gone`, the way back gone;
## `lost_link_menu`, the main menu's offer to join again; and at the host's `lost_link_kept`, the selector of a player
## who comes meanwhile, on a wizard kept for its own player.

const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const EventsScript := preload("res://core/events/events.gd")


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Registry", "Hud", "Tick"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var events: EventsScript = EventBus.of(root)
	input.call("join", int(input.get("KEYBOARD")))
	for seat in [1, 2]:
		input.call("add_virtual_device", seat)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	if not flow.call("start_biome", 0, BiomeMaps.split(root.get_node("Registry")), fights):
		fail("the biome did not start")
		return
	await settle(20)
	for seat in [1, 2]:
		input.call("leave", seat)
	await settle(60)
	events.wizard_keep_requested.emit(0, 2, 3600)
	await settle(2)
	input.call("add_virtual_device", 1)
	await settle(30)
	input.call("send_virtual", 1, &"move_right", 1.0)
	await settle(3)
	input.call("send_virtual", 1, &"move_right", 0.0)
	await settle(30)
	await shot("lost_link_kept")
	input.call("leave", 1)
	await settle(30)
	events.online_changed.emit(EventsScript.ONLINE_RETURNING, "", &"", {})
	await settle(40)
	await shot("lost_link")
	events.online_changed.emit(EventsScript.ONLINE_WAY_LOST, "", OnlineWhy.NO_ROOM, {OnlineWhy.ROOM: "K7RMX"})
	await settle(60)
	await shot("lost_link_gone")
	events.online_changed.emit(EventsScript.ONLINE_ENDED, "", &"", {})
	events.main_menu_requested.emit(0)
	events.online_way_back_told.emit(true)
	await settle(60)
	await shot("lost_link_menu")
