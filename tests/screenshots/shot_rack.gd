extends "res://tests/support/screenshot.gd"
## Screenshots of the hub's rack (kept staffs KS4, docs/milestones/kept-staffs.md): seven staffs hanging with two wizards
## before it (rack_hub), a seat's menu there (rack_menu), a staff taken by each of two, their pips on the rack and the
## staffs in their hands (rack_taken), and the run's first room with the staff along (rack_run).

const PREFIX: String = "user://shot_rack_slot_"
const SLOT: int = 0
## The staffs hung: an id, its name, and its slots and mana.
const HUNG: Array = [
	[&"moon", "Mighty Moon staff", 16, 450.0], [&"star", "Quick Star staff", 12, 220.0], [&"crystal", "Old Crystal staff", 9, 160.0],
	[&"walking_stick", "", 4, 100.0], [&"curl", "Deep Curl staff", 21, 700.0], [&"star", "Bright Star staff", 14, 300.0],
	[&"wellspring", "", 40, 400.0],
]


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Hud", "Events", "Registry"]):
		return
	var flow: Node = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	var slots := SaveSlots.new(PREFIX)
	slots.delete(SLOT)
	slots.create(SLOT)
	var save_file: SaveFile = slots.open(SLOT)
	for at in HUNG.size():
		var kept := KeptStaff.new()
		kept.id = HUNG[at][0]
		kept.numbers = StaffNumbers.new()
		kept.found = StaffNumbers.new()
		kept.run_seed = at + 1
		kept.numbers.name = HUNG[at][1]
		kept.numbers.slots = HUNG[at][2]
		kept.numbers.max_mana = HUNG[at][3]
		save_file.hang_staff(kept)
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
	var racks: Array[Node2D] = (flow.get("contents") as RoomContents).with_role(StaffRack.ROLE)
	if racks.is_empty():
		fail("no rack in the hub")
		return
	var at: Vector2 = Actor.local_place_of(racks[0])
	for seat in 2:
		Actor.set_local_place_of(flow.call("get_wizard", seat) as Node2D, at + Vector2(-34.0 + 60.0 * seat, 22.0))
	await settle(60)
	await shot("rack_hub")
	await _press(&"take")
	await settle(30)
	await shot("rack_menu")
	events.apply_command(&"rack_take_requested", [1, 4])
	await _press(&"accept")
	await settle(40)
	await shot("rack_taken")
	slots.delete(SLOT)


func _press(action: StringName) -> void:
	root.get_node("PlayerInput").call("send_virtual", 0, action, 1.0)
	await settle(2)
	root.get_node("PlayerInput").call("send_virtual", 0, action, 0.0)
