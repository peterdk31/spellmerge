extends "res://tests/support/screenshot.gd"
## The copy cards in the radial builder (docs/milestones/copy-cards.md, "What the builder shows"), in the hub with
## the dev staffs: a staff of copies with the marker on its Encore (copy_staff), the same staff's tree
## (copy_staff_tree), a copied trigger's rows (copy_staff_trigger_tree),
## a copy in a payload (copy_staff_payload_tree), a copy card with nothing to copy
## (copy_staff_empty), one whose level adds nothing (copy_staff_topped), then the card info of each new card (copy_info_<card>).

const DevHub := preload("res://tests/support/dev_hub.gd")

const COPIES: Array[StringName] = [&"double", &"likewise", &"encore", &"encore", &"overcharge", &"likewise", &"fire", &"bolt"]
const TRIGGER: Array[StringName] = [&"pierce", &"encore", &"frost", &"on_hit", &"bolt"]
const PAYLOAD: Array[StringName] = [&"on_hit", &"homing", &"bolt", &"double", &"encore", &"frost", &"blast", &"pulse"]
const EMPTY: Array[StringName] = [&"likewise", &"homing", &"bolt"]
const CARDS: Array[StringName] = [&"encore", &"likewise"]

var _radial: Control = null
var _events: EventBus = null
var _body: int = -1


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events"]):
		return
	var hud: Node = root.get_node("Hud")
	var flow: Node = root.get_node("Flow")
	_events = EventBus.of(root)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not DevHub.start(flow, root.get_node("Registry")):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	hud.call("_on_builder_options_changed", 0, true)
	var wizard := flow.call("get_wizard", 0) as Actor
	_body = wizard.key()
	# A staff with a pool of its own in place of the dev staff's endless one, so the casts' mana shows.
	var staff: StaffBase = wizard.caster.staff_of(1).duplicate() as StaffBase
	staff.max_mana = 200.0
	wizard.caster.empty_hand(1)
	wizard.caster.fill_hand(1, staff, [] as Array[StringName], staff.max_mana)
	_put(COPIES)
	tap(0, &"back")
	_radial = hud.call("get_radial", 0) as Control
	if not await wait_for(func() -> bool: return _radial.call("is_open")):
		fail("the builder did not open")
		return
	_radial.call("mark_slot", 2)
	await settle(20)
	await shot("copy_staff")
	tap(0, &"extra")
	await settle(40)
	await shot("copy_staff_tree")
	_put(TRIGGER)
	await settle(40)
	await shot("copy_staff_trigger_tree")
	_put(PAYLOAD)
	_radial.call("mark_slot", 4)
	await settle(40)
	await shot("copy_staff_payload_tree")
	tap(0, &"extra")
	_put(EMPTY)
	_radial.call("mark_slot", 0)
	await settle(40)
	await shot("copy_staff_empty")
	for held: Array in [[&"bolt", 3], [&"likewise", 2]]:
		var stack := ItemStack.of(ItemKinds.CARD, held[0])
		stack.level = held[1]
		wizard.inventory.add(stack)
	_put([&"bolt", &"likewise"], PackedInt32Array([3, 2]))
	_radial.call("mark_slot", 1)
	await settle(40)
	await shot("copy_staff_topped")
	for card in CARDS:
		_put([&"fire", &"bolt", card, &"lob"])
		_radial.call("mark_slot", 2)
		await settle(20)
		await shot("copy_info_%s" % card)
	tap(0, &"back")
	await settle(8)
	flow.call("stop_run")
	await create_timer(0.3).timeout


func _put(cards: Array[StringName], levels: PackedInt32Array = PackedInt32Array()) -> void:
	_events.emit_signal("staff_cards_requested", 0, 1, cards, _body, levels)
