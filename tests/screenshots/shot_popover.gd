extends "res://tests/support/screenshot.gd"
## Mockups of the popover (the owner, 2026-12-21: "It is very hard to compare stats for new staffs",
## "The comparisons should only compare base stats", "it should be easy to transfer cards from one
## staff to a new one", "popovers should be added as a ui element"; hud/widgets/popover.gd,
## staff_base_stats.gd, card_move.gd), for the owner to approve before anything is wired up. The menus
## behave as today: each shot puts a popover over today's menu by hand, with fake data, and hides the
## item card and the action row it would replace. Each comes with today's look first ("_before").
##
## In the hub, P1's RB hand holds a Moon staff with five cards, and the bag a rolled "Keen Crystal
## staff" (three slots) and a Star staff:
## - popover_equip_before / popover_equip: Equipment, RB's list, the Keen Crystal staff picked; the
##   popover beside it compares its base stats with RB's staff and lists Equip, Equip + move cards,
##   Swap hands.
## - popover_move: the same with "Equip + move cards" focused: which of the Moon staff's cards move
##   onto the Crystal staff and which go to the bag (its "before" is popover_equip_before: today shows
##   no such thing).
## - popover_inventory_before / popover_inventory: the Inventory tab's Staffs list, the popover with
##   Drop.
## - popover_hint_before / popover_hint: the item hint over a ground staff, the popover beside it.
## - popover_quarter_before / popover_quarter: four players, P1's Equipment in its quarter, the
##   popover's narrow form.

const DevHub := preload("res://tests/support/dev_hub.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")
const StatsScript := preload("res://hud/widgets/staff_base_stats.gd")
const CardMoveScript := preload("res://hud/widgets/card_move.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")

const OLD_CARDS: Array[StringName] = [&"fire", &"bolt", &"bolt", &"plus_two", &"frost"]
const NEW_NAME: String = "Keen Crystal staff"
const HAND_NAMES: Array[String] = ["RB", "RT", "LB", "LT"]

var _input: Node = null
var _hud: Node = null
var _events: EventBus = null
var _registry: Node = null
var _spells: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Spells"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	_events = EventBus.of(root)
	_registry = root.get_node("Registry")
	_spells = root.get_node("Spells")
	var flow: Node = root.get_node("Flow")
	_input.call("add_virtual_device", 0)
	_xbox(0)
	if not DevHub.start(flow, _registry):
		fail("the hub did not start")
		return
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null):
		fail("the hub did not start with a wizard")
		return
	var wizard: Actor = flow.call("get_wizard", 0)
	_fill(wizard.inventory)
	await settle(10)
	# (a) Equipment, RB's list, the Keen Crystal staff picked.
	var screen: Node = _hud.call("get_equipment", 0)
	tap(0, &"inventory")
	if not await wait_for(func() -> bool: return screen.call("is_open")):
		fail("the Equipment screen did not open")
		return
	await settle(8)
	tap(0, &"accept")
	await settle(4)
	if not await _pick_crystal(screen, 0):
		fail("the Keen Crystal staff is not in RB's list")
		return
	await settle(16)
	await shot("popover_equip_before")
	# Today's look is the same whichever action would be focused: one picture for both "before"s.
	var popover: PopoverScript = _popover_on(screen)
	popover.fit_width(200.0)
	popover.show_popover(_equip_data(wizard.inventory, 0, 0), screen.call("list_row_rect", screen.call("pick")), screen.call("glass_rect"))
	await _ease(popover, 20)
	await shot("popover_equip")
	# (e) "Equip + move cards" focused: the cards that move, and those that go to the bag.
	popover.show_popover(_equip_data(wizard.inventory, 0, 1), screen.call("list_row_rect", screen.call("pick")), screen.call("glass_rect"))
	popover.focus_action(1)
	await _ease(popover, 20)
	await shot("popover_move")
	_drop(screen, popover)
	tap(0, &"back")
	await settle(2)
	# (c) The Inventory tab's Staffs list, the Keen Crystal staff picked.
	tap(0, &"page_next")
	var bag: Node = _hud.call("get_inventory", 0)
	if not await wait_for(func() -> bool: return bag.call("is_open")):
		fail("the Inventory did not open")
		return
	await enter_inventory_bag(0, &"staffs")
	if not await pick_inventory_row(0, "id", &"crystal"):
		fail("no Keen Crystal staff in the Staffs list")
		return
	await settle(16)
	await shot("popover_inventory_before")
	popover = _popover_on(bag)
	popover.fit_width(200.0)
	popover.show_popover(_inventory_data(wizard.inventory, 0), bag.call("list_row_rect", bag.call("pick")), bag.call("glass_rect"))
	await _ease(popover, 20)
	await shot("popover_inventory")
	_drop(bag, popover)
	tap(0, &"inventory")
	await settle(10)
	# (d) The item hint over a ground staff.
	var ground: Vector2 = (wizard.place() + Vector2(40.0, 26.0)).floor()
	var view: Dictionary = _ground_view()
	_events.ground_item_changed.emit(9100, ground, view)
	_events.item_near_changed.emit(0, 9100, ground, view)
	await settle(20)
	await shot("popover_hint_before")
	var hints: Control = _hud.get_node("Root/ItemHints") as Control
	var hint: Control = hints.call("hint_of", 0) as Control
	var item_at := Rect2(Vector2(hint.position.x + floorf(hint.size.x * 0.5) - 8.0, hint.position.y + hint.size.y + 2.0), Vector2(16.0, 16.0))
	_events.item_near_changed.emit(0, -1, Vector2.ZERO, {})
	await settle(10)
	popover = PopoverScript.new()
	hints.add_child(popover)
	popover.fit_width(200.0)
	popover.show_popover(_hint_data(wizard.inventory), item_at, Rect2(Vector2.ZERO, SCREEN))
	await _ease(popover, 20)
	await shot("popover_hint")
	popover.queue_free()
	_events.ground_item_changed.emit(9100, ground, {})
	# (b) Four players: P1's Equipment in its quarter, the popover's narrow form.
	for index in range(1, 4):
		_input.call("add_virtual_device", index)
		_xbox(index)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 3) != null):
		fail("the other three wizards did not come")
		return
	await settle(30)
	# Select opens the tab last shown (the Inventory): LB goes back to Equipment.
	tap(0, &"inventory")
	if not await wait_for(func() -> bool: return screen.call("is_open") or bag.call("is_open")):
		fail("the quarter's Select menu did not open")
		return
	await settle(8)
	if not screen.call("is_open"):
		tap(0, &"page_prev")
		if not await wait_for(func() -> bool: return screen.call("is_open")):
			fail("the quarter's Equipment did not open")
			return
		await settle(8)
	await _go_hand(screen, 0)
	tap(0, &"accept")
	await settle(4)
	if not await _pick_crystal(screen, 0):
		fail("the Keen Crystal staff is not in the quarter's list")
		return
	await settle(16)
	await shot("popover_quarter_before")
	popover = _popover_on(screen)
	var room: Rect2 = screen.call("glass_rect")
	# The narrow form: a quarter is too narrow for the full labels beside the list.
	popover.fit_width(minf(room.size.x * 0.45, 140.0))
	popover.show_popover(_equip_data(wizard.inventory, 0, 0), screen.call("list_row_rect", screen.call("pick")), room)
	await _ease(popover, 20)
	await shot("popover_quarter")
	_drop(screen, popover)
	tap(0, &"inventory")
	await settle(8)
	flow.call("stop_run")
	await create_timer(0.3).timeout


## RB's hand a Moon staff with OLD_CARDS; the bag a rolled Keen Crystal staff (three slots, quicker,
## a bigger pool) and a Star staff.
func _fill(inventory: Inventory) -> void:
	inventory.registry = _registry as RegistryScript
	var staffs: Array[StaffBase] = inventory.hand_staffs()
	var cards: Array = inventory.hand_cards()
	staffs[0] = _staff(&"moon")
	cards[0] = OLD_CARDS.duplicate()
	inventory.replace_hands(staffs, cards)
	var crystal: ItemStack = ItemStack.of_staff(_staff(&"crystal"), [] as Array[StringName])
	crystal.rolled = _rolled()
	inventory.add(crystal)
	inventory.add(ItemStack.of_staff(_staff(&"star"), [&"bolt"] as Array[StringName]))


## The Keen Crystal staff's rolled numbers (fake: a mockup's).
func _rolled() -> StaffNumbers:
	var made: StaffNumbers = StaffNumbers.of_base(_staff(&"crystal")).with_damage(1.2)
	made.slots = 3
	made.cooldown = 0.12
	made.wind_up = 0.05
	made.max_mana = 120.0
	made.mana_regen = 9.0
	made.spread = 2.0
	made.name = NEW_NAME
	return made


func _staff(id: StringName) -> StaffBase:
	return _registry.call("get_resource", &"wizard", id) as StaffBase


## The popover for the Keen Crystal staff against `hand`'s staff, its actions Equip, Equip + move
## cards and Swap hands, `focus` focused; with "Equip + move cards" focused, where the cards go.
func _equip_data(inventory: Inventory, hand: int, focus: int) -> Dictionary:
	var held: StaffBase = inventory.hand_staffs()[hand]
	var hand_word: String = HAND_NAMES[hand]
	var data: Dictionary = _staff_data(held, hand_word, "vs %s on %s" % [held.display_name, hand_word])
	data["actions"] = [{"word": "Equip", "note": hand_word}, {"word": "Equip + move cards", "note": hand_word}, {"word": "Swap hands", "enabled": false, "note": "in bag"}] as Array[Dictionary]
	data["focus"] = focus
	if focus == 1:
		_add_move(data, inventory.hand_cards()[hand] as Array, held.display_name)
	return data


## The popover in the Inventory: the same comparison, its one action Drop.
func _inventory_data(inventory: Inventory, hand: int) -> Dictionary:
	var held: StaffBase = inventory.hand_staffs()[hand]
	var data: Dictionary = _staff_data(held, HAND_NAMES[hand], "vs %s on %s" % [held.display_name, HAND_NAMES[hand]])
	data["actions"] = [{"word": "Drop"}] as Array[Dictionary]
	return data


## The popover beside a ground staff: Take, or take it onto RB with or without RB's cards.
func _hint_data(inventory: Inventory) -> Dictionary:
	var held: StaffBase = inventory.hand_staffs()[0]
	var data: Dictionary = _staff_data(held, "RB", "vs %s on RB  [X] next hand" % held.display_name)
	data["actions"] = [{"word": "Take"}, {"word": "Take + equip", "note": "RB"}, {"word": "Take + equip + move cards", "note": "RB"}] as Array[Dictionary]
	return data


## The Keen Crystal staff's title, tier and base stats compared with `held`'s.
func _staff_data(held: StaffBase, _hand_word: String, note: String) -> Dictionary:
	var rows: Array[Dictionary] = StatsScript.compare(StatsScript.of_staff(_staff(&"crystal"), _rolled()), StatsScript.of_staff(held))
	var tally: Dictionary = StatsScript.tally(rows)
	return {
		"title": NEW_NAME, "title_colour": LootTier.colour_of(LootTier.RARE), "tag": LootTier.name_of(LootTier.RARE).to_upper(),
		"note": note, "rows_header": "Base stats   %d better   %d worse" % [tally["better"], tally["worse"]], "rows": rows,
		"keys": {"pick": "A", "close": "B"}, "seat": 0,
	}


## Where "Equip + move cards" puts the old staff's cards: its strip now, the new staff's after, the bag.
func _add_move(data: Dictionary, old_slots: Array, old_name: String) -> void:
	var slots: int = _rolled().slots
	var old_cards: Array = old_slots.filter(func(id: Variant) -> bool: return StringName(id) != &"")
	var moved: Dictionary = CardMoveScript.plan(old_cards, slots)
	var onto: Array = moved["onto"]
	var to_bag: Array = moved["to_bag"]
	var now_marks := PackedInt32Array()
	for at in old_cards.size():
		now_marks.append(PopoverScript.MARK_MOVES if at < onto.size() else PopoverScript.MARK_TO_BAG)
	var after_icons: Array = _icons(onto)
	var after_marks := PackedInt32Array()
	for at in slots:
		after_marks.append(PopoverScript.MARK_PLAIN if at < onto.size() else PopoverScript.MARK_EMPTY)
		if at >= onto.size():
			after_icons.append(null)
	data["strips"] = [
		{"label": "Now on %s" % old_name, "icons": _icons(old_cards), "marks": now_marks},
		{"label": "After, on %s" % NEW_NAME, "icons": after_icons, "marks": after_marks},
		{"label": "To the bag", "icons": _icons(to_bag), "marks": PackedInt32Array(Array(range(to_bag.size())).map(func(_at: int) -> int: return PopoverScript.MARK_TO_BAG))},
	] as Array[Dictionary]
	data["summary"] = "%d cards move, %d go to the bag" % [onto.size(), to_bag.size()]


func _icons(ids: Array) -> Array:
	var out: Array = []
	for id: Variant in ids:
		out.append(ItemLooks.of(ItemKinds.CARD, StringName(id), _registry, _spells).get("icon"))
	return out


## A ground Keen Crystal staff's view, as Items tells it.
func _ground_view() -> Dictionary:
	var crystal: StaffBase = _staff(&"crystal")
	var rolled: StaffNumbers = _rolled()
	return {"kind": &"staff", "id": &"crystal", "name": NEW_NAME, "icon": null, "tier": LootTier.RARE, "head": crystal.head, "count": 1,
		"slots": rolled.slots, "cooldown": rolled.cooldown, "max_mana": rolled.max_mana, "mana_regen": rolled.mana_regen, "damage_mult": rolled.damage_mult,
		"cards": [] as Array[StringName], "description": ""}


## A popover over `menu`, its item card and action row hidden (what it would replace).
func _popover_on(menu: Node) -> PopoverScript:
	(menu.call("card") as CanvasItem).self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	(menu.get_node("Actions") as CanvasItem).visible = false
	var made: PopoverScript = PopoverScript.new()
	menu.add_child(made)
	return made


## The popover gone and `menu` as today.
func _drop(menu: Node, popover: PopoverScript) -> void:
	popover.queue_free()
	(menu.call("card") as CanvasItem).self_modulate = Color.WHITE
	(menu.get_node("Actions") as CanvasItem).visible = true


## `frames` frames, the popover stepped each (its owner's step, as a menu would).
func _ease(popover: PopoverScript, frames: int) -> void:
	for _frame in frames:
		popover.step(1.0 / 60.0)
		await settle(1)


## Down `screen`'s list until the Keen Crystal staff is picked.
func _pick_crystal(screen: Node, seat: int) -> bool:
	for _step in 8:
		var listed: Array = screen.call("candidates")
		var at: int = int(screen.call("pick"))
		if at >= 0 and at < listed.size() and (listed[at] as Dictionary).get("id") == &"crystal" and int((listed[at] as Dictionary).get("from_hand", -1)) < 0:
			return true
		tap(seat, &"quick_down")
		await settle(2)
	return false


## Up `screen`'s column to hand `hand`'s row.
func _go_hand(screen: Node, hand: int) -> void:
	for _step in 10:
		var at: Dictionary = screen.call("focused_slot")
		if int(at.get("at", -1)) == hand and int(at.get("kind", -1)) == 1:
			return
		tap(0, &"quick_up")
		await settle(2)


func _xbox(seat: int) -> void:
	var kinds: Array[int] = _input.get("_pad_kind")
	if seat < kinds.size():
		kinds[seat] = GlyphsScript.Kind.XBOX
