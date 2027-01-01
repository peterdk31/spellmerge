extends "res://tests/support/suite.gd"
## The items' popover where an item is offered (the owner, 2026-12-07: "stats (and comparisons)
## should be clearly visible for every item (also before picking them)"; 2026-12-21: base stats only,
## the same popover in the hints and the reward menu; hud/widgets/popover.gd, item_popover_data.gd,
## item_card_data.gd): a staff's base stats each compared with the hand it would go on, by sign,
## arrow and colour, no words; the hand first compared with (the first free one, else the same
## staff's, else RB) and X stepping it wherever it shows (the row shows X, the switch icon and the
## hand's glyph, the verb alone beside A); inline in the hint over a ground staff, over a shop's or
## altar's item, and under the reward menu's choices; narrower in a split screen; a rolled staff's own
## spread reaches it.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const ItemHintScript := preload("res://hud/widgets/item_hint.gd")
const PopoverScript := preload("res://hud/widgets/popover.gd")
const StatsScript := preload("res://hud/widgets/staff_base_stats.gd")
const ItemStatsScript := preload("res://hud/widgets/item_stats.gd")
const ItemCardDataScript := preload("res://hud/widgets/item_card_data.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const InventoryMirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const RewardMenuScript := preload("res://hud/menus/reward/reward_menu.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const ItemsScript := preload("res://gameplay/items/items.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"

const CRYSTAL: StaffBase = preload("res://content/wizard/staffs/crystal/crystal.tres")
const CURL: StaffBase = preload("res://content/wizard/staffs/curl/curl.tres")

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.events = _bus
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	_input.add_virtual_device(0)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_item_card_save.cfg")
	root.add_child(_hud)
	own(_hud)
	_bus.player_joined.emit(0)
	_bus.room_entered.emit(&"test_room", 0)


func _spells() -> SpellsScript:
	return root.get_node("Spells") as SpellsScript


## A staff's numbers as `numbers_of_plan` says them.
func _numbers(damage: float, delay: float, mana: float, spread: float, slots: int) -> Dictionary:
	return {&"damage": damage, &"delay": delay, &"mana": mana, &"spread": spread, &"slots": float(slots)}


## True when every row of `rows` is compared (a staff against another), none alone.
func _compared(rows: Array[Dictionary]) -> bool:
	return not rows.is_empty() and rows.all(func(row: Dictionary) -> bool: return int(row["way"]) != StatsScript.NONE)


func _row(rows: Array[Dictionary], key: StringName) -> Dictionary:
	for row: Dictionary in rows:
		if row["key"] == key:
			return row
	return {}


## Seat 0 owns staff 1 (a Curl staff of `cards`) on RB and nothing else on its hands unless `full`
## (then a Curl staff on every hand), as its events tell the HUD.
func _hold(cards: Array[StringName], full: bool = false) -> void:
	_bus.inventory_announced.emit(0, 7)
	var hands := PackedInt32Array([1, -1, -1, -1])
	for number in (4 if full else 1):
		_bus.owned_staff_changed.emit(0, number + 1, _spells().staff_view(cards, CURL))
		hands[number] = number + 1
	_bus.hands_changed.emit(0, hands)


func _hint() -> ItemHintScript:
	return _hud.get_item_hints().hint_of(0)


func _settle_hint() -> void:
	for frame in 12:
		_hud.step_hints(0.016)


## An unknown staff (no content to read) shows its name with no numbers, never fails.
func test_an_unknown_staff_shows_its_name_alone() -> void:
	var data := ItemCardDataScript.new()
	var subject: Dictionary = data.subject_of(0, {"kind": ItemKinds.STAFF, "id": &"no_such_staff", "name": "Odd staff"})
	check_equal(String(subject["name"]), "Odd staff", "its name")
	check(not subject.has("numbers"), "no numbers")


## A staff's numbers from its plan: its cycle's damage, its dearest cast's mana, its cooldown, spread
## and slots.
func test_a_plans_numbers_are_the_builders_reading() -> void:
	var plan: Dictionary = {"staff": CRYSTAL, "casts": [{"damage": 4.0, "mana": 5.0}, {"damage": 6.0, "mana": 9.0}]}
	var numbers: Dictionary = ItemStatsScript.numbers_of_plan(plan)
	check_equal(float(numbers[&"damage"]), 10.0, "the cycle's damage")
	check_equal(float(numbers[&"mana"]), 9.0, "the dearest cast's mana")
	check_equal(float(numbers[&"delay"]), CRYSTAL.cooldown, "its cooldown")
	check_equal(float(numbers[&"spread"]), CRYSTAL.spread, "its spread")
	check_equal(float(numbers[&"slots"]), float(CRYSTAL.slots), "its slots")
	check(ItemStatsScript.numbers_of_plan({}).is_empty(), "no plan, no numbers")


## The hand a staff is first compared with: the first free hand, else the hand of the same staff,
## else RB; X steps through the four, wrapping.
func test_the_hand_compared_with_and_its_steps() -> void:
	var data := ItemCardDataScript.new()
	var mirror: InventoryMirrorScript = data.mirror_of(0)
	var subject: Dictionary = {"kind": ItemKinds.STAFF, "id": &"crystal"}
	var curl_plan: Dictionary = {"staff": CURL, "name": "Curl staff", "cards": [], "casts": []}
	mirror.hear_staff(1, curl_plan)
	mirror.hear_hands(PackedInt32Array([1, -1, -1, -1]))
	check_equal(data.default_hand(0, subject), 1, "the first free hand (RT)")
	check_equal(data.against_words(0, subject, 1), "", "no words for a staff (the owner, 2026-12-21)")
	check(data.against_of(0, subject, 1).is_empty(), "nothing to compare with on it")
	check_equal(float(data.against_of(0, subject, 0)[&"slots"]), float(CURL.slots), "RB's base stats")
	check_equal(data.against_of(0, subject, 0), StatsScript.of_staff(CURL), "its staff's own, never its cards'")
	for number in [2, 3, 4]:
		mirror.hear_staff(number, curl_plan)
	mirror.hear_hands(PackedInt32Array([1, 2, 3, 4]))
	check_equal(data.default_hand(0, subject), 0, "every hand full, no same staff: RB")
	var crystal_plan: Dictionary = {"staff": CRYSTAL, "name": "Crystal staff", "cards": [], "casts": []}
	mirror.hear_staff(3, crystal_plan)
	check_equal(data.default_hand(0, subject), 2, "every hand full: the same staff's hand (LB)")
	check_equal(ItemCardDataScript.next_hand(0), 1, "RB steps to RT")
	check_equal(ItemCardDataScript.next_hand(3), 0, "LT back to RB")
	check_equal(ItemCardDataScript.hand_action(1), &"staff_2", "RT's glyph is its staff's cast button")
	check_equal(ItemCardDataScript.hand_action(-1), &"", "no hand, no button")
	check_equal(data.default_hand(0, {"kind": ItemKinds.CARD, "id": &"bolt"}), -1, "a card is compared with no hand")
	check_equal(data.against_words(0, {"kind": ItemKinds.RELIC, "id": &"ember_ward"}, -1), "slot free", "a relic with no slots told: a slot free")


## The hint over a ground staff shows its card, compared with the hand it would go on; its row says
## "Take" alone (the card names it) and beside it X, the switch icon and the glyph of the hand compared;
## X steps the hand, the rows and the glyph following; another staff starts at the default again.
func test_a_ground_staff_shows_its_card_and_x_steps_the_hand() -> void:
	_hold([&"bolt"], true)
	_hud.step_hints(0.016)
	var view: Dictionary = {"kind": ItemKinds.STAFF, "id": &"crystal", "name": "Keen Crystal staff", "tier": LootTier.UNCOMMON, "slots": 6, "cooldown": 0.15, "max_mana": 100.0, "damage_mult": 1.5, "cards": [&"bolt", &"bolt"]}
	_bus.item_near_changed.emit(0, 4, Vector2(50, 50), view)
	_settle_hint()
	var hint: ItemHintScript = _hint()
	var card: PopoverScript = hint.card()
	check(hint.visible and card.visible, "the popover shows over the ground staff")
	check_equal(card.title(), "Keen Crystal staff", "its name")
	check_equal(card.tag(), "UNCOMMON", "its tier's word")
	check(_compared(card.rows()), "every hand full: compared with RB's Curl staff")
	check_equal(card.note(), "", "no words in the comparison")
	check_equal(card.rows().size(), _base_stats(), "a row a base stat")
	check_equal(int(_row(card.rows(), &"damage_mult")["way"]), StatsScript.BETTER, "its damage factor beats the Curl's")
	check_equal(String(_row(card.rows(), &"damage_mult")["delta"]), "+0.5×", "by its sign and difference")
	check_equal(int(_row(card.rows(), &"spread")["way"]), StatsScript.SAME, "the same spread")
	check_equal(hint.title(), "Take", "the verb alone: the card names it")
	check_equal(hint.row().actions(), [&"take", &"alternate"] as Array[StringName], "A, then X")
	var compare: Dictionary = hint.row().entry_of(&"alternate")
	check_equal(int(compare.get(&"icon", 0)), ActionRowScript.Icon.SWITCH, "X's switch icon")
	check_equal(StringName(compare.get(&"after", &"")), &"staff_1", "and RB's glyph after it")
	check(not compare.has(&"lead") and not compare.has(&"name"), "no words for X")
	check(hint.row().glyph_of(&"staff_1") != null, "RB's glyph drawn")
	check_equal(_hud.get_item_hints().compared_hand(0), 0, "RB compared")
	check(_hud.get_item_hints().cycle(0), "X steps the hand")
	_settle_hint()
	check_equal(_hud.get_item_hints().compared_hand(0), 1, "now RT")
	check(_compared(card.rows()), "the popover follows: RT's Curl staff")
	check_equal(StringName(hint.row().entry_of(&"alternate").get(&"after", &"")), &"staff_2", "and the row shows RT's glyph")
	for step in 3:
		_hud.get_item_hints().cycle(0)
	_settle_hint()
	check_equal(_hud.get_item_hints().compared_hand(0), 0, "round to RB again")
	_bus.item_near_changed.emit(0, 5, Vector2(80, 50), view)
	_hud.get_item_hints().cycle(0)
	check_equal(_hud.get_item_hints().compared_hand(0), 1, "stepped on item 5")
	_bus.item_near_changed.emit(0, 6, Vector2(90, 50), view)
	check_equal(_hud.get_item_hints().compared_hand(0), 0, "another item starts at the default hand")
	_bus.item_near_changed.emit(0, -1, Vector2.ZERO, {})
	_settle_hint()
	check(not hint.visible, "gone with the item")


## A frame with nothing new does not lay a hint with no card out again, hidden or a note (each of the four was,
## every frame: a card that never showed anything is 0 wide, never the width it may take).
func test_a_hint_with_no_card_is_not_laid_out_every_frame() -> void:
	_hud.step_hints(0.016)
	var hint: ItemHintScript = _hint()
	for note: bool in [false, true] as Array[bool]:
		if note:
			hint.show_note(0, "Warden picked")
		check(not hint.card().visible, "no card")
		# Laid out once as it is (a hint never shown was not yet).
		hint.set_compact(true)
		hint.set_compact(false)
		var as_laid: Vector2 = hint.size
		hint.size = as_laid + Vector2(8.0, 8.0)
		hint.set_compact(false)
		check_equal(hint.size, as_laid + Vector2(8.0, 8.0), "asked for the width it has: left as it is (a note: %s)" % note)
		hint.set_compact(true)
		check_equal(hint.size, as_laid, "another width: laid out")
		hint.set_compact(false)


## At an altar X steps the hand compared, as everywhere (the owner, 2026-12-07); Y steps the actions.
func test_x_at_an_altar_steps_the_hand_and_y_its_actions() -> void:
	_hold([&"bolt"], true)
	var view: Dictionary = {"kind": ItemKinds.STAFF, "id": &"crystal", "count": 1, "name": "Crystal staff", "icon": null, "price": 12, "cards": [&"bolt"], "altar": 2, "altar_title": "Staff altar", "more": [{"what": &"sell", "id": &"bolt", "name": "Bolt", "coins": 2}]}
	_bus.shelf_near_changed.emit(0, 8, Vector2(40, 40), view)
	_settle_hint()
	check_equal(_hud.get_item_hints().compared_hand(0), 0, "RB compared")
	check(_hint().card().visible, "the popover while A buys")
	check_equal(_hint().title(), "Buy Crystal staff (12)", "at an altar the row names the item (its card has no name line)")
	check_equal(_hint().row().actions(), [&"take", &"alternate", &"extra"] as Array[StringName], "A, X's compare, Y's next")
	check(_hud.get_item_hints().cycle(0), "X steps the hand at an altar too")
	_settle_hint()
	check_equal(_hud.get_item_hints().compared_hand(0), 1, "RT now")
	check(_hint().title().begins_with("Buy"), "still the buy")
	check(_hud.get_item_hints().step_action(0), "Y steps the altar")
	_settle_hint()
	check(_hint().title().begins_with("Sell"), "to the sale")
	check_equal(_hud.get_item_hints().compared_hand(0), -1, "no card for a sale, no hand")
	check(not _hud.get_item_hints().cycle(0), "and X steps nothing")
	check_equal(_hint().row().actions(), [&"take", &"extra"] as Array[StringName], "no X on the row")
	_hud.get_item_hints().step_action(0)
	_settle_hint()
	check_equal(_hud.get_item_hints().compared_hand(0), 1, "back at the buy: still RT")


## A relic is compared with the relics worn (`relics_worn_changed`): a slot free, else each worn one
## named, nothing chosen for the player; the shown card follows a change of what is worn.
func test_a_relic_is_compared_with_the_relics_worn() -> void:
	var data: ItemCardDataScript = _hud.get_item_hints().card_data
	var relic: Dictionary = {"kind": ItemKinds.RELIC, "id": &"ember_ward"}
	_bus.relics_worn_changed.emit(0, [&"ember_ward", &""] as Array[StringName])
	_hud.step_hints(0.016)
	check_equal(data.against_words(0, relic, -1), "slot free", "one slot free")
	var before: int = data.version_of(0)
	_bus.relics_worn_changed.emit(0, [&"ember_ward", &"ember_ward"] as Array[StringName])
	_hud.step_hints(0.016)
	check(data.version_of(0) > before, "a change of what is worn makes the card again")
	var words: String = data.against_words(0, relic, -1)
	check(words.begins_with("replaces ") and words.ends_with("?") and words.contains(" or "), "every slot full: each worn one named, a question (%s)" % words)
	check_equal(data.against_words(1, relic, -1), "slot free", "another seat's own")


## At an altar the comparison is on the hint's own card (the owner, 2026-12-07: no extra panel): the
## row names the item, the card has no name or tier of its own; a shop's item keeps its card's name.
func test_an_altar_shows_the_comparison_on_its_own_card() -> void:
	_hold([&"bolt"], true)
	var view: Dictionary = {"kind": ItemKinds.STAFF, "id": &"crystal", "count": 1, "name": "Crystal staff", "icon": null, "price": 12, "cards": [&"bolt"], "altar": 2, "altar_title": "Staff altar", "more": []}
	_bus.shelf_near_changed.emit(0, 8, Vector2(40, 40), view)
	_settle_hint()
	var hint: ItemHintScript = _hint()
	check_equal(hint.title(), "Buy Crystal staff (12)", "the row names the item")
	check(hint.card().visible and hint.card().is_headless(), "the popover under it, with no name line")
	check(hint.card().inline, "inline: the hint's frame round it")
	check(_compared(hint.card().rows()), "the comparison on it")
	check_equal(hint.card().rows().size(), _base_stats(), "every base stat")
	var shop: Dictionary = view.duplicate()
	shop.erase("altar")
	_bus.shelf_near_changed.emit(0, 9, Vector2(40, 40), shop)
	_settle_hint()
	check(not hint.card().is_headless(), "a shop's item: the popover names it")
	check_equal(hint.title(), "Buy (12)", "and the row the verb alone")


## A hand told before its staff's plan counts as free, and compared as empty.
func test_a_hand_with_no_plan_yet_is_free() -> void:
	var data := ItemCardDataScript.new()
	var mirror: InventoryMirrorScript = data.mirror_of(0)
	mirror.hear_hands(PackedInt32Array([1, -1, -1, -1]))
	var subject: Dictionary = {"kind": ItemKinds.STAFF, "id": &"crystal"}
	check_equal(data.default_hand(0, subject), 0, "RB's staff not yet told: RB is free")
	check(data.against_of(0, subject, 0).is_empty(), "and compared with nothing")
	check_equal(data.against_words(0, subject, 0), "", "no words for a staff")


## A free hand: the staff is compared with nothing, its numbers alone; the hands changing while it is
## shown make the card again.
func test_a_free_hand_compares_with_nothing_and_a_change_of_hands_remakes_it() -> void:
	_hold([&"bolt"])
	_hud.step_hints(0.016)
	_bus.item_near_changed.emit(0, 4, Vector2(50, 50), {"kind": ItemKinds.STAFF, "id": &"crystal", "name": "Crystal staff", "cards": [&"bolt"]})
	_settle_hint()
	var card: PopoverScript = _hint().card()
	check_equal(_hud.get_item_hints().compared_hand(0), 1, "the first free hand: RT")
	for row: Dictionary in card.rows():
		check_equal(int(row["way"]), StatsScript.NONE, "%s: alone" % row["key"])
	_bus.owned_staff_changed.emit(0, 2, _spells().staff_view([&"bolt"], CURL))
	_bus.hands_changed.emit(0, PackedInt32Array([1, 2, 3, 4]))
	for number in [3, 4]:
		_bus.owned_staff_changed.emit(0, number, _spells().staff_view([&"bolt"], CURL))
	_settle_hint()
	check_equal(_hud.get_item_hints().compared_hand(0), 0, "hands full now: compared with RB")
	check(_compared(card.rows()), "against RB's Curl staff")


## A card on the ground shows its icon and what it does; no comparison and no X words.
func test_a_ground_card_shows_its_description() -> void:
	_bus.item_near_changed.emit(0, 4, Vector2(50, 50), {"kind": ItemKinds.CARD, "id": &"bolt", "name": "Bolt"})
	_settle_hint()
	var card: PopoverScript = _hint().card()
	check(card.visible, "a card's popover shows")
	check(card.rows().is_empty(), "no stats to compare")
	check(not card.description_lines().is_empty(), "its description")
	check_equal(card.note(), "", "compared with nothing")
	check_equal(_hint().row().actions(), [&"take"] as Array[StringName], "no X on the row")
	check(not _hud.get_item_hints().cycle(0), "X does nothing here")


## A shop's staff to buy shows its card under "Buy", compared as a ground one.
func test_a_shop_item_shows_its_card() -> void:
	_hold([&"bolt"], true)
	_bus.shelf_near_changed.emit(0, 8, Vector2(40, 40), {"kind": ItemKinds.STAFF, "id": &"crystal", "count": 1, "name": "Crystal staff", "icon": null, "price": 12, "cards": [&"bolt"]})
	_settle_hint()
	var hint: ItemHintScript = _hint()
	check_equal(hint.title(), "Buy (12)", "Buy and its price; the popover names it")
	check(hint.card().visible, "the popover under it")
	check(_compared(hint.card().rows()), "compared with RB")
	check_equal(hint.row().actions(), [&"take", &"alternate"] as Array[StringName], "X steps the hand at a shop")
	check(_hud.get_item_hints().cycle(0), "and does")
	check_equal(_hud.get_item_hints().compared_hand(0), 1, "RT now")


## The reward menu shows the focused choice's card under its row, a staff's compared with its hand;
## room is kept for the tallest, so moving the focus changes no height.
func test_the_reward_menu_shows_the_focused_choices_card() -> void:
	_hold([&"bolt"], true)
	var choices: Array[Dictionary] = [
		{"kind": ItemKinds.STAFF, "id": &"crystal", "count": 1, "name": "Crystal staff", "icon": null, "description": "", "tier": LootTier.RARE, "damage_mult": 1.5, "cards": [&"bolt", &"bolt"]},
		{"kind": ItemKinds.RELIC, "id": &"ember_ward", "count": 1, "name": "Ember Ward", "icon": null, "description": "Fire never hurts you."},
	]
	_bus.reward_rolled.emit(0, 3, choices, true)
	_bus.rewards_waiting_changed.emit(0, [{"offer": 3, "here": true, "choices": choices}] as Array[Dictionary])
	_bus.reward_near_changed.emit(0, 3, Vector2(30, 30))
	_hud.step_hints(0.016)
	# A reward reroll held: Y shows (none held, no Y).
	_bus.bag_changed.emit(0, &"currency", [RerollBase.REWARD] as Array[StringName], PackedInt32Array([1]), -1, PackedInt32Array())
	var menu: RewardMenuScript = _hud.get_node("Root/Reward1") as RewardMenuScript
	check(menu.open_menu(3), "it opens")
	for frame in 12:
		menu.step()
	var detail: PopoverScript = menu.detail()
	check(detail.visible and detail.inline, "the popover under the row, inline")
	check_equal(detail.title(), "Crystal staff", "the focused choice's")
	check_equal(detail.tag(), "RARE", "its tier")
	check(_compared(detail.rows()), "compared with its hand")
	check_equal(int(_row(detail.rows(), &"damage_mult")["way"]), StatsScript.BETTER, "its damage factor beats the Curl's")
	check(detail.strips().is_empty() and detail.description_lines().is_empty(), "brief: its card above shows its cards and words")
	var height: float = menu.full_height()
	_focus.focus(0, menu.cards()[1])
	for frame in 12:
		menu.step()
	check_equal(detail.title(), "Ember Ward", "the next choice's popover")
	check_equal(detail.note(), "slot free", "a relic: a slot free")
	check_equal(menu.full_height(), height, "the menu's height kept")
	var box := Rect2(Vector2.ZERO, Vector2(menu.size.x, menu.full_height()))
	check(box.encloses(Rect2(detail.position, Vector2(detail.popover_width(), detail.full_height()))), "the popover inside the menu")
	check_equal(menu.actions().actions(), [&"accept", &"extra", &"back"] as Array[StringName], "a relic: A takes, Y rerolls, B closes, no X")
	check(box.encloses(Rect2(menu.actions().position, menu.actions().size)), "the action row inside the menu")


## The reward menu's X steps the focused staff's hand compared, as the hint's; it never rerolls (Y
## does); its row shows A "Take", X with the hand's glyph and Y the reroll icon; a choice focused anew starts
## at its default hand; the row cross-fades as it changes.
func test_x_in_the_reward_menu_steps_the_hand_and_y_rerolls() -> void:
	_hold([&"bolt"], true)
	var asked: Array = []
	_bus.reward_reroll_requested.connect(func(seat: int, offer: int) -> void: asked.append([seat, offer]))
	var choices: Array[Dictionary] = [
		{"kind": ItemKinds.STAFF, "id": &"crystal", "count": 1, "name": "Crystal staff", "icon": null, "description": "", "tier": LootTier.RARE, "cards": [&"bolt"]},
		{"kind": ItemKinds.RELIC, "id": &"ember_ward", "count": 1, "name": "Ember Ward", "icon": null, "description": "Fire never hurts you."},
	]
	_bus.rewards_waiting_changed.emit(0, [{"offer": 3, "here": true, "choices": choices}] as Array[Dictionary])
	# A reward reroll held: Y shows (none held, no Y).
	_bus.bag_changed.emit(0, &"currency", [RerollBase.REWARD] as Array[StringName], PackedInt32Array([1]), -1, PackedInt32Array())
	var menu: RewardMenuScript = _hud.get_node("Root/Reward1") as RewardMenuScript
	check(menu.open_menu(3), "it opens")
	for frame in 12:
		menu.step()
	var row: ActionRowScript = menu.actions()
	check_equal(row.actions(), [&"accept", &"alternate", &"extra", &"back"] as Array[StringName], "A, X, Y, B")
	check_equal(row.words(), "Take", "A's one word")
	check_equal(int(row.entry_of(&"extra").get(&"icon", 0)), ActionRowScript.Icon.REROLL, "Y's reroll icon (the owner, 2026-12-07)")
	check(not row.entry_of(&"extra").has(&"lead"), "and no word")
	check_equal(StringName(row.entry_of(&"alternate").get(&"after", &"")), &"staff_1", "X's hand glyph: RB")
	var height: float = menu.full_height()
	_focus.alternate.emit(0, menu.cards()[0])
	check(asked.is_empty(), "X rerolls nothing")
	check_equal(menu.compared_hand(), 1, "X steps the hand to RT")
	check(row.is_moving(), "the row cross-fades to the new hand")
	var widths: Array[float] = []
	for frame in 12:
		menu.step()
		widths.append(row.width_now())
	check(not row.is_moving(), "and settles")
	for at in range(1, widths.size()):
		check(absf(widths[at] - widths[at - 1]) <= 4.0, "its width eases, never one jump (%s)" % [widths])
	check(_compared(menu.detail().rows()), "the popover follows: RT's Curl staff")
	check_equal(StringName(row.entry_of(&"alternate").get(&"after", &"")), &"staff_2", "and the row's glyph")
	check_equal(menu.full_height(), height, "no height change")
	_focus.extra.emit(0, menu.cards()[0])
	check_equal(asked, [[0, 3]], "Y rerolls the offer shown")
	_bus.reward_reroll_refused.emit(0, 3)
	_focus.focus(0, menu.cards()[1])
	_focus.focus(0, menu.cards()[0])
	check_equal(menu.compared_hand(), 0, "focused anew: its default hand again")


## The action row cross-fades a change over frames, its width easing, never in one jump; the same
## entries again change nothing.
func test_the_action_row_cross_fades() -> void:
	var row := ActionRowScript.new()
	root.add_child(row)
	own(row)
	row.show_entries(0, [ActionRowScript.entry(&"take", "Take")])
	check(not row.is_moving(), "its first entries at once")
	var narrow: float = row.width_now()
	check(narrow > 0.0, "as wide as its glyph and word")
	var wide: Array[Dictionary] = [ActionRowScript.entry(&"take", "Take"), ActionRowScript.entry(&"alternate", "", ActionRowScript.Icon.SWITCH, &"staff_2")]
	row.show_entries(0, wide)
	check(row.is_moving() and row.shown_share() == 0.0, "a change starts to fade in")
	check_equal(row.width_now(), narrow, "from the old width")
	var last: float = narrow
	for frame in ActionRowScript.FADE_FRAMES:
		row.step()
		check(row.width_now() >= last, "the width eases out")
		last = row.width_now()
	check(not row.is_moving() and row.shown_share() == 1.0, "faded in")
	check(row.width_now() > narrow + ActionRowScript.LayerScript.ICON_WIDTH, "the switch icon and RT's glyph take room")
	row.show_entries(0, wide.duplicate(true))
	check(not row.is_moving(), "the same entries change nothing")
	# The review's: a change mid-fade waits for the fade to end, so the fading layer never pops.
	row.show_entries(0, [ActionRowScript.entry(&"take", "Buy")])
	row.step()
	var share: float = row.shown_share()
	row.show_entries(0, [ActionRowScript.entry(&"take", "Open")])
	check_equal(row.shown_share(), share, "the fade goes on as it was")
	check_equal((row.get_child(row.get_child_count() - 1).get("entries") as Array)[0].get(&"lead", ""), "Buy", "the drawn entries kept meanwhile")
	check_equal(row.words(), "Open", "the latest change is what it says")
	for frame in ActionRowScript.FADE_FRAMES * 3:
		row.step()
	check_equal(row.words(), "Open", "then the latest change, faded in")
	check(not row.is_moving(), "and at rest")
	# The review's: a change after a settled fade (the layers swapped twice) still shows its entries.
	row.show_entries(0, [ActionRowScript.entry(&"take", "Buy")])
	for frame in ActionRowScript.FADE_FRAMES:
		row.step()
	row.show_entries(0, [], false)
	row.show_entries(0, wide, false)
	for layer: Node in row.get_children():
		var shown: CanvasItem = layer as CanvasItem
		if shown.visible:
			check_equal(shown.get("entries"), wide, "the visible layer holds the entries")
	var visible_layers: int = 0
	for layer: Node in row.get_children():
		if (layer as CanvasItem).visible and not (layer.get("entries") as Array).is_empty():
			visible_layers += 1
	check_equal(visible_layers, 1, "the entries shown are drawn")


## A rolled staff's own spread (run loop RL5a) is in the ground view, so the card shows the real
## number, not its staff's (view values only; the owner's of 2026-12-07).
func test_a_rolled_staffs_spread_reaches_the_card() -> void:
	var numbers: StaffNumbers = StaffNumbers.of_base(CRYSTAL)
	numbers.spread = CRYSTAL.spread + 4.5
	var stack: ItemStack = ItemStack.of_rolled(CRYSTAL, numbers, [&"bolt"] as Array[StringName])
	var items := ItemsScript.new()
	own(items)
	var view: Dictionary = items.view_of(GroundItem.make(1, Vector2.ZERO, stack, ""))
	check_equal(float(view.get("spread", -1.0)), numbers.spread, "the view says the rolled spread")
	var data := ItemCardDataScript.new()
	data.spells = _spells()
	data.registry = root.get_node("Registry")
	var subject: Dictionary = data.subject_of(0, view)
	check_equal(float((subject["stats"] as Dictionary)[&"spread"]), numbers.spread, "and the popover shows it")
	check(float((subject["stats"] as Dictionary)[&"spread"]) != CRYSTAL.spread, "not the base staff's")


## Narrow (a quarter of a split screen): short labels; wide: two columns of stats.
func test_compact_and_columns() -> void:
	var card := PopoverScript.new()
	card.inline = true
	root.add_child(card)
	own(card)
	card.fit_width(ItemHintScript.CARD_WIDTH_COMPACT)
	var data: Dictionary = {"title": "Crystal staff", "rows": StatsScript.compare(StatsScript.of_staff(CRYSTAL), {})}
	card.show_popover(data)
	check(card.compact(), "narrow: compact")
	check_equal(card.columns(), 1, "one column")
	var narrow: float = card.full_height()
	card.fit_width(300.0)
	check(not card.compact(), "wide: full labels")
	check_equal(card.columns(), 2, "two columns")
	check(card.full_height() < narrow, "two columns are shorter")
	check_equal(card.measure(data), card.full_height(), "measure says its height")


## The flat look: its words are the thin face's and it follows the Text size: Large lays it out
## taller, its height easing there over frames, never in one jump.
func test_the_popover_follows_the_text_size() -> void:
	var card := PopoverScript.new()
	card.inline = true
	root.add_child(card)
	own(card)
	card.fit_width(150.0)
	card.show_popover({"title": "Crystal staff", "tag": "UNCOMMON", "rows": StatsScript.compare(StatsScript.of_staff(CRYSTAL), StatsScript.of_staff(CURL))})
	for frame in 20:
		card.step(0.016)
	var normal: float = card.full_height()
	UiText.apply(TextSize.LARGE)
	card.notification(Control.NOTIFICATION_THEME_CHANGED)
	var large: float = card.full_height()
	check(card.is_moving(), "its height eases to the new one")
	var heights: Array[float] = []
	for frame in 40:
		card.step(0.016)
		heights.append(card.height_now())
	UiText.apply(TextSize.NORMAL)
	card.notification(Control.NOTIFICATION_THEME_CHANGED)
	check(large > normal, "taller at Large: %s to %s" % [normal, large])
	check_equal(heights[-1], large, "and stands at it")
	check(heights[0] < large, "not in one jump: %s" % [heights.slice(0, 4)])
	check_equal(card.full_height(), normal, "back at Normal")


## The action row: slim chips beside the thin words, and Large lays it out wider and taller.
func test_the_action_row_is_slim_and_follows_the_text_size() -> void:
	var row := ActionRowScript.new()
	root.add_child(row)
	own(row)
	row.bind(_input)
	row.show_entries(0, [ActionRowScript.entry(&"take", "Take"), ActionRowScript.entry(&"alternate", "", ActionRowScript.Icon.SWITCH, &"staff_2")], false)
	check_equal(row.glyph_of(&"take").chip_size(), ActionGlyphScript.Size.SLIM, "a slim chip")
	var normal := Vector2(row.width_now(), ActionRowScript.height())
	check_equal(row.size.y, normal.y, "as tall as a row")
	UiText.apply(TextSize.LARGE)
	row.notification(Control.NOTIFICATION_THEME_CHANGED)
	check(row.is_moving(), "its width eases to the new one")
	var widths: Array[float] = []
	for frame in ActionRowScript.FADE_FRAMES + 1:
		row.step()
		widths.append(row.width_now())
	var large := Vector2(row.width_now(), ActionRowScript.height())
	var tall: float = row.size.y
	UiText.apply(TextSize.NORMAL)
	row.notification(Control.NOTIFICATION_THEME_CHANGED)
	for frame in ActionRowScript.FADE_FRAMES + 1:
		row.step()
	check(large.x > normal.x and large.y > normal.y, "wider and taller at Large: %s to %s" % [normal, large])
	check(widths[0] < large.x and widths[0] > normal.x, "over frames, not in one jump: %s" % [widths])
	check_equal(tall, large.y, "laid out at Large's height")
	check_equal(row.width_now(), normal.x, "back at Normal")


## The hint follows the Text size too: laid out again at its next frame, its lower edge kept.
func test_the_hint_follows_the_text_size() -> void:
	var hint: ItemHintScript = _hint()
	hint.show_item(0, 3, {"name": "Wild star", "line": "A card"}, ItemHintScript.VERB)
	_settle_hint()
	var normal: Vector2 = hint.size
	var bottom: float = hint.position.y + hint.size.y
	UiText.apply(TextSize.LARGE)
	hint.notification(Control.NOTIFICATION_THEME_CHANGED)
	hint.row().notification(Control.NOTIFICATION_THEME_CHANGED)
	for frame in 8:
		hint.step(0.016)
	var large: Vector2 = hint.size
	var large_bottom: float = hint.position.y + hint.size.y
	UiText.apply(TextSize.NORMAL)
	hint.notification(Control.NOTIFICATION_THEME_CHANGED)
	hint.row().notification(Control.NOTIFICATION_THEME_CHANGED)
	for frame in 8:
		hint.step(0.016)
	check(large.x > normal.x and large.y > normal.y, "bigger at Large: %s to %s" % [normal, large])
	check_equal(large_bottom, bottom, "its lower edge kept over the item")
	check_equal(hint.size, normal, "back at Normal")


## A rune shrine's pile of Runedust (meta progression MP5c) is no item: its card shows Runedust's icon
## and the words Rewards gave, never a lookup of an item it is not.
func test_a_shrine_s_pile_shows_runedust_s_look() -> void:
	var data := ItemCardDataScript.new()
	var subject: Dictionary = data.subject_of(0, {"kind": MetaRules.PILE_KIND, "id": MetaRules.PILE_KIND, "count": 20, "name": "20 Runedust", "description": "Kept for the hub."})
	check(subject["icon"] is Texture2D, "Runedust's icon")
	check_equal([subject["name"], subject["description"], subject["count"]], ["20 Runedust", "Kept for the hub.", 20], "its name, words and count as said")


## How many base stats every staff shows: all but those only some have.
func _base_stats() -> int:
	return StatsScript.STATS.filter(func(stat: Dictionary) -> bool: return not bool(stat.get("rare", false))).size()
