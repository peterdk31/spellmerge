extends "res://tests/support/screenshot.gd"
## Screenshots of the items' popover (the owner, 2026-12-07: stats and comparisons for every item, also
## before it is taken; 2026-12-21: base stats only, the same popover; hud/widgets/popover.gd), in the hub, with the seats' real staffs and hands:
## a staff on the ground beside P1, its hint with the card compared with the hand it would go on
## (item_card_ground) and after X, compared with the next hand (item_card_compare); a shop's staff to
## buy (item_card_shop); the same staff on an altar, its comparison on the hint's own card (item_card_altar); a reward offer, the focused staff's card under the row (item_card_reward) and
## a relic focused (item_card_reward_relic); then four players, P4's reward menu in its quarter and
## P2's hint over a staff (item_card_quarter), and the same at the Large text size
## (item_card_quarter_large).

const DevHub := preload("res://tests/support/dev_hub.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
const CRYSTAL_PATH: String = "res://content/wizard/staffs/crystal/crystal.tres"


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Spells"]):
		return
	var events: EventBus = EventBus.of(root)
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var hud: Node = root.get_node("Hud")
	input.call("add_virtual_device", 0)
	_xbox(input, 0)
	if not DevHub.start(flow, root.get_node("Registry")):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle(20)
	var wizard: Actor = flow.call("get_wizard", 0)
	var ground: Vector2 = (wizard.place() + Vector2(40.0, 26.0)).floor()
	var staff: Dictionary = _staff_view(1, [&"fire", &"bolt", &"bolt", &"plus_two"])
	events.ground_item_changed.emit(9100, ground, staff)
	events.item_near_changed.emit(0, 9100, ground, staff)
	await settle(20)
	await shot("item_card_ground")
	await _tap(input, 0, &"alternate")
	await settle(12)
	await shot("item_card_compare")
	events.item_near_changed.emit(0, -1, Vector2.ZERO, {})
	events.ground_item_changed.emit(9100, ground, {})
	# A shop's staff to buy (its view as a shelf's: the choice and its price).
	var shelf: Dictionary = _staff_view(2, [&"bolt", &"frost"])
	shelf["price"] = 14
	shelf["name"] = "Quick Crystal staff"
	events.ground_item_changed.emit(9200, ground, shelf)
	events.shelf_near_changed.emit(0, 9200, ground, shelf)
	await settle(20)
	await shot("item_card_shop")
	events.shelf_near_changed.emit(0, -1, Vector2.ZERO, {})
	events.ground_item_changed.emit(9200, ground, {})
	# The same staff on an altar: the comparison on the hint's own card, the row naming it, X and Y.
	var altar: Dictionary = shelf.duplicate()
	altar["altar"] = 3
	altar["altar_title"] = "Staff and sigil altar"
	altar["more"] = [{"what": &"sell", "id": &"fire", "name": "Fire", "icon": null, "coins": 2}]
	events.ground_item_changed.emit(9250, ground, altar)
	events.shelf_near_changed.emit(0, 9250, ground, altar)
	await settle(20)
	await shot("item_card_altar")
	events.shelf_near_changed.emit(0, -1, Vector2.ZERO, {})
	events.ground_item_changed.emit(9250, ground, {})
	# A reward offer: a staff, a relic and a card.
	var menu: Node = hud.get_node("Root/Reward1")
	_offer(events, 0, 3)
	await settle(4)
	menu.set("room", hud.call("reward_room", 0))
	menu.call("open_menu", 3)
	await settle(20)
	await shot("item_card_reward")
	await _tap(input, 0, &"quick_right")
	await settle(16)
	await shot("item_card_reward_relic")
	menu.call("close_menu")
	await settle(10)
	# Four players: P4's reward menu in its quarter, P2's hint over a staff.
	for seat in range(1, 4):
		input.call("add_virtual_device", seat)
		_xbox(input, seat)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 3) != null, 240):
		fail("the other wizards did not join")
		return
	await settle(30)
	var second: Actor = flow.call("get_wizard", 1)
	var near: Vector2 = (second.place() + Vector2(-70.0, 60.0)).floor()
	events.ground_item_changed.emit(9300, near, staff)
	events.item_near_changed.emit(1, 9300, near, staff)
	_offer(events, 3, 4)
	await settle(4)
	var quarter: Node = hud.get_node("Root/Reward4")
	quarter.set("room", hud.call("reward_room", 3))
	quarter.call("open_menu", 4)
	await settle(24)
	await shot("item_card_quarter")
	# The same at the Large text size (the Interface tab's Text size: every thin role a face up).
	UiText.apply(TextSize.LARGE)
	await settle(24)
	await shot("item_card_quarter_large")
	UiText.apply(TextSize.NORMAL)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## A Crystal staff's view as Items or a shop tells it, at `tier`, holding `cards`.
func _staff_view(tier: int, cards: Array[StringName]) -> Dictionary:
	var crystal: StaffBase = load(CRYSTAL_PATH) as StaffBase
	return {"kind": &"staff", "id": &"crystal", "name": "Keen Crystal staff", "icon": null, "tier": tier, "head": crystal.head, "count": 1,
		"slots": crystal.slots, "cooldown": crystal.cooldown, "max_mana": crystal.max_mana, "mana_regen": crystal.mana_regen, "damage_mult": 1.2,
		"cards": cards, "description": ""}


## Seat `seat`'s offer `offer` of a staff, a relic and a card, waiting for it.
func _offer(events: EventBus, seat: int, offer: int) -> void:
	var registry: Node = root.get_node("Registry")
	var spells: Node = root.get_node("Spells")
	var staff: Dictionary = _staff_view(LootTier.RARE, [&"bolt", &"bolt", &"fire"])
	staff["name"] = "Grand Crystal staff"
	var choices: Array[Dictionary] = [staff]
	for pick: Array in [[ItemKinds.RELIC, &"ember_ward"], [ItemKinds.CARD, &"frost"]]:
		var look: Dictionary = ItemLooks.of(pick[0], pick[1], registry, spells)
		choices.append({"kind": pick[0], "id": pick[1], "count": 1, "level": 1, "name": look["name"], "icon": look["icon"], "description": look["description"], "tier": LootTier.of_item(pick[0], pick[1], registry, spells)})
	events.reward_rolled.emit(seat, offer, choices, true)
	events.rewards_waiting_changed.emit(seat, [{"offer": offer, "here": true, "choices": choices}] as Array[Dictionary])


func _xbox(input: Node, seat: int) -> void:
	var kinds: Array[int] = input.get("_pad_kind")
	if seat < kinds.size():
		kinds[seat] = GlyphsScript.Kind.XBOX


func _tap(input: Node, seat: int, action: StringName) -> void:
	input.call("send_virtual", seat, action, 1.0)
	await settle(2)
	input.call("send_virtual", seat, action, 0.0)
	await settle(4)
