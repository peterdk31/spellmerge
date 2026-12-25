extends "res://tests/support/screenshot.gd"
## Screenshots of the Equipment panel (hud/menus/equipment/; the owner's B3, 2026-12-21), in the hub
## with ordinary staffs (`tests/support/equipment_save.gd`): one player, the panel centred:
## the cursor on RB's staff (equipment_one_player); A on RB, the bag's staffs lit and the rest dimmed
## (equipment_slot_chosen); the cursor on the Swift Moon staff, compared with RB's (equipment_pick); item
## first, the Keen Crystal staff carried onto RT (equipment_carry); the cursor on a sigil socket of RB's
## staff (equipment_sigils); a worn relic's popover offering Drop (equipment_drop_relic); the bag's cards
## and currency, the cursor on a card (equipment_bag); a staff dragged with the mouse onto LB
## (equipment_drag); a quarter at Large text (equipment_large); then two players and four, each panel in
## its corner (equipment_two_players, equipment_four_players).

const EquipmentSave := preload("res://tests/support/equipment_save.gd")

var _input: Node = null
var _hud: Node = null
var _flow: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	_flow = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	_input.call("add_virtual_device", 0)
	_flow.set(&"mode", &"hub")
	if not bool(_flow.call("start_run", 0, EquipmentSave.party())):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	EquipmentSave.fill((_flow.call("get_wizard", 0) as Actor).inventory, registry)
	await settle(20)
	var panel: Node = _hud.call("get_equipment", 0)
	tap(0, &"inventory")
	if not await wait_for(func() -> bool: return panel.call("is_open")):
		fail("the Equipment panel did not open")
		return
	await settle(12)
	await shot("equipment_one_player")
	# Slot first: A on RB.
	await _press(0, &"accept")
	await settle(12)
	await shot("equipment_slot_chosen")
	await _to_cell_of(0, "id", &"moon")
	await settle(12)
	await shot("equipment_pick")
	await _press(0, &"back")
	# Item first: the Keen Crystal staff carried onto RT.
	await _to_cell_of(0, "id", &"crystal")
	await _press(0, &"accept")
	panel.call("focus_key", "hand1")
	await settle(12)
	await shot("equipment_carry")
	await _press(0, &"back")
	panel.call("focus_key", "socket0_1")
	await settle(12)
	await shot("equipment_sigils")
	panel.call("focus_key", "relic0")
	await settle(12)
	await shot("equipment_drop_relic")
	await _to_cell_of(0, "id", &"homing")
	await settle(12)
	await shot("equipment_bag")
	# The mouse: a press on the Swift Moon staff, dragged onto LB (not let go).
	await _to_cell_of(0, "id", &"moon")
	var from: Rect2 = panel.call("rect_of", panel.call("cursor"))
	panel.call("press_mouse", MOUSE_BUTTON_LEFT, from.get_center())
	panel.call("point", (panel.call("rect_of", "hand2") as Rect2).get_center())
	await settle(12)
	await shot("equipment_drag")
	await _press(0, &"back")
	await _press(0, &"inventory")
	await settle(8)
	# Two players.
	_input.call("add_virtual_device", 1)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 1) != null):
		fail("the second wizard did not come")
		return
	EquipmentSave.fill((_flow.call("get_wizard", 1) as Actor).inventory, registry)
	await settle(30)
	for seat in 2:
		tap(seat, &"inventory")
	if not await wait_for(func() -> bool: return range(2).all(func(seat: int) -> bool: return _hud.call("get_equipment", seat).call("is_open"))):
		fail("the two Equipment panels did not open")
		return
	await settle(4)
	_hud.call("get_equipment", 0).call("focus_key", "hand0")
	await _press(0, &"accept")
	await _to_cell_of(0, "id", &"moon")
	await _to_cell_of(1, "id", &"spark_ward")
	await _press(1, &"accept")
	_hud.call("get_equipment", 1).call("focus_key", "relic0")
	await settle(12)
	await shot("equipment_two_players")
	# Large text in a quarter.
	EventBus.of(root).text_size_changed.emit(TextSize.LARGE)
	await settle(12)
	await shot("equipment_large")
	EventBus.of(root).text_size_changed.emit(TextSize.NORMAL)
	await _press(0, &"back")
	await _press(1, &"back")
	for seat in 2:
		tap(seat, &"inventory")
	await settle(8)
	# Four players.
	for seat in range(2, 4):
		_input.call("add_virtual_device", seat)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null):
		fail("the other wizards did not come")
		return
	for seat in range(2, 4):
		EquipmentSave.fill((_flow.call("get_wizard", seat) as Actor).inventory, registry)
	await settle(30)
	for seat in 4:
		tap(seat, &"inventory")
	if not await wait_for(func() -> bool: return range(4).all(func(seat: int) -> bool: return _hud.call("get_equipment", seat).call("is_open"))):
		fail("the four Equipment panels did not open")
		return
	await settle(4)
	_hud.call("get_equipment", 0).call("focus_key", "hand0")
	await _press(0, &"accept")
	await _to_cell_of(0, "id", &"moon")
	await _to_cell_of(1, "id", &"crystal")
	await _press(1, &"accept")
	_hud.call("get_equipment", 1).call("focus_key", "hand1")
	_hud.call("get_equipment", 2).call("focus_key", "socket0_1")
	await _to_cell_of(3, "id", &"homing")
	await settle(12)
	await shot("equipment_four_players")
	for seat in 4:
		tap(seat, &"pause")
	await settle(8)
	_flow.call("stop_run")
	await create_timer(0.3).timeout


func _press(seat: int, action: StringName) -> void:
	tap(seat, action)
	await settle(2)


## Seat `seat`'s cursor onto the first bag cell whose `key` is `value` (fails the shot when none is).
func _to_cell_of(seat: int, key: String, value: Variant) -> void:
	if not await pick_inventory_row(seat, key, value):
		fail("P%d's bag holds no %s %s" % [seat + 1, key, value])
