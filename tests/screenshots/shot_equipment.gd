extends "res://tests/support/screenshot.gd"
## Screenshots of the Equipment screen (hud/menus/equipment/; the owner, 2026-12-07), in the hub (the
## dev staffs, tests/support/dev_hub.gd): P1 alone, with two staffs, two sigils, three wards (two
## worn: every slot full) and potions in the bag, the screen over the whole view: the column alone
## (equipment_column), RB's list open on a
## bag staff with the popover comparing its base stats and showing "Equip + move cards" (equipment_staff), then on RT's staff, offered as a swap
## (equipment_hand_swap), a full relic slot's list with the card
## saying what it swaps out (equipment_relic_swap), RB's staff's sigil socket listing the sigils
## (equipment_sigils), a quick slot's list of potions (equipment_quick), the staff list at Large text
## (equipment_large); then four players, each screen in its quarter (equipment_quarters).

const DevHub := preload("res://tests/support/dev_hub.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const WARDS: Array[StringName] = [&"ember_ward", &"rime_ward", &"spark_ward"]

var _input: Node = null
var _hud: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	_events = EventBus.of(root)
	var flow: Node = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	_input.call("add_virtual_device", 0)
	if not DevHub.start(flow, registry):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	_fill((flow.call("get_wizard", 0) as Actor).inventory, registry)
	await settle(10)
	var screen: Node = _hud.call("get_equipment", 0)
	tap(0, &"inventory")
	if not await wait_for(func() -> bool: return screen.call("is_open")):
		fail("the Equipment screen did not open")
		return
	# The column, RB's row focused: the action row offers what does something there (RT / LT: Staffs).
	await settle(12)
	await shot("equipment_column")
	# RB's list, the bag's first staff picked.
	await _press(0, &"accept")
	await settle(12)
	await shot("equipment_staff")
	# RT's staff, offered as a swap (the owner, 2026-12-07: "offer swaps"), its row marked with RT.
	for _step in 2:
		await _press(0, &"quick_down")
	await settle(10)
	await shot("equipment_hand_swap")
	await _press(0, &"back")
	# LT's staff taken off (its list's Empty), then its list again over the empty slot (the owner,
	# 2026-12-21: never "hand"): the row "Empty slot", the list "Choose a staff for LT".
	await _go(0, 4, 0)
	await _press(0, &"accept")
	await _press(0, &"quick_up")
	await _press(0, &"accept")
	await settle(12)
	await _press(0, &"accept")
	await settle(12)
	await shot("equipment_empty_slot")
	await _press(0, &"back")
	# The relic slots (row 5): the first, full.
	await _go(0, 5, 0)
	await _press(0, &"accept")
	await settle(12)
	await shot("equipment_relic_swap")
	await _press(0, &"back")
	# RB's staff's empty sigil socket.
	await _go(0, 1, 1)
	await _press(0, &"accept")
	await settle(12)
	await shot("equipment_sigils")
	await _press(0, &"back")
	# The quick slots (row 6): the left arm.
	await _go(0, 6, 3)
	await _press(0, &"accept")
	await settle(12)
	await shot("equipment_quick")
	await _press(0, &"back")
	# Large text, RB's list again.
	_events.text_size_changed.emit(TextSize.LARGE)
	await _go(0, 1, 0)
	await _press(0, &"accept")
	await settle(12)
	await shot("equipment_large")
	_events.text_size_changed.emit(TextSize.NORMAL)
	await _press(0, &"back")
	await _press(0, &"back")
	await settle(8)
	# Four players, each screen in its quarter.
	for index in range(1, 4):
		_input.call("add_virtual_device", index)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 3) != null):
		fail("the other three wizards did not come")
		return
	for index in range(1, 4):
		_fill((flow.call("get_wizard", index) as Actor).inventory, registry)
	await settle(30)
	for index in 4:
		tap(index, &"inventory")
	if not await wait_for(func() -> bool: return range(4).all(func(index: int) -> bool: return _hud.call("get_equipment", index).call("is_open"))):
		fail("the four Equipment screens did not all open")
		return
	await settle(4)
	await _press(0, &"accept")
	await _go(1, 5, 1)
	await _press(1, &"accept")
	await _go(2, 1, 1)
	await _press(2, &"accept")
	await _go(3, 6, 0)
	await settle(12)
	await shot("equipment_quarters")
	for index in 4:
		tap(index, &"pause")
	await settle(8)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## The bag the shots show: two staffs, two sigils, three wards (the first two worn), potions (each bound to an
## arm as it is taken).
func _fill(inventory: Inventory, registry: Node) -> void:
	for id: StringName in [&"crystal", &"moon"]:
		var staff: StaffBase = registry.call("get_resource", &"wizard", id) as StaffBase
		if staff != null:
			inventory.add(ItemStack.of_staff(staff, [&"bolt", &"plus_two"] as Array[StringName]))
	inventory.registry = registry as RegistryScript
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 1))
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_on_kill", 1))
	var relics: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	for id: StringName in inventory.worn_relics():
		if id != &"":
			inventory.take(relics, id, inventory.count_of(relics, id))
	for id: StringName in WARDS:
		inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"vigor", 1))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"small_healing", 3))


func _press(seat: int, action: StringName) -> void:
	tap(seat, action)
	await settle(2)


## Seat `seat`'s focus to slot `col` of row `row`, by the d-pad.
func _go(seat: int, row: int, col: int) -> void:
	var screen: Node = _hud.call("get_equipment", seat)
	var first: Dictionary = (screen.call("rows")[row] as Array)[0]
	for _step in 10:
		var at: Dictionary = screen.call("focused_slot")
		if at.get("kind") == first.get("kind") and at.get("at") == first.get("at"):
			break
		await _press(seat, &"quick_down")
	for _step in 6:
		await _press(seat, &"quick_left")
	for _step in col:
		await _press(seat, &"quick_right")
