extends "res://tests/support/screenshot.gd"
## Screenshots of the hub's rack (kept staffs KS4, docs/milestones/kept-staffs.md): seven staffs hanging with two wizards
## before it (rack_hub), a seat's menu there (rack_menu), a staff taken by each of two, their pips on the rack and the
## staffs in their hands (rack_taken), the run's first room with them along (rack_run), and the hub after it, all hanging
## again beside one sent home in that run and two bosses gave, told by the end panels (rack_end), coming down on their hooks (rack_arrives, a strip, row by row; rack_back).
## `-- --uniques`: every unique staff on it and nothing else, one picture (rack_uniques).

const PREFIX: String = "user://shot_rack_slot_"
const SLOT: int = 0
## The staffs hung: an id, its name, and its slots and mana.
const HUNG: Array = [
	[&"moon", "Mighty Moon staff", 16, 450.0], [&"star", "Quick Star staff", 12, 220.0], [&"crystal", "Old Crystal staff", 9, 160.0],
	[&"walking_stick", "", 4, 100.0], [&"curl", "Deep Curl staff", 21, 700.0], [&"star", "Bright Star staff", 14, 300.0],
]

const UNIQUES: Array[StringName] = [
	&"broomstick", &"last_word", &"beach_parasol", &"garden_shears", &"weathercock", &"crown", &"old_hat", &"good_leg", &"wellspring",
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
	var uniques_alone: bool = "--uniques" in OS.get_cmdline_user_args()
	for at in 0 if uniques_alone else HUNG.size():
		var kept := KeptStaff.new()
		kept.id = HUNG[at][0]
		kept.numbers = StaffNumbers.new()
		kept.found = StaffNumbers.new()
		kept.run_seed = at + 1
		kept.numbers.name = HUNG[at][1]
		kept.numbers.slots = HUNG[at][2]
		kept.numbers.max_mana = HUNG[at][3]
		save_file.hang_staff(kept)
	for id: StringName in UNIQUES if uniques_alone else ([&"wellspring", &"broomstick", &"last_word"] as Array[StringName]):
		save_file.hang_staff(_unique(id))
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
	if uniques_alone:
		await shot("rack_uniques")
		slots.delete(SLOT)
		return
	await shot("rack_hub")
	await _press(&"take")
	await settle(30)
	await shot("rack_menu")
	events.apply_command(&"rack_take_requested", [1, 4])
	await _press(&"accept")
	await settle(40)
	await shot("rack_taken")
	await _press(&"back")
	await _run_and_back(flow, events)
	slots.delete(SLOT)


func _press(action: StringName, seat: int = 0) -> void:
	root.get_node("PlayerInput").call("send_virtual", seat, action, 1.0)
	await settle(2)
	root.get_node("PlayerInput").call("send_virtual", seat, action, 0.0)


func _run_and_back(flow: Node, events: EventBus) -> void:
	var stone: Rect2 = HubRules.area_of((root.get_node("Registry").call("get_resource", &"rooms", &"hub") as RoomBase).places(), HubRules.ROLE_RUN_START)
	for seat in 2:
		Actor.set_local_place_of(flow.call("get_wizard", seat) as Node2D, stone.get_center() + Vector2(20.0 * seat - 10.0, 0.0))
	await settle(4)
	events.emit_signal("run_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"run" and flow.call("get_wizard", 0) != null, 1200):
		fail("the run did not start")
		return
	await settle(90)
	await shot("rack_run")
	var gone := KeptStaff.new()
	gone.id = &"crystal"
	gone.numbers = StaffNumbers.new()
	gone.numbers.name = "Hidden Crystal staff"
	gone.run_seed = 99
	events.staff_sent_home.emit(0, gone, null, (flow.call("get_wizard", 0) as Actor).place())
	# The run's last bosses fall: their staffs go straight home.
	for boss: StringName in [&"favourite", &"wizard"]:
		events.boss_beaten.emit(99, boss, 0, 0, Vector2.ZERO)
	await settle(150)
	for seat in 2:
		var health: Health = (flow.call("get_wizard", seat) as Actor).health
		health.take(health.max_health)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null, 1200):
		fail("no way back to the hub")
		return
	await settle(90)
	await shot("rack_end")
	for seat in 2:
		await _press(&"back", seat)
	await settle(20)
	var rack: Node2D = (flow.get("contents") as RoomContents).with_role(StaffRack.ROLE)[0]
	for seat in 2:
		Actor.set_local_place_of(flow.call("get_wizard", seat) as Node2D, Actor.local_place_of(rack) + Vector2(-34.0 + 60.0 * seat, 22.0))
	await settle(5)
	var images: Array[Image] = []
	for _frame in 8:
		await settle(13)
		images.append(crop_round(await grab(), on_screen(rack.global_position + Vector2(20.0, -20.0)), Vector2i(85, 36)))
	var one: Vector2i = images[0].get_size()
	var out := Image.create_empty(one.x * 2, one.y * 4, false, images[0].get_format())
	for at in images.size():
		out.blit_rect(images[at], Rect2i(Vector2i.ZERO, one), Vector2i(one.x * (at % 2), one.y * (at / 2)))
	save(out, "rack_arrives")
	await settle(60)
	print("SHOT: %d staffs on the rack" % (root.get_node("Feel").call("rack_looks") as RackLooks).hung())
	await shot("rack_back")


## A Wellspring as the game rolls them, always the same one.
func _unique(id: StringName) -> KeptStaff:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var dice := PackedFloat64Array()
	for die in StaffRoll.DICE:
		dice.append(rng.randf())
	return KeptStaff.of(StaffRoll.roll(root.get_node("Registry").call("get_resource", StaffRoll.FOLDER, id) as StaffRollRules, dice), 40)
