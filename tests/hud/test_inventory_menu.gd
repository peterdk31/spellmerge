extends "res://tests/support/suite.gd"
## Tests for the Inventory tab (hud/menus/inventory/; the owner, 2026-12-07: "the inventory is just
## to view and drop items"): Select opens Equipment, RB goes on to the Inventory, Select there closes it
## (so do B in its column and Start), LB / RB from anywhere go back to Equipment; the pad's flow (the
## owner, 2026-12-16): up and down wrap round on a fresh press and stop on a held one, a list pages a
## screen, and the bag and each bag's pick are kept for the seat until the run ends; it lists
## every bag with how full it is and the focused bag's things (staffs with the hands' marked, a card
## at each level, sigils with those on a staff marked, relics with WORN, potions, coins and keys), each
## with the item card; X drops the pick where it can be dropped (a sigil on a staff cannot), and
## nothing is equipped, worn, bound or used here; a refusal shows its words; it answers only its
## owner; four seats each have theirs in their quarter; Large text fits; what an earlier wizard held
## is forgotten when the seat's wizard is said anew. The wizard is real (the real registry and spell
## runtime), so every request is answered as in the game.
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const InventoryScript := preload("res://hud/menus/inventory/inventory_menu.gd")
const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
## Loaded when needed, not preloaded: this scene is also the "Hud" autoload.
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_no_save.cfg"

const STEP: float = 0.0625
const STAFFS: StringName = &"staffs"
const CARDS: StringName = &"cards"

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
var _world: WizardFixture
var _wizard: Actor
## The staffs: RB's, RT's and one in the bag.
var _short: StaffBase
var _long: StaffBase
var _bagged: StaffBase
## Every staff_hand_requested [player, staff, hand] and bag_drop_requested [player, bag, id, staff].
var _hand_asks: Array = []
var _drop_asks: Array = []
var _dropped: Array[ItemStack] = []


func before_each() -> void:
	_world = WizardFixture.new(root)
	own(_world.registry)
	_bus = own(_world.bus) as EventsScript
	_input = own(_world.input) as InputManagerScript
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	own(_world.projectiles)
	own(_world.spells)
	own(_world.combat)
	own(_world.table)
	own(_world.frames)
	_hand_asks.clear()
	_drop_asks.clear()
	_dropped.clear()
	_bus.staff_hand_requested.connect(func(player: int, staff: int, hand: int, _body: int) -> void: _hand_asks.append([player, staff, hand]))
	_bus.bag_drop_requested.connect(func(player: int, bag: StringName, id: StringName, staff: int, _body: int, _level: int = 0) -> void: _drop_asks.append([player, bag, id, staff]))
	_bus.item_drop_requested.connect(func(_actor: int, stack: ItemStack) -> void: _dropped.append(stack))
	_hud = own((load(HUD_SCENE_PATH) as PackedScene).instantiate()) as HudScript
	_hud.events = _bus
	_hud.settings = SettingsFile.new(NO_SAVE)
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.spells = _world.spells
	root.add_child(_hud)
	_short = _staff(&"short", 4, 0.5, 100.0)
	_long = _staff(&"long", 6, 0.8, 100.0)
	_bagged = _staff(&"bagged", 8, 0.2, 60.0)


func after_each() -> void:
	UiText.apply(TextSize.NORMAL)
	super.after_each()


func _staff(id: StringName, slots: int, cooldown: float, mana: float) -> StaffBase:
	var made := StaffBase.new()
	made.id = id
	made.slots = slots
	made.cooldown = cooldown
	made.max_mana = mana
	return made


## Player 0's wizard: `_short` on RB with a bolt, `_long` on RT, `_bagged` as staff 4 in the bag,
## the dev bag of cards; in a room.
func _start() -> void:
	_input.add_virtual_device(0)
	_wizard = own(_world.wizard(0, Vector2.ZERO, [[&"bolt"], [], [], []], null, true, [_short, _long, null, null] as Array[StaffBase])) as Actor
	check(_wizard.inventory.add(ItemStack.of_staff(_bagged)), "a staff in the bag")
	_bus.player_joined.emit(0)
	_bus.room_entered.emit(&"test_room", 0)


func _tap(action: StringName) -> void:
	_input.send_virtual(0, action, 1.0)
	_input.send_virtual(0, action, 0.0)


func _frame() -> void:
	_hud.poll()
	_focus.poll()
	_hud.step_corners()
	for player in 4:
		_inventory(player).step(STEP)
		_hud.get_equipment(player).step(STEP)
	_world.step_one(_wizard)


func _inventory(player: int = 0) -> InventoryScript:
	return _hud.get_inventory(player)


## Select opens the Select menu on Equipment; RB goes on to the Inventory tab.
func _open() -> InventoryScript:
	_tap(&"inventory")
	_frame()
	if not _inventory().is_open():
		# Select opens the Select menu on the tab last shown (the owner, 2026-12-16): Equipment at first.
		check(_hud.get_equipment(0).is_open(), "Select opens Equipment first")
		_tap(&"page_next")
		_frame()
	# A frame for the panels to see it (they look each frame, `step_corners`).
	_frame()
	return _inventory()


## Into bag `bag`'s list (down the column from the first bag, then A).
func _enter(bag: StringName) -> void:
	var at: int = ItemKinds.BAGS.find(bag)
	check(at >= 0, "%s is a bag" % bag)
	for _step in ItemKinds.BAGS.size():
		if _inventory().focused_bag() == bag:
			break
		_press(&"quick_down")
	check_equal(_inventory().focused_bag(), bag, "on %s" % bag)
	_press(&"accept")
	check(_inventory().in_list(), "in %s's list" % bag)


## Pick the row whose `key` is `value` in the open list.
func _pick(key: String, value: Variant) -> Dictionary:
	var rows: Array[Dictionary] = _inventory().rows()
	var at: int = -1
	for row in rows.size():
		if rows[row][key] == value:
			at = row
			break
	check(at >= 0, "a row with %s %s" % [key, value])
	for _step in rows.size():
		if _inventory().pick() == at:
			break
		_press(&"quick_down")
	return _inventory().picked()


func _press(action: StringName, seat: int = 0) -> void:
	_tap(action) if seat == 0 else _tap_seat(seat, action)
	_frame()


func _tap_seat(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)


func test_select_opens_equipment_then_the_inventory_and_closes_it() -> void:
	_start()
	var inventory: InventoryScript = _open()
	check(inventory.is_open(), "Select twice: the Inventory tab")
	check(not _hud.get_equipment(0).is_open(), "Equipment gave way to it")
	check(_input.is_captured(0), "the wizard stands still meanwhile")
	check(not _hud.get_panel(0).visible, "the corner panel hides under it")
	check_equal(inventory.focused_bag(), STAFFS, "the focus on the first bag")
	check_equal(inventory.bag_rects().size(), ItemKinds.BAGS.size(), "a row a bag")
	check_equal(inventory.mirror().fill_text(STAFFS), "1/∞", "the staff bag: one staff off a hand, no limit")
	_press(&"inventory")
	check(not inventory.is_open(), "Select there closes it")
	_frame()
	check(not inventory.is_open() and not _hud.get_equipment(0).is_open(), "the press that closed it opens nothing")
	_open()
	_press(&"back")
	check(not inventory.is_open(), "B in the column closes it")
	_frame()
	_open()
	_press(&"pause")
	check(not inventory.is_open() and not _hud.get_pause_menu().is_open(), "Start closes it, no pause menu over it")


func test_lb_rb_go_back_to_equipment_from_anywhere() -> void:
	_start()
	var inventory: InventoryScript = _open()
	_press(&"quick_up")
	check_equal(inventory.focused_bag(), ItemKinds.BAGS.back(), "up from the first bag: round to the last (the tab row is no stop)")
	_press(&"page_prev")
	check(not inventory.is_open() and _hud.get_equipment(0).is_open(), "LB on a bag: back to Equipment")
	_press(&"page_next")
	check(inventory.is_open(), "RB: the Inventory again")
	check_equal(inventory.focused_bag(), ItemKinds.BAGS.back(), "on the bag it was on")
	_enter(STAFFS)
	_press(&"page_next")
	check(not inventory.is_open() and _hud.get_equipment(0).is_open(), "RB in a list: round to Equipment")


func test_up_and_down_wrap_on_a_fresh_press_and_stop_on_a_held_one() -> void:
	_start()
	var inventory: InventoryScript = _open()
	inventory.move(Vector2i.UP, true)
	check_equal(inventory.focused_bag(), STAFFS, "a held repeat stops at the first bag")
	_enter(STAFFS)
	var count: int = inventory.rows().size()
	for _step in count + 1:
		inventory.move(Vector2i.DOWN, true)
	check_equal(inventory.pick(), count - 1, "held: the pick stops at the list's end")
	_press(&"quick_down")
	check_equal(inventory.pick(), 0, "a fresh press: round to its first")
	_press(&"quick_up")
	check_equal(inventory.pick(), count - 1, "and back round to its last")


func test_a_list_pages_a_screen_and_stops_at_its_ends() -> void:
	_start()
	for at in 14:
		check(_wizard.inventory.add(ItemStack.of_staff(_staff(StringName("spare_%d" % at), 4, 0.5, 100.0))), "spare staff %d" % at)
	var inventory: InventoryScript = _open()
	inventory.page(1)
	check(not inventory.in_list() and inventory.focused_bag() == STAFFS, "paging the column moves nothing")
	_enter(STAFFS)
	var count: int = inventory.rows().size()
	var shown: int = 0
	shown = mini(count, inventory.list_rows())
	check(count > shown, "more staffs (%d) than the list shows (%d)" % [count, shown])
	_press(&"staff_2")
	check_equal(inventory.pick(), mini(shown, count - 1), "a page down: a screen on")
	for _step in count:
		_press(&"staff_2")
	check_equal(inventory.pick(), count - 1, "stops at the end, no wrap")
	for _step in 20:
		_frame()
	var bottom: float = inventory.list_offset()
	check(bottom > 0.0, "scrolled down: %.2f rows" % bottom)
	# Smooth: a page back glides over several frames, never in one jump.
	_press(&"staff_4")
	check(inventory.list_offset() > 0.0 and inventory.list_offset() < bottom, "a frame after the page the list is on its way: %.2f" % inventory.list_offset())
	var frames: int = 1
	while inventory.is_moving() and frames < 60:
		_frame()
		frames += 1
	check(frames >= 3, "the page took %d frames" % frames)
	check(inventory.list_offset() < bottom, "and settles a screen up")
	for _step in count:
		_press(&"staff_4")
	check_equal(inventory.pick(), 0, "and at the start")


func test_it_opens_on_its_bag_and_pick_until_the_run_ends() -> void:
	_start()
	var inventory: InventoryScript = _open()
	_enter(STAFFS)
	_pick("number", 1)
	_press(&"back")
	_press(&"quick_down")
	check_equal(inventory.focused_bag(), ItemKinds.BAGS[1], "on the next bag")
	_press(&"inventory")
	check(not inventory.is_open(), "closed")
	_frame()
	_open()
	check_equal(inventory.focused_bag(), ItemKinds.BAGS[1], "it opens on the bag it closed on")
	check(not inventory.in_list(), "out of the list")
	_press(&"quick_up")
	_press(&"accept")
	check_equal(int(inventory.picked()["number"]), 1, "the staffs' list starts on its last pick")
	_press(&"inventory")
	_frame()
	_bus.run_ended.emit(false)
	_bus.run_started.emit(1)
	_bus.room_entered.emit(&"test_room", 0)
	_frame()
	_open()
	_press(&"accept")
	check_equal(inventory.focused_bag(), STAFFS, "a run ended: the first bag again")
	check_equal(inventory.pick(), 0, "and its first row")


func test_it_does_not_open_over_another_menu() -> void:
	_start()
	_tap(&"back")
	_frame()
	check(_hud.get_radial(0).is_open(), "the builder is open")
	_tap(&"inventory")
	_frame()
	check(not _inventory().is_open() and not _hud.get_equipment(0).is_open(), "Select does nothing in the builder")


func test_the_staffs_list_marks_the_hands_and_x_drops_one() -> void:
	_start()
	var inventory: InventoryScript = _open()
	_enter(STAFFS)
	var numbers: Array = inventory.rows().map(func(row: Dictionary) -> int: return int(row["number"]))
	check_equal(numbers, [0, 1, 4], "every staff owned: the hands' first, then the bag's")
	check_equal(inventory.rows().map(func(row: Dictionary) -> int: return int(row["hand"])), [0, 1, -1], "each with its hand")
	check(inventory.mark(0).visible and inventory.mark(0).action() == &"staff_1", "RB's staff marked with RB")
	check(not inventory.mark(2).visible, "the bag's staff has no mark")
	_pick("number", 4)
	for _step in 6:
		_frame()
	check(not inventory.popover().rows().is_empty(), "the popover shows the bag's staff's base stats")
	check(inventory.popover().rows().all(func(row: Dictionary) -> bool: return int(row["way"]) == 2), "against LB, the first free hand: nothing to compare")
	check_equal(inventory.popover().actions().map(func(entry: Dictionary) -> StringName: return StringName(entry["action"])), [&"accept", &"back"], "A drops, B goes back")
	_press(&"accept")
	check_equal(_drop_asks, [[0, STAFFS, &"bagged", 4]], "A drops it")
	_press(&"staff_2")
	check(_hand_asks.is_empty(), "a hand's button puts nothing on a hand here")
	_press(&"back")
	check(not inventory.in_list() and inventory.is_open(), "B: back to the column")


func test_the_cards_list_a_row_a_level_and_x_drops_that_level() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.card(&"bolt", 2, 2)), "two level 2 bolts")
	var levelled: Array = []
	_bus.bag_drop_requested.connect(func(_player: int, _bag: StringName, id: StringName, _staff: int, _body: int, level: int) -> void: levelled.append([id, level]))
	var inventory: InventoryScript = _open()
	_enter(CARDS)
	var bolts: Array = inventory.rows().filter(func(row: Dictionary) -> bool: return row["id"] == &"bolt")
	check_equal(bolts.map(func(row: Dictionary) -> Array: return [row["level"], row["count"]]), [[1, _wizard.inventory.count_of(CARDS, &"bolt", 1)], [2, 2]], "a bolt row a level, each its own count")
	var picked: Dictionary = {}
	var rows: Array[Dictionary] = inventory.rows()
	for at in rows.size():
		if rows[at]["id"] == &"bolt" and int(rows[at]["level"]) == 2:
			for _step in rows.size():
				if inventory.pick() == at:
					break
				_press(&"quick_down")
			picked = inventory.picked()
	check_equal([picked.get("id"), picked.get("level")], [&"bolt", 2], "the level 2 bolt picked")
	_press(&"accept")
	check_equal(levelled, [[&"bolt", 2]], "A drops one of that level")


func test_potions_coins_and_keys_drop_one_and_nothing_is_used() -> void:
	_start()
	var uses: Array = []
	_bus.bag_use_requested.connect(func(player: int, bag: StringName, id: StringName, _body: int) -> void: uses.append([player, bag, id]))
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2)), "two healing potions")
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.COIN, CoinBase.ID, 12)), "twelve coins")
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.KEY, KeyBase.ID, 2)), "two keys")
	var inventory: InventoryScript = _open()
	_enter(&"potions")
	check_equal(_pick("id", &"healing").get("count"), 2, "the potions with their count")
	_press(&"alternate")
	check(_drop_asks.is_empty(), "X does nothing here")
	_press(&"accept")
	check(uses.is_empty(), "A uses nothing here: that is Equipment's quick slots and the d-pad")
	check_equal(_drop_asks.back(), [0, &"potions", &"healing", -1], "A drops one (the owner, 2026-12-21: A does the top action)")
	_press(&"back")
	_enter(&"currency")
	check_equal(_pick("id", CoinBase.ID).get("count"), 12, "the coins")
	check_equal(inventory.rows().map(func(row: Dictionary) -> StringName: return row["id"]).has(KeyBase.ID), true, "and the keys")
	_press(&"accept")
	check_equal(_drop_asks.back(), [0, &"currency", CoinBase.ID, -1], "A drops one coin")


func test_relics_say_worn_and_sigils_on_a_staff_are_not_dropped() -> void:
	_start()
	_wizard.inventory.registry = _world.registry
	for id: StringName in [&"ember_ward", &"rime_ward", &"spark_ward"]:
		check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1)), "%s taken" % id)
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 2)), "two sigils")
	check_equal(_wizard.inventory.put_sigil(0, &"cast_when_hurt"), Inventory.Refusal.NONE, "one on RB's staff")
	_bus.owned_staff_changed.emit(0, 0, _wizard.inventory.plan_of(0))
	var inventory: InventoryScript = _open()
	_enter(&"relics")
	var worn: Array = inventory.rows().map(func(row: Dictionary) -> int: return int(row["worn"]))
	check_equal(worn, [1, 1, 0], "the first two worn, the third carried")
	var levels: Array = []
	_bus.bag_drop_requested.connect(func(_player: int, _bag: StringName, _id: StringName, _staff: int, body: int, level: int) -> void: levels.append([body, level]))
	_pick("id", &"ember_ward")
	_press(&"accept")
	check(_drop_asks.is_empty(), "a worn relic is not dropped here")
	check(inventory.note_text().contains("Equipment"), "it says to take it off in Equipment: %s" % inventory.note_text())
	_pick("id", &"spark_ward")
	_press(&"accept")
	check_equal(_drop_asks, [[0, &"relics", &"spark_ward", -1]], "the one carried drops")
	check_equal(levels, [[inventory.mirror().body, 0]], "naming the shown body, no level")
	_drop_asks.clear()
	_press(&"back")
	_enter(&"sigils")
	check_equal(inventory.rows().map(func(row: Dictionary) -> Array: return [row["id"], row["hand"]]), [[&"cast_when_hurt", -1], [&"cast_when_hurt", 0]], "the bag's sigil, then the one on RB's staff")
	_pick("hand", 0)
	check(inventory.mark(1).visible and inventory.mark(1).action() == &"staff_1", "marked with RB")
	_press(&"accept")
	check(_drop_asks.is_empty(), "a sigil on a staff is not dropped")
	check(inventory.note_text() != "", "it says so: %s" % inventory.note_text())


func test_a_refusal_shows_its_words() -> void:
	_start()
	var inventory: InventoryScript = _open()
	_bus.inventory_refused.emit(0, "Not now")
	check_equal(inventory.note_text(), "Not now", "the refusal's words")
	_bus.inventory_refused.emit(1, "Another's")
	check_equal(inventory.note_text(), "Not now", "another seat's refusal is not its")


func test_the_pick_stays_on_its_thing_as_the_bag_changes() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2)), "healing")
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"vigor", 1)), "vigor")
	var inventory: InventoryScript = _open()
	_enter(&"potions")
	_pick("id", &"vigor")
	check(_wizard.inventory.take(&"potions", &"healing", _wizard.inventory.count_of(&"potions", &"healing")), "the healing potions gone")
	_frame()
	_frame()
	check_equal(inventory.picked().get("id"), &"vigor", "the pick is still the vigor potion")


func test_it_answers_only_its_owner() -> void:
	_start()
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	var inventory: InventoryScript = _open()
	_press(&"quick_down", 1)
	_press(&"accept", 1)
	check_equal(inventory.focused_bag(), STAFFS, "another seat's d-pad moves nothing")
	_press(&"inventory", 1)
	check(_hud.get_equipment(1).is_open() and inventory.is_open(), "its Select opens its own Equipment, this stays")


func test_four_seats_and_large_text_fit_their_rooms() -> void:
	_start()
	for seat in range(1, 4):
		_input.add_virtual_device(seat)
		_bus.player_joined.emit(seat)
	UiText.apply(TextSize.LARGE)
	for seat in 4:
		_tap_seat(seat, &"inventory")
	_frame()
	for seat in 4:
		_tap_seat(seat, &"page_next")
	_frame()
	var view: Vector2 = (_hud.get_node("Root") as Control).size
	for seat in 4:
		var inventory: InventoryScript = _inventory(seat)
		check(inventory.is_open() and inventory.is_compact(), "P%d's open in its quarter" % (seat + 1))
		check_equal(inventory.size, (view * 0.5).floor(), "P%d's a quarter big" % (seat + 1))
		for other in range(seat + 1, 4):
			check(not Rect2(inventory.position, inventory.size).intersects(Rect2(_inventory(other).position, _inventory(other).size)), "P%d's and P%d's never overlap" % [seat + 1, other + 1])
		var glass: Rect2 = inventory.glass_rect()
		for rect: Rect2 in inventory.bag_rects():
			check(glass.encloses(rect) and rect.end.y <= inventory.hints_top(), "P%d's bag rows inside its card, above the actions (Large)" % (seat + 1))
	UiText.apply(TextSize.NORMAL)


func test_its_sounds_choose_and_deny() -> void:
	_start()
	var sounds: Array[StringName] = []
	_bus.ui_sound_requested.connect(func(id: StringName) -> void: sounds.append(id))
	_open()
	sounds.clear()
	_enter(STAFFS)
	check(sounds.has(UiSounds.CHOOSE), "entering a bag is a choice")
	sounds.clear()
	_press(&"accept")
	check_equal(sounds, [UiSounds.CHOOSE] as Array[StringName], "a drop one sound")
	sounds.clear()
	_press(&"back")
	_press(&"quick_down")
	_press(&"quick_down")
	_press(&"quick_down")
	_press(&"accept")
	check(sounds.has(UiSounds.DENY), "an empty bag says no: %s" % [sounds])


## Regression: a wizard said anew (back in the hub from a run) leaves nothing of the one before in
## the inventory or the builder: a staff only the earlier one owned is forgotten.
func test_a_wizard_said_anew_forgets_the_earlier_ones_staffs() -> void:
	_start()
	var inventory: InventoryScript = _open()
	check(inventory.mirror().staffs().has(4), "the bag's staff is known")
	check(_hud.get_radial(0).strip().has(4), "to the builder too")
	_bus.inventory_announced.emit(0, 0)
	for number in [0, 1]:
		_bus.owned_staff_changed.emit(0, number, _wizard.inventory.plan_of(number))
	_bus.hands_changed.emit(0, PackedInt32Array([0, 1, -1, -1]))
	check_equal(inventory.mirror().staffs(), PackedInt32Array([0, 1]), "only what was said anew")
	check_equal(_hud.get_radial(0).strip(), PackedInt32Array([0, 1]), "the builder's strip too")


func test_the_mirror() -> void:
	var mirror := MirrorScript.new()
	mirror.hear_bag(CARDS, [&"bolt", &"fire"] as Array[StringName], PackedInt32Array([3, 1]), 10)
	check_equal(mirror.copies(CARDS), 4, "four copies")
	check_equal(mirror.fill_text(CARDS), "4/10", "of ten")
	check_equal(mirror.count_of(CARDS, &"bolt"), 3, "three bolts")
	check_equal(mirror.fill_text(STAFFS), "0/∞", "a bag never said: empty, no limit")
	mirror.hear_staff(5, {"staff": _short, "cards": [&"bolt"]})
	mirror.hear_staff(4, {"staff": _long, "cards": []})
	mirror.hear_staff(2, {"staff": _bagged, "cards": []})
	mirror.hear_hands(PackedInt32Array([-1, 5, -1, -1]))
	check_equal(mirror.staffs(), PackedInt32Array([5, 2, 4]), "the hands' first, then by number")
	check_equal(mirror.hand_of(5), 1, "on RT")
	check_equal(mirror.base_of(4), _long, "its staff")
	mirror.hear_staff(4, {})
	check_equal(mirror.staffs(), PackedInt32Array([5, 2]), "an empty plan: gone")


## Items I8: the menus are the driven body's. A possession closes an open inventory (it would name a
## staff of the body shown before), and what it shows is the possessed imp's: its staff, its empty
## card bag; when the possession ends, the wizard's again.
func test_a_possession_closes_the_menus_and_they_show_the_body_the_seat_drives() -> void:
	_start()
	var imp_data: EnemyBase = load("res://content/enemies/ember_imp/ember_imp.tres") as EnemyBase
	var imp := imp_data.scene.instantiate() as Actor
	imp.data = imp_data
	Actor.set_local_place_of(imp, Vector2(0.0, 60.0))
	own(_world.add(imp))
	var inventory: InventoryScript = _open()
	check(inventory.is_open(), "the inventory is open")
	Possession.begin(_wizard, imp, 1.0)
	check(not inventory.is_open(), "a possession closes it")
	check_equal(inventory.mirror().staffs(), PackedInt32Array([0]), "it shows the imp's one staff")
	check_equal(inventory.mirror().base_of(0).id, &"ember_imp", "the imp's own")
	check_equal(inventory.mirror().fill_text(CARDS), "0/∞", "and its empty card bag")
	_frame()
	_open()
	check(inventory.is_open(), "it opens again on the imp's things")
	imp.possessed_by.end()
	check(not inventory.is_open(), "the possession's end closes it")
	check_equal(inventory.mirror().staffs(), PackedInt32Array([0, 1, 4]), "and it shows the wizard's staffs again")
