extends "res://tests/support/screenshot.gd"
## Screenshots of the pad routing pass (hud/panels/panels.gd `take_owner`; the owner, 2026-12-16: "make
## them easier to navigate using a controller"), in the hub, P1 on the keyboard and P2 on a pad:
##
## - `pad_routing_notes`: P1 on the online altar, P2 with an offer rolled while away: each is told what
##   A does under its corner panel ("F Play online", "A Open reward"), where nothing in the world says it;
## - `pad_routing_pad_line`: the pad line while P2's pad is unplugged, how to go on in glyphs (the pad's
##   join and the keyboard's), and "P1 has the menu" under it (another seat pressed Start).

const InputManagerScript := preload("res://core/input/input_manager.gd")


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	input.call("join", InputManagerScript.KEYBOARD)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	input.call("add_virtual_device", 1)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 1) != null):
		fail("the pad seat did not join")
		return
	await settle(30)
	events.emit_signal("altar_changed", 0b01)
	var choices: Array[Dictionary] = [{"kind": &"coin", "id": &"coin", "count": 5, "name": "5 coins", "icon": null}]
	events.emit_signal("rewards_waiting_changed", 1, [{"offer": 90, "here": false, "lying": false, "choices": choices}] as Array[Dictionary])
	await settle(30)
	await shot("pad_routing_notes")
	var hud: Node = root.get_node("Hud")
	var line: Control = hud.call("get_pad_line") as Control
	line.call("show_seats", 0b10)
	line.call("tell_menu_owner", 0)
	await settle(20)
	var image: Image = await grab()
	save_crop(image, Vector2(640.0, 96.0), "pad_routing_pad_line", Vector2i(240, 90), 2)
	save(image, "pad_routing_pad_line_screen")
	line.call("show_seats", 0)
