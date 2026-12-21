extends "res://tests/support/screenshot.gd"
## MOCKUP SHOTS ONLY (the owner, 2026-12-21: "can we then remove (and therefore simplify) the
## inventory screens? I think the dual layout is confusing and takes too much space (and has too much
## empty space)"; asked to pick a layout, "Show me examples"). Three layouts that would each replace
## both the Equipment and the Inventory tab, drawn by `mockups/layout_view.gd` from the seat's real
## save (not wired to input), and today's two tabs as "before":
##
## - before_*: today's Equipment and Inventory (#1482's popover build).
## - a_* (one column, a picker popover), b_* (a merged grid), c_* (two tabs, one column each).
##
## Each: choosing a staff for RB with its comparison (`_staff`), equipping a relic (`_relic`), the bag's
## cards and currency (`_bag`), dropping an item (`_drop`), and four players in their quarters
## (`_quarters`).
##
## The save: the hub with ordinary staffs (Curl, Star, Moon, Crystal on the four slots; a Crystal and
## a Moon staff in the bag), a handful of cards, three wards and a bell (two worn), two sigils (one on
## RB's staff), three potions on the quick slots, 137 coins and 2 keys.

const DevHub := preload("res://tests/support/dev_hub.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ViewScript := preload("res://tests/screenshots/mockups/layout_view.gd")
const B2Script := preload("res://tests/screenshots/mockups/layout_b2.gd")
const ModelScript := preload("res://tests/screenshots/mockups/layout_model.gd")
const Slots := preload("res://hud/menus/equipment/equipment_slots.gd")

## The staffs on RB, RT, LB, LT and their cards.
const HAND_STAFFS: Array[StringName] = [&"curl", &"star", &"moon", &"crystal"]
const HAND_CARDS: Array = [[&"plus_two", &"bolt", &"fire"], [&"dash"], [&"beam", &"frost"], [&"lob", &"oil"]]
const BAG_CARDS: Dictionary = {&"bolt": 3, &"fire": 2, &"frost": 1, &"bounce": 2, &"homing": 1, &"chain": 1, &"pierce": 1, &"bigger": 1, &"orbit": 1, &"lightning": 2}
const RELICS: Array[StringName] = [&"ember_ward", &"rime_ward", &"spark_ward", &"echoing_bell"]

var _input: Node = null
var _hud: Node = null
var _flow: Node = null
var _stats: Dictionary = {}
var _views: Array[ViewScript] = []
## B2's panels by seat (layout_b2.gd).
var _panels: Array[B2Script] = []


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	_flow = root.get_node("Flow")
	var registry: Node = root.get_node("Registry")
	EventBus.of(root).player_stats_changed.connect(_on_stats)
	_input.call("add_virtual_device", 0)
	_flow.set(&"mode", &"hub")
	if not bool(_flow.call("start_run", 0, _party())):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	_fill((_flow.call("get_wizard", 0) as Actor).inventory, registry)
	await settle(20)
	if not await _before_one():
		return
	if not await _mockups_one():
		return
	# Two players: B2's panels in their corners.
	_input.call("add_virtual_device", 1)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 1) != null):
		fail("the second wizard did not come")
		return
	_fill((_flow.call("get_wizard", 1) as Actor).inventory, registry)
	await settle(30)
	if not await _b2_two():
		return
	# Four players.
	for index in range(2, 4):
		_input.call("add_virtual_device", index)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 3) != null):
		fail("the other three wizards did not come")
		return
	for index in range(2, 4):
		_fill((_flow.call("get_wizard", index) as Actor).inventory, registry)
	await settle(30)
	if not await _before_quarters():
		return
	await _mockups_quarters()
	for view in _views:
		view.visible = false
	var four: Array[String] = ["carry_staff", "relic", "bag", "drop"]
	for seat in 4:
		_b2_state(seat, four[seat])
	await settle(24)
	await shot("b2_four_players")
	var four_b3: Array[String] = ["b3_pick", "b3_carry", "b3_sigils", "b3_drop_relic"]
	for seat in 4:
		_b2_state(seat, four_b3[seat])
	await settle(24)
	await shot("b3_four_players")
	_flow.call("stop_run")
	await create_timer(0.3).timeout


# --- The save -------------------------------------------------------------------------------

func _party() -> PartyLoadout:
	var out := PartyLoadout.new()
	for seat in 4:
		var loadout := PlayerLoadout.new()
		for id: StringName in BAG_CARDS:
			loadout.add_stack(&"cards", id, int(BAG_CARDS[id]))
		var hands := PackedInt32Array()
		for hand in 4:
			var cards: Array[StringName] = []
			cards.assign(HAND_CARDS[hand])
			loadout.add_staff(hand, HAND_STAFFS[hand], cards)
			hands.append(hand)
		loadout.set_hands(hands)
		out.put(seat, loadout)
	return out


func _fill(inventory: Inventory, registry: Node) -> void:
	inventory.registry = registry as RegistryScript
	# The hub's bag of every card (for trying them) left out: a handful of cards, as a run has.
	var cards_bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var held_ids: Array[StringName] = []
	for stack: ItemStack in inventory.stacks_in(cards_bag):
		if not held_ids.has(stack.id):
			held_ids.append(stack.id)
	for id: StringName in held_ids:
		inventory.take(cards_bag, id, inventory.count_of(cards_bag, id))
	for id: StringName in BAG_CARDS:
		inventory.add(ItemStack.of(ItemKinds.CARD, id, int(BAG_CARDS[id])))
	# Two rolled staffs in the bag (the content staffs' base stats are all alike, so a comparison of
	# them shows nothing): a Keen Crystal staff, more slots and mana but slower; a Swift Moon staff.
	var bag_staffs: Array = [
		[&"crystal", [&"bolt", &"plus_two", &"homing"], "Keen Crystal staff", {&"slots": 8, &"max_mana": 140.0, &"mana_regen": 14.0, &"cooldown": 0.25, &"spread": 5.0}],
		[&"moon", [&"chakram"], "Swift Moon staff", {&"slots": 5, &"cooldown": 0.1, &"max_mana": 80.0, &"damage_mult": 1.25}]]
	for made: Array in bag_staffs:
		var staff: StaffBase = registry.call("get_resource", &"wizard", made[0]) as StaffBase
		if staff != null:
			var cards: Array[StringName] = []
			cards.assign(made[1])
			var stack: ItemStack = ItemStack.of_staff(staff, cards)
			var numbers: StaffNumbers = StaffNumbers.of_base(staff)
			numbers.name = String(made[2])
			var changes: Dictionary = made[3]
			for field: StringName in changes:
				numbers.set(field, changes[field])
			stack.rolled = numbers
			inventory.add(stack)
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 1))
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_on_kill", 1))
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_after_move", 1))
	# Two sigils on RB's staff (three sockets: the two and a free one).
	inventory.put_sigil(inventory.hands()[0], &"cast_when_hurt")
	inventory.put_sigil(inventory.hands()[0], &"cast_on_kill")
	var relics: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	for id: StringName in inventory.worn_relics():
		if id != &"":
			inventory.take(relics, id, inventory.count_of(relics, id))
	for id: StringName in RELICS:
		inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"vigor", 1))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"small_healing", 3))
	inventory.add(ItemStack.of(ItemKinds.COIN, ItemKinds.COIN, 137))
	inventory.add(ItemStack.of(&"key", &"key", 2))


func _on_stats(player: int, health: float, max_health: float, mana: float, max_mana: float) -> void:
	_stats[player] = {"health": health, "max_health": max_health, "mana": mana, "max_mana": max_mana}


# --- Before: today's two tabs -----------------------------------------------------------------

func _before_one() -> bool:
	var screen: Node = _hud.call("get_equipment", 0)
	tap(0, &"inventory")
	if not await wait_for(func() -> bool: return screen.call("is_open")):
		fail("the Equipment screen did not open")
		return false
	await settle(12)
	await _press(0, &"accept")
	await settle(12)
	await shot("before_staff")
	await _press(0, &"back")
	await _go(0, 5, 0)
	await _press(0, &"accept")
	await settle(12)
	await shot("before_relic")
	await _press(0, &"back")
	await _press(0, &"page_next")
	await settle(10)
	await enter_inventory_bag(0, &"cards")
	await settle(12)
	await shot("before_bag")
	await _press(0, &"back")
	await enter_inventory_bag(0, &"potions")
	await _press(0, &"quick_down")
	await settle(12)
	await shot("before_drop")
	await _press(0, &"back")
	await _press(0, &"page_prev")
	await settle(6)
	return true


func _before_quarters() -> bool:
	for index in 4:
		tap(index, &"inventory")
	if not await wait_for(func() -> bool: return range(4).all(func(index: int) -> bool: return _hud.call("get_equipment", index).call("is_open") or _hud.call("get_inventory", index).call("is_open"))):
		fail("the four Select menus did not all open")
		return false
	await settle(4)
	if _hud.call("get_inventory", 0).call("is_open"):
		await _press(0, &"page_prev")
	await _go(0, 1, 0)
	await _press(0, &"accept")
	for index in [1, 2, 3]:
		if _hud.call("get_inventory", index).call("is_open"):
			await _press(index, &"page_prev")
	await _go(1, 5, 0)
	await _press(1, &"accept")
	await _press(2, &"page_next")
	await _press(3, &"page_next")
	await settle(6)
	await enter_inventory_bag(2, &"cards")
	await enter_inventory_bag(3, &"potions")
	await settle(12)
	await shot("before_quarters")
	return true


# --- The mockups ------------------------------------------------------------------------------

## The mockup screen of seat `seat`, over its Select menu's room (the real one opened, then hidden, so
## the HUD round it is as it is with the menu open).
func _view(seat: int) -> ViewScript:
	while _views.size() <= seat:
		_views.append(null)
	var screen: Control = _hud.call("get_equipment", seat) as Control
	if _views[seat] == null:
		var view: ViewScript = ViewScript.new()
		view.name = "LayoutMockup%d" % seat
		view.index = seat
		screen.get_parent().add_child(view)
		view.bind(_input, ModelScript.new(seat, screen.call("mirror"), screen.get("card_data")))
		_views[seat] = view
	var view: ViewScript = _views[seat]
	view.position = screen.position
	view.size = screen.size
	view.visible = true
	return view


func _hide_real(seat: int) -> void:
	(_hud.call("get_equipment", seat) as Control).visible = false
	(_hud.call("get_inventory", seat) as Control).visible = false


func _state(seat: int, fields: Dictionary) -> void:
	fields["stats"] = _stats.get(seat, {})
	_view(seat).show_state(fields)


func _mockups_one() -> bool:
	_hide_real(0)
	var rb: Dictionary = Slots.slot(Slots.Kind.HAND, 0)
	var relic: Dictionary = Slots.slot(Slots.Kind.RELIC, 0)
	var quick: Dictionary = Slots.slot(Slots.Kind.QUICK, 3)
	var model: ModelScript = _view(0).model
	var loose_card: int = _first(model.loose_items(), &"cards")
	for layout: String in ["A", "B", "C"]:
		for step: String in ["staff", "relic", "bag", "drop"]:
			_state(0, _mock_state(layout, step, rb, relic, quick, model, loose_card))
			await settle(24)
			await shot("%s_%s" % [layout.to_lower(), step])
	_views[0].visible = false
	# B2, one player: the panel centred.
	for step: String in B2_STEPS:
		_b2_state(0, step)
		await settle(24)
		await shot("b2_%s" % step)
	# B3, one player.
	for step: String in B3_STEPS:
		_b2_state(0, step)
		await settle(24)
		await shot(step)
	_panels[0].visible = false
	# Today's screen shown again and closed, for the four players' "before".
	(_hud.call("get_equipment", 0) as Control).visible = true
	(_hud.call("get_inventory", 0) as Control).visible = true
	tap(0, &"inventory")
	await settle(12)
	return true


func _mockups_quarters() -> void:
	var rb: Dictionary = Slots.slot(Slots.Kind.HAND, 0)
	var relic: Dictionary = Slots.slot(Slots.Kind.RELIC, 0)
	var quick: Dictionary = Slots.slot(Slots.Kind.QUICK, 3)
	for seat in 4:
		_hide_real(seat)
	var steps: Array[String] = ["staff", "relic", "bag", "drop"]
	for layout: String in ["A", "B", "C"]:
		for seat in 4:
			var model: ModelScript = _view(seat).model
			_state(seat, _mock_state(layout, steps[seat], rb, relic, quick, model, _first(model.loose_items(), &"cards")))
		await settle(24)
		await shot("%s_quarters" % layout.to_lower())


## B2's shots for one player, by name.
const B2_STEPS: Array[String] = ["hover_staff", "carry_staff", "relic", "bag", "drop", "mouse"]
## B3's (the owner's second round), each its shot's name.
const B3_STEPS: Array[String] = ["b3_socket_chosen", "b3_pick", "b3_carry", "b3_sigils", "b3_drop_relic", "b3_one_player"]


## Seat `seat`'s B2 panel over its Select menu's room.
func _panel(seat: int) -> B2Script:
	while _panels.size() <= seat:
		_panels.append(null)
	var screen: Control = _hud.call("get_equipment", seat) as Control
	if _panels[seat] == null:
		var panel: B2Script = B2Script.new()
		panel.name = "PanelMockup%d" % seat
		panel.index = seat
		screen.get_parent().add_child(panel)
		panel.bind(_input, ModelScript.new(seat, screen.call("mirror"), screen.get("card_data")))
		_panels[seat] = panel
	var panel: B2Script = _panels[seat]
	panel.position = screen.position
	panel.size = screen.size
	panel.visible = true
	return panel


## B2's state for `step` on seat `seat`.
func _b2_state(seat: int, step: String) -> void:
	var panel: B2Script = _panel(seat)
	var items: Array[Dictionary] = panel.bag_in_order()
	var crystal: int = _first(items, &"staffs")
	var state: Dictionary = {"layout": "B2", "stats": _stats.get(seat, {})}
	match step:
		"hover_staff":
			state["cursor"] = "bag%d" % crystal
		"carry_staff":
			state["carry"] = crystal
			state["cursor"] = "hand0"
		"relic":
			state["carry"] = _first_id(items, &"spark_ward")
			state["cursor"] = "relic0"
		"bag":
			state["cursor"] = "bag%d" % _first_id(items, &"homing")
		"drop":
			state["cursor"] = "bag%d" % _first_id(items, &"vigor")
			state["drop"] = true
		"mouse":
			state["carry"] = crystal + 1
			state["cursor"] = "hand2"
			state["mouse"] = true
		"b3_socket_chosen":
			# A on RB: the bag's staffs lit, the rest dimmed (the moment before the cursor lands).
			state["choose"] = "hand0"
			state["cursor"] = "hand0"
			state["quiet"] = true
		"b3_pick":
			state["choose"] = "hand0"
			state["cursor"] = "bag%d" % (crystal + 1)
		"b3_carry":
			state["carry"] = crystal
			state["cursor"] = "hand1"
		"b3_sigils":
			state["cursor"] = "socket0_1"
		"b3_drop_relic":
			state["cursor"] = "relic0"
			state["drop"] = true
		"b3_one_player":
			state["cursor"] = "hand0"
	if step.begins_with("b3_"):
		state["layout"] = "B3"
	panel.show_state(state)


## Two players, each with B2's panel in its corner: P1 hovers a bag staff, P2 carries a relic to a slot.
func _b2_two() -> bool:
	for seat in 2:
		tap(seat, &"inventory")
	if not await wait_for(func() -> bool: return range(2).all(func(seat: int) -> bool: return _hud.call("get_equipment", seat).call("is_open") or _hud.call("get_inventory", seat).call("is_open"))):
		fail("the two Select menus did not open")
		return false
	await settle(6)
	for seat in 2:
		_hide_real(seat)
	_b2_state(0, "hover_staff")
	_b2_state(1, "relic")
	await settle(24)
	await shot("b2_two_players")
	_b2_state(0, "b3_pick")
	_b2_state(1, "b3_drop_relic")
	await settle(24)
	await shot("b3_two_players")
	for seat in 2:
		_panels[seat].visible = false
		(_hud.call("get_equipment", seat) as Control).visible = true
		(_hud.call("get_inventory", seat) as Control).visible = true
		tap(seat, &"inventory")
	await settle(12)
	return true


## What layout `layout` shows for `step` (see the top).
func _mock_state(layout: String, step: String, rb: Dictionary, relic: Dictionary, quick: Dictionary, model: ModelScript, loose_card: int) -> Dictionary:
	var staff_pick: int = _choice(model.candidates(rb), Slots.What.STAFF)
	var relic_pick: int = _choice_id(model.candidates(relic), &"spark_ward")
	var potion_pick: int = _choice_id(model.candidates(quick), &"vigor")
	match layout:
		"A":
			match step:
				"staff":
					return {"layout": "A", "slot": rb, "picker": true, "pick": staff_pick}
				"relic":
					return {"layout": "A", "slot": relic, "picker": true, "pick": relic_pick}
				"bag":
					return {"layout": "A", "loose": loose_card}
				_:
					return {"layout": "A", "slot": quick, "picker": true, "pick": potion_pick, "drop": true}
		"B":
			match step:
				"staff":
					return {"layout": "B", "filter": &"staffs", "cell": 0, "target": rb}
				"relic":
					return {"layout": "B", "filter": &"relics", "cell": _first_id(model.bag_items(&"relics"), &"spark_ward"), "target": relic}
				"bag":
					return {"layout": "B", "filter": &"all", "cell": _first(model.bag_items(&"all"), &"cards")}
				_:
					return {"layout": "B", "filter": &"potions", "cell": _first_id(model.bag_items(&"potions"), &"vigor"), "target": quick, "drop": true}
		_:
			match step:
				"staff":
					return {"layout": "C", "tab": 0, "slot": rb, "listing": true, "pick": staff_pick}
				"relic":
					return {"layout": "C", "tab": 0, "slot": relic, "listing": true, "pick": relic_pick}
				"bag":
					return {"layout": "C", "tab": 1, "bag": &"cards", "row": 4}
				_:
					return {"layout": "C", "tab": 1, "bag": &"potions", "row": _first_id(model.inventory_rows(&"potions"), &"vigor"), "drop": true}


static func _choice(choices: Array[Dictionary], what: int) -> int:
	for at in choices.size():
		if int(choices[at]["what"]) == what and int(choices[at].get("from_hand", -1)) == -1:
			return at
	return 0


static func _choice_id(choices: Array[Dictionary], id: StringName) -> int:
	for at in choices.size():
		if StringName(choices[at]["id"]) == id:
			return at
	push_error("mockup: no choice %s in the save" % id)
	return 0


static func _first(rows: Array[Dictionary], bag: StringName) -> int:
	for at in rows.size():
		if StringName(rows[at]["bag"]) == bag:
			return at
	return 0


static func _first_id(rows: Array[Dictionary], id: StringName) -> int:
	for at in rows.size():
		if StringName(rows[at]["id"]) == id:
			return at
	push_error("mockup: no row %s in the save" % id)
	return 0


# --- Moving in today's menus ------------------------------------------------------------------

func _press(seat: int, action: StringName) -> void:
	tap(seat, action)
	await settle(2)


## Seat `seat`'s Equipment focus to slot `col` of row `row`, by the d-pad.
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
