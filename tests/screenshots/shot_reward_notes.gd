extends "res://tests/support/screenshot.gd"
## Screenshots of A's notes ("Open reward") that hide nobody's face (hud/panels/boss_join_prompts.gd),
## four players in a crypt room, each with an offer left behind:
##
## - `reward_notes_group`: standing close together, as after a room is cleared;
## - `reward_notes_edges`: one at the picture's top and one at its bottom, two side by side.

## Each seat's place from the room's middle (world pixels).
const GROUP: Array[Vector2] = [Vector2(-20, 24), Vector2(-14, -16), Vector2(26, 20), Vector2(34, -20)]
const EDGES: Array[Vector2] = [Vector2(-40, -168), Vector2(-60, 0), Vector2(-20, 0), Vector2(40, 168)]


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Feel", "Events", "Registry"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	for seat in 4:
		input.call("add_virtual_device", seat)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 3) != null):
		fail("the hub did not start")
		return
	await settle(40)
	var middle: Vector2 = Actor.place_of(flow.call("get_wizard", 0) as Node2D)
	for seat in 4:
		events.emit_signal("rewards_waiting_changed", seat, [{"offer": 90 + seat, "here": false, "lying": false, "choices": [{"kind": &"coin", "id": &"coin", "count": 5, "name": "5 coins", "icon": null}] as Array[Dictionary]}] as Array[Dictionary])
	await _stand(flow, middle, GROUP)
	var image: Image = await grab()
	save(image, "reward_notes_group")
	save_crop(image, on_screen(middle) * float(image.get_width()) / root.get_visible_rect().size.x, "reward_notes_group_crop", Vector2i(200, 120), 3)
	await _stand(flow, middle, EDGES)
	await shot("reward_notes_edges")


func _stand(flow: Node, middle: Vector2, places: Array[Vector2]) -> void:
	for seat in 4:
		Actor.set_place_of(flow.call("get_wizard", seat) as Node2D, middle + places[seat])
	await settle(120)
