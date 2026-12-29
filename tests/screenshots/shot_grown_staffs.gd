extends "res://tests/support/screenshot.gd"
## Screenshots of the staffs of a run's late places (the owner, 2026-12-29: "more than 12 slots should be ok later in a
## run"; `StaffGrowth`), in the hub with ordinary staffs (`tests/support/equipment_save.gd`): a staff of sixteen slots,
## all filled, on RB. One player: the corner panel (grown_panel, and enlarged: grown_panel_close), the Equipment panel
## on that staff (grown_equipment), the radial builder open on it (grown_builder), and the pick of three empty staffs a
## boss leaves (`BossStaffs`; grown_chest, the chest it lies in; grown_pick). Then the same for four players
## (grown_panel_four, ...) and for four at Large text (grown_panel_four_large, ...).

const EquipmentSave := preload("res://tests/support/equipment_save.gd")
const SLOTS: int = 16
const PLACE: int = 5
const CARDS: Array[StringName] = [&"fire", &"bolt", &"frost", &"nova", &"bolt", &"on_hit", &"bolt", &"void", &"beam", &"storm", &"bolt", &"pierce", &"bolt", &"chain", &"bolt", &"orbit"]
## The corner panel of P1 in the picture's 640x360, and half the crop round it.
const CORNER: Vector2 = Vector2(64, 52)
const HALF: Vector2i = Vector2i(64, 52)

var _input: Node = null
var _hud: Node = null
var _flow: Node = null
var _registry: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Rewards"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	_flow = root.get_node("Flow")
	_registry = root.get_node("Registry")
	_events = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	_flow.set(&"mode", &"hub")
	if not bool(_flow.call("start_run", 0, EquipmentSave.party())):
		fail("the hub did not start")
		return
	if not await _come(0):
		return
	_hud.call("_on_builder_options_changed", 0, true)
	if not await _shots([0], ""):
		return
	for seat in range(1, 4):
		_input.call("add_virtual_device", seat)
	for seat in range(1, 4):
		if not await _come(seat):
			return
	if not await _shots([0, 1, 2, 3], "_four"):
		return
	_events.text_size_changed.emit(TextSize.LARGE)
	await settle(20)
	await _shots([0, 1, 2, 3], "_four_large")
	_events.text_size_changed.emit(TextSize.NORMAL)
	_flow.call("stop_run")
	await create_timer(0.3).timeout


## Seat `seat`'s wizard stands, the staff of sixteen slots on its RB.
func _come(seat: int) -> bool:
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", seat) != null, 240):
		fail("seat %d's wizard did not come" % (seat + 1))
		return false
	var inventory: Inventory = (_flow.call("get_wizard", seat) as Actor).inventory
	EquipmentSave.fill(inventory, _registry)
	var stack: ItemStack = _long_staff()
	if stack == null or inventory.set_hand(inventory.hands()[0], Inventory.NO_HAND) != Inventory.Refusal.NONE or not inventory.put_on_hand(stack, 0):
		fail("the staff of %d slots did not go on RB" % SLOTS)
		return false
	await settle(20)
	return true


## A staff of SLOTS slots as the last place rolls one, all filled.
func _long_staff() -> ItemStack:
	var rules := _registry.call("get_resource", StaffRoll.FOLDER, &"fabled") as StaffRollRules
	for roll in 200:
		var stack: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(Sim.seeded(roll + 1), &"shot", 0, 0), null, PLACE)
		if stack.slots() == SLOTS:
			stack.cards.assign(CARDS)
			return stack
	return null


func _shots(seats: Array, tail: String) -> bool:
	var image: Image = await grab()
	save(image, "grown_panel" + tail)
	if seats.size() == 1:
		save_crop(image, CORNER, "grown_panel_close", HALF, 3)
	if not await _open(seats, &"inventory", "get_equipment"):
		return false
	for seat: int in seats:
		_hud.call("get_equipment", seat).call("focus_key", "hand0")
	await settle(12)
	await shot("grown_equipment" + tail)
	for seat: int in seats:
		tap(seat, &"inventory")
	await settle(12)
	if not await _open(seats, &"back", "get_radial"):
		return false
	for seat: int in seats:
		var radial: Node = _hud.call("get_radial", seat)
		radial.call("_show_staff", (_flow.call("get_wizard", seat) as Actor).inventory.hands()[0])
		await settle(4)
		radial.call("mark_slot", SLOTS - 1)
	await settle(12)
	await shot("grown_builder" + tail)
	for seat: int in seats:
		tap(seat, &"back")
	await settle(12)
	return await _pick(seats, tail)


func _open(seats: Array, action: StringName, menu: String) -> bool:
	for seat: int in seats:
		tap(seat, action)
	if not await wait_for(func() -> bool: return seats.all(func(seat: int) -> bool: return _hud.call(menu, seat).call("is_open"))):
		fail("%s did not open for %s" % [menu, seats])
		return false
	await settle(6)
	return true


## A boss's staffs fall due at the wizards' feet, as Flow says them, and each opens its own.
func _pick(seats: Array, tail: String) -> bool:
	var spots := PackedVector2Array()
	for seat in 4:
		var body := _flow.call("get_wizard", seat) as Actor
		spots.append(body.local_place() + Vector2(0, 10) if body != null else Vector2.ZERO)
	_events.run_place_told.emit(0, PLACE)
	_events.room_staffs_due.emit(0, spots)
	await settle(60)
	if tail.is_empty():
		await shot("grown_chest")
	if not await _open(seats, &"take", "get_reward"):
		return false
	await wait_for(func() -> bool: return seats.all(func(seat: int) -> bool: return not _hud.call("get_reward", seat).call("is_moving")), 60)
	await settle(4)
	await shot("grown_pick" + tail)
	for seat: int in seats:
		tap(seat, &"accept")
	await settle(30)
	return true
