extends "res://tests/support/screenshot.gd"
## Screenshots of growing a staff at the hub's rack (kept staffs KS6, docs/milestones/kept-staffs.md): the staffs (grow_list), one's sheet
## (grow_sheet), a number just grown (grow_done), its damage and that grown (grow_damage, grow_damage_done), a unique one's sheet beside it for another player (grow_two), and the
## question before all is undone (grow_undo).

const PREFIX: String = "user://shot_grow_slot_"
const SLOT: int = 0
const HEARTWOOD: int = 540


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Hud", "Events", "Registry"]):
		return
	var flow: Node = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	var slots := SaveSlots.new(PREFIX)
	slots.delete(SLOT)
	slots.create(SLOT)
	var save_file: SaveFile = slots.open(SLOT)
	save_file.hang_staff(_staff(&"moon", "Mighty Moon staff", 16, 450.0, 60.0, 0.25, 2.4))
	save_file.hang_staff(_wellspring())
	save_file.beat_boss(7, &"shears", HEARTWOOD, 1)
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
	var rack: Node2D = (flow.get("contents") as RoomContents).with_role(StaffRack.ROLE)[0]
	for seat in 2:
		Actor.set_local_place_of(flow.call("get_wizard", seat) as Node2D, Actor.local_place_of(rack) + Vector2(-34.0 + 60.0 * seat, 22.0))
	await settle(60)
	await _press(&"take")
	await settle(30)
	await shot("grow_list")
	for action: StringName in [&"accept", &"move_down", &"move_down", &"move_down"]:
		await _press(action)
	await settle(30)
	await shot("grow_sheet")
	await _press(&"accept")
	await settle(6)
	await shot("grow_done")
	for action: StringName in [&"move_down", &"move_down"]:
		await _press(action)
	await settle(30)
	await shot("grow_damage")
	await _press(&"accept")
	await settle(6)
	await shot("grow_damage_done")
	for action: StringName in [&"take", &"move_down", &"accept"]:
		await _press(action, 1)
	await settle(30)
	await shot("grow_two")
	for action: StringName in [&"move_down", &"accept"]:
		await _press(action)
	await settle(30)
	await shot("grow_undo")
	slots.delete(SLOT)


func _staff(id: StringName, named: String, slots: int, mana: float, regen: float, cooldown: float, damage: float) -> KeptStaff:
	var kept := KeptStaff.new()
	kept.id = id
	kept.run_seed = slots
	var numbers: StaffNumbers = StaffNumbers.new()
	numbers.name = named
	numbers.slots = slots
	numbers.max_mana = mana
	numbers.mana_regen = regen
	numbers.cooldown = cooldown
	numbers.damage_mult = damage
	kept.numbers = numbers
	return kept


func _press(action: StringName, seat: int = 0) -> void:
	root.get_node("PlayerInput").call("send_virtual", seat, action, 1.0)
	await settle(3)
	root.get_node("PlayerInput").call("send_virtual", seat, action, 0.0)
	await settle(6)


## A Wellspring as the game rolls them, always the same one.
func _wellspring() -> KeptStaff:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var dice := PackedFloat64Array()
	for die in StaffRoll.DICE:
		dice.append(rng.randf())
	return KeptStaff.of(StaffRoll.roll(root.get_node("Registry").call("get_resource", StaffRoll.FOLDER, &"wellspring") as StaffRollRules, dice), 40)
