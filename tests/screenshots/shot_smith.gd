extends "res://tests/support/screenshot.gd"
## Screenshots of the Staffsmith's menu (docs/milestones/staffsmith.md) in the hub: the staffs on the rack (smith_staffs), a
## staff's places (smith_sheet), the icons running past as a card is drawn (smith_draw), the card that came
## (smith_drawn), a boss's staff he won't touch (smith_fixed), and two players at him at once (smith_two).

const PREFIX: String = "user://shot_smith_slot_"
const SLOT: int = 0
## The staffs hung: an id, its name, its slots and mana, and its built-in cards.
const HUNG: Array = [
	[&"moon", "Mighty Moon staff", 16, 450.0, [&"homing", &"plus_two"]],
	[&"star", "Quick Star staff", 12, 220.0, []],
	[&"curl", "Deep Curl staff", 25, 700.0, [&"fire", &"echo", &"bigger", &"frost", &"overcharge"]],
]


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Hud", "Events", "Registry"]):
		return
	# Nothing is drawn while it only waits (--fixed-fps 60 keeps the game's time).
	RenderingServer.render_loop_enabled = false
	var flow: Node = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	var slots := SaveSlots.new(PREFIX)
	slots.delete(SLOT)
	slots.create(SLOT)
	_fill(slots.open(SLOT))
	(root.get_node("Hud").get("_save_keeper") as Node).set("slots", slots)
	root.get_node("Run").set("slots", slots)
	for seat in 2:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	events.save_slot_chosen.emit(SLOT)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(60)
	_stand(flow, 0)
	await settle(5)
	await _press(&"take")
	await _shoot("smith_staffs", 30)
	await _press(&"accept")
	await _shoot("smith_sheet", 30)
	await _press(&"move_down")
	await _press(&"move_down")
	await _press(&"accept")
	await _shoot("smith_draw", 14)
	await _shoot("smith_drawn", 120)
	await _press(&"back")
	await _press(&"move_up")
	await _press(&"accept")
	await _shoot("smith_fixed", 30)
	await _press(&"back")
	_stand(flow, 1)
	await _press(&"take", 1)
	await _press(&"accept", 1)
	await _shoot("smith_two", 40)
	slots.delete(SLOT)


func _fill(save_file: SaveFile) -> void:
	for at in HUNG.size():
		var kept := KeptStaff.new()
		kept.id = HUNG[at][0]
		kept.numbers = StaffNumbers.new()
		kept.run_seed = at + 1
		kept.numbers.name = HUNG[at][1]
		kept.numbers.slots = HUNG[at][2]
		kept.numbers.max_mana = HUNG[at][3]
		for card: StringName in HUNG[at][4]:
			kept = kept.opened(card, 40)
		save_file.hang_staff(kept)
	save_file.hang_staff(KeptStaff.given(root.get_node("Registry").call("get_resource", &"wizard", &"wellspring") as StaffBase))
	save_file.beat_boss(5, &"old_broom", 900, 1)


## Seat `seat`'s wizard walks up to him.
func _stand(flow: Node, seat: int) -> void:
	var smith: SmithFigure = (root.get_node("Feel").call("smith_looks") as SmithLooks).figure()
	Actor.set_local_place_of(flow.call("get_wizard", seat) as Node2D, smith.position + Vector2(-30.0 + 50.0 * seat, 24.0))


func _shoot(name: String, frames: int) -> void:
	await settle(maxi(frames - 5, 1))
	RenderingServer.render_loop_enabled = true
	await settle(5)
	await shot(name)
	RenderingServer.render_loop_enabled = false


func _press(action: StringName, seat: int = 0) -> void:
	root.get_node("PlayerInput").call("send_virtual", seat, action, 1.0)
	await settle(2)
	root.get_node("PlayerInput").call("send_virtual", seat, action, 0.0)
	await settle(2)
