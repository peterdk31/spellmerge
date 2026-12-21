extends "res://tests/support/suite.gd"
## Tests for the Equipment screen (hud/menus/equipment/; the owner, 2026-12-07): Select opens it as
## the Select menu's first tab and closes it, and LB / RB from any row go on to the Inventory tab;
## each kind of slot (a hand, a staff's sigil socket, a relic slot, a quick slot) equips through its
## list and unequips with X, each by its own request; the pad's flow (the owner, 2026-12-16): up and
## down wrap round on a fresh press and stop on a held repeat, right past a row's end unrolls the
## list, RT / LT jump to their hands, a list pages a screen, and where it was is kept for the seat
## until the run ends; the popover offers only what does something, A's first, and Y equips and
## moves the cards; a relic put on when every
## slot is full names the slot it swaps; it answers only its owner; four seats each have theirs in
## their quarter; Large text still fits.
## The wizard is real (the real registry and spell runtime), so every request is answered as in the
## game and the screen shows the answer.
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const EquipmentScript := preload("res://hud/menus/equipment/equipment_menu.gd")
const Slots := preload("res://hud/menus/equipment/equipment_slots.gd")
const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const StaffBaseStatsScript := preload("res://hud/widgets/staff_base_stats.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_no_save.cfg"

const STEP: float = 0.0625
const STAFFS: StringName = &"staffs"
## The column's rows: the tabs (no stop), the four hands, the relic slots, the quick slots.
const RELIC_ROW: int = 5
const QUICK_ROW: int = 6

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
var _world: WizardFixture
var _wizard: Actor
var _short: StaffBase
var _long: StaffBase
var _bagged: StaffBase
## Every request the screen sent, as [name, args...].
var _asks: Array = []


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
	_asks.clear()
	_bus.staff_hand_requested.connect(func(player: int, staff: int, hand: int, _body: int) -> void: _asks.append([&"hand", player, staff, hand]))
	_bus.staff_equip_moving_requested.connect(func(player: int, staff: int, hand: int, _body: int) -> void: _asks.append([&"move", player, staff, hand]))
	_bus.sigil_put_requested.connect(func(player: int, staff: int, id: StringName, _body: int) -> void: _asks.append([&"put", player, staff, id]))
	_bus.sigil_take_requested.connect(func(player: int, staff: int, id: StringName, _body: int) -> void: _asks.append([&"take", player, staff, id]))
	_bus.relic_wear_requested.connect(func(player: int, slot: int, id: StringName, _body: int) -> void: _asks.append([&"wear", player, slot, id]))
	_bus.relic_off_requested.connect(func(player: int, slot: int, _body: int) -> void: _asks.append([&"off", player, slot]))
	_bus.quick_bind_requested.connect(func(player: int, slot: int, bag: StringName, id: StringName, _body: int) -> void: _asks.append([&"bind", player, slot, bag, id]))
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


## Player 0's wizard: `_short` on RB with a bolt, `_long` on RT, `_bagged` in the bag; in a room.
func _start() -> void:
	_input.add_virtual_device(0)
	_wizard = own(_world.wizard(0, Vector2.ZERO, [[&"bolt"], [], [], []], null, true, [_short, _long, null, null] as Array[StaffBase])) as Actor
	_wizard.inventory.registry = _world.registry
	check(_wizard.inventory.add(ItemStack.of_staff(_bagged)), "a staff in the bag")
	_bus.player_joined.emit(0)
	_bus.room_entered.emit(&"test_room", 0)


func _tap(action: StringName, seat: int = 0) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)


func _frame() -> void:
	_hud.poll()
	_focus.poll()
	_hud.step_corners()
	for player in 4:
		_hud.get_inventory(player).step(STEP)
		_screen(player).step(STEP)
	if _wizard != null:
		_world.step_one(_wizard)


func _press(action: StringName, seat: int = 0) -> void:
	_tap(action, seat)
	_frame()


func _screen(seat: int = 0) -> EquipmentScript:
	return _hud.get_equipment(seat)


func _open() -> EquipmentScript:
	_press(&"inventory")
	return _screen()


## Move the focus to slot `col` of row `row` with the d-pad (down, round past the end, to the row;
## then left to its start and right).
func _go(row: int, col: int = 0) -> void:
	var first: Dictionary = (_screen().rows()[row] as Array)[0]
	for _step in 10:
		var at: Dictionary = _screen().focused_slot()
		if at["kind"] == first["kind"] and at["at"] == first["at"]:
			break
		_press(&"quick_down")
	for _step in 6:
		_press(&"quick_left")
	for _step in col:
		_press(&"quick_right")
	var want: Dictionary = (_screen().rows()[row] as Array)[col]
	check_equal(_screen().focused_slot(), want, "focused row %d, slot %d" % [row, col])


## The candidates' ids or staff numbers, in order (`&"empty"` for "Empty").
func _offered() -> Array:
	var out: Array = []
	for candidate: Dictionary in _screen().candidates():
		match int(candidate["what"]):
			Slots.What.EMPTY:
				out.append(&"empty")
			Slots.What.STAFF:
				out.append(int(candidate["number"]))
			_:
				out.append(candidate["id"])
	return out


## Pick the candidate `value` (a staff's number or an item's id) in the open list.
func _pick(value: Variant) -> void:
	var at: int = _offered().find(value)
	check(at >= 0, "%s is offered" % [value])
	for _step in _offered().size():
		if _screen().pick() == at:
			break
		_press(&"quick_down")
	check_equal(_screen().pick(), at, "picked %s" % [value])


func _bagged_number() -> int:
	return _wizard.inventory.stacks_in(STAFFS)[0].number


func test_select_opens_and_closes_it_and_lb_rb_go_on_to_the_inventory_from_any_row() -> void:
	_start()
	var screen: EquipmentScript = _open()
	check(screen.is_open(), "Select opens Equipment")
	check(not _hud.get_inventory(0).is_open(), "not the inventory")
	check(_input.is_captured(0), "the wizard stands still meanwhile")
	check(not _hud.get_panel(0).visible, "the corner panel hides under it")
	check_equal(screen.focused_slot()["kind"], Slots.Kind.HAND, "the focus starts on a hand")
	check_equal(screen.focused_slot()["at"], 0, "RB's")
	check_equal(screen.last_tab(), EquipmentScript.EQUIPMENT_TAB, "the tab shown")
	_press(&"inventory")
	check(not screen.is_open() and not _hud.get_inventory(0).is_open(), "Select again closes it")
	_frame()
	_open()
	_go(QUICK_ROW, 1)
	_press(&"page_next")
	check(not screen.is_open() and _hud.get_inventory(0).is_open(), "RB on the quick slots: the Inventory tab")
	check_equal(screen.last_tab(), EquipmentScript.INVENTORY_TAB, "the tab last shown kept")
	_press(&"page_prev")
	check(screen.is_open() and not _hud.get_inventory(0).is_open(), "LB there: back to Equipment")
	check_equal(screen.focused_slot(), (screen.rows()[QUICK_ROW] as Array)[1], "on the slot it was on")
	_go(1)
	_press(&"accept")
	check(screen.is_listing(), "a list open")
	_press(&"page_prev")
	check(_hud.get_inventory(0).is_open(), "LB, a list open: round to the Inventory tab")
	_hud.get_inventory(0).close_inventory()
	_frame()
	_frame()
	_open()
	check(not screen.is_listing(), "it opens with its list rolled up")
	_press(&"back")
	check(not screen.is_open(), "B closes it")
	for _step in 3:
		_frame()
	check(not screen.visible, "faded out")
	check(_hud.get_panel(0).visible, "and the corner panel is back")
	_open()
	_press(&"pause")
	check(not screen.is_open() and not _hud.get_pause_menu().is_open(), "Start closes it, with no pause menu over it")


func test_a_hand_equips_a_bag_staff_and_x_unequips_it() -> void:
	_start()
	var bagged: int = _bagged_number()
	var screen: EquipmentScript = _open()
	_go(3)
	check(not screen.is_listing(), "no list until A")
	_press(&"accept")
	check(screen.is_listing(), "A unrolls LB's list")
	check_equal(_offered(), [bagged, 0, 1], "an empty hand: the bag's staff, then RB's and RT's (swaps), no Empty")
	check_equal(screen.popover().title(), _bagged.shown_name(), "the popover shows the pick")
	_press(&"accept")
	check_equal(_asks, [[&"hand", 0, bagged, 2]], "A puts it on LB")
	check(not screen.is_listing(), "and the list rolls up")
	_frame()
	check_equal(screen.mirror().on_hand(2), bagged, "the screen shows it on LB")
	_press(&"alternate")
	check_equal(_asks.back(), [&"hand", 0, bagged, -1], "X takes it off into the bag")
	_frame()
	check_equal(screen.mirror().on_hand(2), -1, "LB is empty again")


func test_a_filled_hand_lists_empty_first_and_a_tally_of_each_staff() -> void:
	_start()
	var bagged: int = _bagged_number()
	var screen: EquipmentScript = _open()
	_press(&"accept")
	check_equal(_offered(), [&"empty", bagged, 1], "RB's list: Empty, the bag's staff, then RT's")
	check_equal(screen.pick(), 1, "the pick starts past Empty")
	var tallied: Dictionary = screen.candidates()[1]
	check(int(tallied["better"]) + int(tallied["worse"]) > 0, "a tally against RB's staff: %d better, %d worse" % [tallied["better"], tallied["worse"]])
	check(not screen.popover().rows().is_empty(), "the popover shows its base stats")
	check(screen.popover().rows().any(func(row: Dictionary) -> bool: return int(row["way"]) != StaffBaseStatsScript.NONE), "compared with RB's staff")
	var counted: Dictionary = StaffBaseStatsScript.tally(screen.popover().rows())
	check_equal([int(tallied["better"]), int(tallied["worse"])], [int(counted["better"]), int(counted["worse"])], "the list's tally and the popover agree")
	check(screen.popover().note() == "", "no words in the comparison")
	_press(&"quick_up")
	_press(&"accept")
	check_equal(_asks, [[&"hand", 0, 0, -1]], "Empty: RB's staff goes into the bag")


func test_rt_and_lt_jump_to_their_hands_and_rb_lb_are_the_tabs() -> void:
	_start()
	var screen: EquipmentScript = _open()
	_go(QUICK_ROW, 0)
	_press(&"staff_2")
	check_equal([screen.focused_slot()["kind"], screen.focused_slot()["at"]], [Slots.Kind.HAND, 1], "RT: RT's row")
	_press(&"staff_4")
	check_equal([screen.focused_slot()["kind"], screen.focused_slot()["at"]], [Slots.Kind.HAND, 3], "LT: LT's row")
	_press(&"accept")
	_press(&"staff_2")
	check_equal(screen.focused_slot()["at"], 3, "in a list RT jumps nowhere (it is left to page the list)")
	check_equal(_asks, [], "nothing asked")


func test_up_and_down_wrap_on_a_fresh_press_and_stop_on_a_held_one() -> void:
	_start()
	var screen: EquipmentScript = _open()
	var last: int = screen.rows().size() - 1
	_press(&"quick_up")
	check_equal(screen.focused_slot(), (screen.rows()[last] as Array)[0], "up from RB's row: round to the last row (the tab row is no stop)")
	_press(&"quick_down")
	check_equal(screen.focused_slot(), (screen.rows()[1] as Array)[0], "and down round to RB's again")
	screen.move(Vector2i.UP, true)
	check_equal(screen.focused_slot(), (screen.rows()[1] as Array)[0], "a held repeat stops at the end")
	_press(&"accept")
	var count: int = screen.candidates().size()
	check(count > 1, "a list of %d" % count)
	for _step in count + 1:
		screen.move(Vector2i.DOWN, true)
	check_equal(screen.pick(), count - 1, "held: the pick stops at the list's end")
	_press(&"quick_down")
	check_equal(screen.pick(), 0, "a fresh press: round to its first")


func test_a_held_d_pad_runs_down_the_column_and_stops_at_its_end() -> void:
	# The shared stepper's held repeat (UIFocus.is_repeating): it never wraps round.
	_start()
	var screen: EquipmentScript = _open()
	var last: int = screen.rows().size() - 1
	_input.send_virtual(0, &"quick_down", 1.0)
	for _step in 3 * last:
		_focus.poll(0.4)
	_input.send_virtual(0, &"quick_down", 0.0)
	_focus.poll(0.1)
	check_equal(screen.focused_slot(), (screen.rows()[last] as Array)[0], "held down: on the last row, not round to RB's")


func test_right_past_a_rows_end_unrolls_its_list_and_left_rolls_it_up() -> void:
	_start()
	for id: StringName in [&"ember_ward", &"rime_ward", &"spark_ward"]:
		check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1)), "%s taken" % id)
	var screen: EquipmentScript = _open()
	_go(RELIC_ROW, 0)
	_press(&"quick_right")
	check(not screen.is_listing(), "right along the relic row: the next slot")
	check_equal(screen.focused_slot()["at"], 1, "slot 2")
	_press(&"quick_right")
	check(screen.is_listing(), "right past the row's last slot: its list")
	_press(&"quick_left")
	check(not screen.is_listing(), "left rolls it up")
	check_equal(screen.focused_slot()["at"], 1, "on the slot it was on")
	_go(4)
	check_equal((screen.rows()[4] as Array).size(), 1, "LT's empty hand has no socket")
	_press(&"quick_right")
	check(screen.is_listing(), "right on a row of one slot: its list, as A")


func test_a_list_pages_a_screen_and_stops_at_its_ends() -> void:
	_start()
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	for id: StringName in [&"healing", &"vigor", &"small_healing", &"large_healing", &"max_health"]:
		check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, id, 2)), "%s" % id)
	var screen: EquipmentScript = _open()
	_go(QUICK_ROW, 0)
	screen.page(1)
	check(not screen.is_listing() and screen.focused_slot()["kind"] == Slots.Kind.QUICK, "paging the column moves nothing")
	_press(&"accept")
	var count: int = screen.candidates().size()
	check(count > 3, "a list longer than a screen: %d" % count)
	var start: int = screen.pick()
	_press(&"staff_2")
	var shown: int = 0
	while shown < count and screen.list_row_rect(shown).end.y <= screen.hints_top() and shown < EquipmentScript.MOST_LIST_ROWS:
		shown += 1
	shown = mini(shown, 3)
	check_equal(screen.pick(), mini(start + shown, count - 1), "a page down: a screen on (a quarter's list shows three)")
	_press(&"staff_2")
	_press(&"staff_2")
	check_equal(screen.pick(), count - 1, "stops at the end, no wrap")
	for _step in 20:
		_frame()
	var bottom: float = screen.list_offset()
	check(bottom > 0.0, "scrolled down: %.2f rows" % bottom)
	# Smooth: a page back glides there over several frames, never in one jump.
	_press(&"staff_4")
	var frames: int = 1
	check(screen.list_offset() > 0.0 and screen.list_offset() < bottom, "a frame after the page the list is on its way: %.2f" % screen.list_offset())
	while screen.list_offset() > 0.0 and frames < 60:
		_frame()
		frames += 1
	check(frames >= 3, "the page took %d frames" % frames)
	check_equal(screen.list_offset(), 0.0, "and settles on the top")
	_press(&"staff_4")
	_press(&"staff_4")
	check_equal(screen.pick(), 0, "and at the start")


func test_it_opens_where_it_was_until_the_run_ends() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, &"ember_ward", 1)), "a relic")
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, &"rime_ward", 1)), "another")
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, &"spark_ward", 1)), "a third, in the bag")
	var screen: EquipmentScript = _open()
	var bagged: int = _bagged_number()
	_press(&"accept")
	_pick(1)
	_press(&"back")
	_go(RELIC_ROW, 1)
	screen.close_equipment()
	_frame()
	_open()
	check_equal(screen.focused_slot(), (screen.rows()[RELIC_ROW] as Array)[1], "it opens on the slot it closed on")
	_go(1)
	_press(&"accept")
	check_equal(screen.candidates()[screen.pick()]["number"], 1, "RB's list starts on its last pick (RT's staff), not the bag's %d" % bagged)
	_press(&"back")
	_go(RELIC_ROW, 1)
	screen.close_equipment()
	_frame()
	_bus.run_ended.emit(false)
	_bus.run_started.emit(1)
	_bus.room_entered.emit(&"test_room", 0)
	_frame()
	_open()
	check_equal(screen.focused_slot(), (screen.rows()[1] as Array)[0], "a run ended: RB's row again")
	_press(&"accept")
	check_equal(screen.candidates()[screen.pick()]["number"], bagged, "and the first staff past Empty")


## The owner, 2026-12-21: the screen never says "hand": a staff slot is named by its button, an empty
## one "Empty slot".
func test_a_staff_slot_is_named_by_its_button_never_a_hand() -> void:
	_start()
	var screen: EquipmentScript = _open()
	check_equal(screen.pane_title(), "Choose a staff for RB", "RB's row: the pane names the button")
	_go(3)
	check_equal(screen.pane_title(), "Choose a staff for LB", "LB's row, empty")
	check_equal(screen.staff_row_names()[2], "Empty slot", "an empty staff slot")
	for words: String in screen.staff_row_names() + screen.hint_words() + _leads(screen) + [screen.pane_title()]:
		check(not words.to_lower().contains("hand"), "no hand in %s" % words)


## The popover lists only what does something there, A's first (the owner's answers of 2026-12-21);
## the slim bar keeps the column-level buttons: LB / RB the tabs, RT / LT the hands.
func test_the_popover_offers_only_what_does_something() -> void:
	_start()
	var screen: EquipmentScript = _open()
	check_equal(_leads(screen), ["Choose", "Unequip", "Close"] as Array[String], "RB's filled hand: choose, unequip, close")
	check_equal(screen.hint_words(), ["", "Tabs", "", "Staffs"] as Array[String], "the bar: LB / RB tabs, RT / LT the staffs")
	_go(3)
	check_equal(_leads(screen), ["Choose", "Close"] as Array[String], "an empty hand: nothing to unequip")
	_press(&"accept")
	_pick(0)
	check_equal(_leads(screen), ["Swap", "Back"] as Array[String], "RB's staff for the empty LB: no cards to trade with an empty slot")
	_press(&"back")
	_go(QUICK_ROW, 0)
	check_equal(_leads(screen), ["Close"] as Array[String], "nothing usable to bind, nothing bound: only close")
	_go(1)
	_press(&"accept")
	check_equal(_leads(screen), ["Equip", "Equip + move cards", "Unequip", "Back"] as Array[String], "a bag staff picked: equip, or equip and move RB's cards")
	check_equal(screen.hint_words(), ["", "Tabs"] as Array[String], "the bar in a list: the tabs")
	_pick(1)
	check_equal(_leads(screen), ["Swap", "Swap + move cards", "Unequip", "Back"] as Array[String], "another slot's staff: swap, or swap trading the cards")
	_pick(&"empty")
	check_equal(_leads(screen), ["Unequip", "Unequip", "Back"] as Array[String], "Empty picked: A unequips too")


## Y on a bag staff: "Equip + move cards", its own request; the popover shows where the cards go.
func test_y_equips_and_moves_the_cards() -> void:
	_start()
	var bagged: int = _bagged_number()
	var screen: EquipmentScript = _open()
	_press(&"accept")
	check_equal(screen.candidates()[screen.pick()]["number"], bagged, "the bag's staff picked")
	var strips: Array[Dictionary] = screen.popover().strips()
	check(strips.any(func(strip: Dictionary) -> bool: return String(strip.get("label", "")) == EquipmentScript.AFTER_LABEL), "the popover shows the cards after the move")
	_press(&"extra")
	check_equal(_asks, [[&"move", 0, bagged, 0]], "Y asks to put it on RB with RB's cards")
	check(not screen.is_listing(), "and the list rolls up")
	_frame()
	check_equal(screen.mirror().on_hand(0), bagged, "the screen shows it on RB")
	_pick_none_y(screen)


## Y on a staff from another slot: "Swap + move cards", the same request (the owner, 2026-12-21: the
## two trade cards, each slot keeping its own); the popover shows both staffs' cards after.
func _pick_none_y(screen: EquipmentScript) -> void:
	_asks.clear()
	_press(&"accept")
	_pick(1)
	check(_leads(screen).has("Swap + move cards"), "offered on a swap: %s" % [_leads(screen)])
	check(screen.popover().strips().any(func(strip: Dictionary) -> bool: return String(strip.get("label", "")) == EquipmentScript.OTHER_LABEL), "the other slot's cards after shown")
	_press(&"extra")
	check_equal(_asks, [[&"move", 0, 1, 0]], "Y asks for the swap with the cards traded")


## The leads of the popover's actions, in order.
func _leads(screen: EquipmentScript) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in screen.popover().actions():
		out.append(String(entry.get(ActionRowScript.LayerScript.ENTRY_LEAD, "")))
	return out


func test_a_sigil_socket_puts_on_swaps_and_takes_off() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 1)), "a sigil")
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_on_kill", 1)), "another")
	var screen: EquipmentScript = _open()
	_go(1, 1)
	check_equal(screen.focused_slot()["kind"], Slots.Kind.SIGIL, "RB's staff's empty socket")
	_press(&"accept")
	check_equal(_offered(), [&"cast_when_hurt", &"cast_on_kill"], "the bag's sigils")
	_pick(&"cast_when_hurt")
	_press(&"accept")
	check_equal(_asks, [[&"put", 0, 0, &"cast_when_hurt"]], "A puts it on RB's staff")
	_frame()
	check_equal(screen.mirror().sigils_of(0), [&"cast_when_hurt"] as Array[StringName], "shown on the staff")
	check_equal((screen.rows()[1] as Array).size(), 3, "its socket filled, and an empty one after it")
	_asks.clear()
	_go(1, 1)
	_press(&"accept")
	check_equal(_offered(), [&"empty", &"cast_on_kill"], "a filled socket: Empty, then the sigils not on the staff")
	_pick(&"cast_on_kill")
	_press(&"accept")
	check_equal(_asks, [[&"take", 0, 0, &"cast_when_hurt"], [&"put", 0, 0, &"cast_on_kill"]], "a swap: the one there off, the pick on")
	_frame()
	check_equal(screen.mirror().sigils_of(0), [&"cast_on_kill"] as Array[StringName], "swapped")
	_asks.clear()
	_go(1, 1)
	_press(&"alternate")
	check_equal(_asks, [[&"take", 0, 0, &"cast_on_kill"]], "X takes it off")


func test_a_relic_slot_wears_and_swaps_naming_the_slot_when_full() -> void:
	_start()
	for id: StringName in [&"ember_ward", &"rime_ward", &"spark_ward"]:
		check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1)), "%s taken" % id)
	var screen: EquipmentScript = _open()
	check_equal((screen.rows()[RELIC_ROW] as Array).size(), SessionRules.RELIC_SLOTS, "the run's relic slots")
	check_equal(screen.mirror().worn_relics(), [&"ember_ward", &"rime_ward"] as Array[StringName], "the first two taken are worn: every slot full")
	_go(RELIC_ROW, 0)
	_press(&"alternate")
	check_equal(_asks, [[&"off", 0, 0]], "X takes slot 1's off")
	_frame()
	_press(&"accept")
	check_equal(_offered(), [&"ember_ward", &"spark_ward"], "an empty slot: the relics not worn, no Empty")
	_pick(&"spark_ward")
	_press(&"accept")
	check_equal(_asks.back(), [&"wear", 0, 0, &"spark_ward"], "worn in the slot chosen")
	_frame()
	check_equal(screen.mirror().worn_relics(), [&"spark_ward", &"rime_ward"] as Array[StringName], "full again")
	_asks.clear()
	_go(RELIC_ROW, 1)
	_press(&"accept")
	check_equal(_offered(), [&"empty", &"ember_ward"], "full: Empty, then the one in the bag")
	for _step in 8:
		# The card cross-fades to the pick.
		_frame()
	check(screen.popover().note().contains("swaps out"), "the popover says what it swaps out: %s" % screen.popover().note())
	_press(&"accept")
	check_equal(_asks, [[&"wear", 0, 1, &"ember_ward"]], "full: the request names the slot chosen")
	_frame()
	check_equal(screen.mirror().worn_relics(), [&"spark_ward", &"ember_ward"] as Array[StringName], "swapped into slot 2, the rime ward back in the bag")


func test_a_quick_slot_binds_a_usable_item_and_x_lets_it_go() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2)), "two healing potions")
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, &"ember_ward", 1)), "a relic with no use")
	var screen: EquipmentScript = _open()
	_go(QUICK_ROW, 2)
	_press(&"accept")
	check_equal(_offered(), [&"healing"], "usable items only")
	_press(&"accept")
	check_equal(_asks, [[&"bind", 0, 2, &"potions", &"healing"]], "bound to the down arm")
	_frame()
	check_equal(screen.mirror().quick_id(2), &"healing", "shown bound")
	_press(&"alternate")
	check_equal(_asks.back(), [&"bind", 0, 2, &"potions", &""], "X lets the arm go")
	_frame()
	check_equal(screen.mirror().quick_id(2), &"", "let go")


func test_b_rolls_the_list_up_and_an_empty_list_says_so() -> void:
	_start()
	var screen: EquipmentScript = _open()
	_go(QUICK_ROW, 0)
	_press(&"accept")
	check(not screen.is_listing(), "nothing usable: no list")
	check(screen.note_text() != "", "it says so: %s" % screen.note_text())
	_go(1)
	_press(&"accept")
	check(screen.is_listing(), "a list")
	_press(&"back")
	check(not screen.is_listing() and screen.is_open(), "B rolls it up, the screen stays")
	for _step in 6:
		_frame()
	check(not screen.is_moving(), "and everything settles")


func test_it_answers_only_its_owner() -> void:
	_start()
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	var screen: EquipmentScript = _open()
	_press(&"quick_down", 1)
	_press(&"accept", 1)
	check_equal(screen.focused_slot()["at"], 0, "another seat's d-pad moves nothing")
	check(not screen.is_listing(), "and its A opens nothing")
	_press(&"inventory", 1)
	check(_screen(1).is_open(), "its Select opens its own")
	check(screen.is_open() and not _hud.get_inventory(0).is_open(), "and leaves this one as it was")
	check(not Rect2(screen.position, screen.size).intersects(Rect2(_screen(1).position, _screen(1).size)), "each in its own quarter")


func test_four_seats_each_have_theirs_in_their_quarter() -> void:
	_start()
	for seat in range(1, 4):
		_input.add_virtual_device(seat)
		_bus.player_joined.emit(seat)
	for seat in 4:
		_tap(&"inventory", seat)
	_frame()
	var view: Vector2 = (_hud.get_node("Root") as Control).size
	var quarter: Vector2 = (view * 0.5).floor()
	for seat in 4:
		var screen: EquipmentScript = _screen(seat)
		check(screen.is_open(), "P%d's open" % (seat + 1))
		check(screen.is_compact(), "P%d's in its quarter's short layout" % (seat + 1))
		check_equal(screen.size, quarter, "P%d's a quarter big" % (seat + 1))
		for other in range(seat + 1, 4):
			check(not Rect2(screen.position, screen.size).intersects(Rect2(_screen(other).position, _screen(other).size)), "P%d's and P%d's never overlap" % [seat + 1, other + 1])
	_check_fits(_screen(3), "a quarter")


func test_large_text_still_fits() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 1)), "a sigil")
	UiText.apply(TextSize.LARGE)
	var screen: EquipmentScript = _open()
	_check_fits(screen, "the whole view, Large")
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	screen.close_equipment()
	for _step in 3:
		_frame()
	_open()
	check(screen.is_compact(), "a quarter now")
	_check_fits(screen, "a quarter, Large")
	_press(&"accept")
	check(screen.is_listing(), "a list")
	check(screen.list_row_rect(0).end.y < screen.hints_top(), "its rows above the hints")


## Every slot of `screen` inside its glass card, the column above the hints, no two slots overlapping.
func _check_fits(screen: EquipmentScript, what: String) -> void:
	var glass: Rect2 = screen.glass_rect()
	check(Rect2(Vector2.ZERO, screen.size).encloses(glass), "%s: the card inside the room" % what)
	check(screen.column_bottom() <= screen.hints_top(), "%s: the column (to %.1f) above the hints (%.1f)" % [what, screen.column_bottom(), screen.hints_top()])
	var all: Array[Rect2] = []
	for row: Array in screen.slot_rects():
		for rect: Rect2 in row:
			check(glass.encloses(rect), "%s: slot %s inside the card %s" % [what, rect, glass])
			for other: Rect2 in all:
				check(not other.intersects(rect), "%s: slots %s and %s apart" % [what, other, rect])
			all.append(rect)


func test_the_requests_each_choice_asks_for() -> void:
	# The model alone (`Slots.requests_for`), with a mirror filled by hand.
	var mirror := MirrorScript.new()
	var plan: Dictionary = {"staff": _short, "cards": [], "sigils": [&"cast_on_kill"]}
	mirror.hear_staff(0, plan)
	mirror.hear_staff(4, {"staff": _bagged, "cards": []})
	mirror.hear_hands(PackedInt32Array([0, -1, -1, -1]))
	mirror.hear_worn([&"ember_ward", &"rime_ward"] as Array[StringName])
	mirror.hear_quick(1, &"potions", &"healing")
	var empty: Dictionary = {"what": Slots.What.EMPTY}
	var asks: Callable = func(at: Dictionary, candidate: Dictionary) -> Array:
		return Slots.requests_for(mirror, at, candidate).map(func(ask: Dictionary) -> Array: return [ask["ask"], ask["staff"], ask["hand"], ask["slot"], ask["bag"], ask["id"]])
	check_equal(asks.call(Slots.slot(Slots.Kind.HAND, 1), {"what": Slots.What.STAFF, "number": 4}), [[Slots.Ask.HAND, 4, 1, -1, &"", &""]], "a bag staff onto RT")
	check_equal(asks.call(Slots.slot(Slots.Kind.HAND, 0), empty), [[Slots.Ask.HAND, 0, -1, -1, &"", &""]], "RB emptied: its staff into the bag")
	check_equal(asks.call(Slots.slot(Slots.Kind.HAND, 2), empty), [], "an empty hand emptied: nothing")
	check_equal(asks.call(Slots.slot(Slots.Kind.SIGIL, 0, 0), {"what": Slots.What.ITEM, "bag": &"sigils", "id": &"cast_when_hurt"}), [[Slots.Ask.SIGIL_TAKE, 0, -1, -1, &"", &"cast_on_kill"], [Slots.Ask.SIGIL_PUT, 0, -1, -1, &"", &"cast_when_hurt"]], "a filled socket: a swap, the one there off first")
	check_equal(asks.call(Slots.slot(Slots.Kind.SIGIL, 0, 1), {"what": Slots.What.ITEM, "bag": &"sigils", "id": &"cast_when_hurt"}), [[Slots.Ask.SIGIL_PUT, 0, -1, -1, &"", &"cast_when_hurt"]], "an empty socket: put on")
	check_equal(asks.call(Slots.slot(Slots.Kind.RELIC, 1), {"what": Slots.What.ITEM, "bag": &"relics", "id": &"spark_ward"}), [[Slots.Ask.RELIC_WEAR, -1, -1, 1, &"", &"spark_ward"]], "a relic worn naming its slot")
	check_equal(asks.call(Slots.slot(Slots.Kind.RELIC, 0), empty), [[Slots.Ask.RELIC_OFF, -1, -1, 0, &"", &""]], "a relic taken off")
	check_equal(asks.call(Slots.slot(Slots.Kind.QUICK, 1), empty), [[Slots.Ask.QUICK_BIND, -1, -1, 1, &"potions", &""]], "an arm let go names the bag it was bound to")
	check_equal(asks.call(Slots.slot(Slots.Kind.QUICK, 3), empty), [], "an arm bound to nothing let go: nothing")


func test_the_pick_stays_on_its_candidate_as_the_bag_changes() -> void:
	_start()
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	for id: StringName in [&"healing", &"vigor", &"small_healing", &"large_healing", &"max_health"]:
		check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, id, 2)), "%s" % id)
	var screen: EquipmentScript = _open()
	check(screen.is_compact(), "a quarter: a short list")
	_go(QUICK_ROW, 3)
	_press(&"accept")
	check(_offered().size() > 3, "more usable items than the list shows: %s" % [_offered()])
	_pick(_offered().back())
	var picked: StringName = _offered().back()
	check(screen.list_row_rect(0).end.y < screen.hints_top(), "the window keeps the pick shown")
	# The first item runs out while the list is open: the pick stays on its item.
	var first: StringName = _offered()[1] if _offered()[0] == &"empty" else _offered()[0]
	check(_wizard.inventory.take(&"potions", first, _wizard.inventory.count_of(&"potions", first)), "every %s taken" % first)
	_frame()
	_frame()
	check(not _offered().has(first), "the spent item leaves the list")
	check_equal(screen.candidates()[screen.pick()]["id"], picked, "the pick is still %s" % picked)


func test_a_seat_joining_moves_the_open_screen_and_its_ring() -> void:
	_start()
	var screen: EquipmentScript = _open()
	_go(QUICK_ROW, 1)
	var before: Rect2 = screen.slot_rects()[QUICK_ROW][1]
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	_frame()
	check(screen.is_compact(), "it shrinks into its quarter")
	var after: Rect2 = screen.slot_rects()[QUICK_ROW][1]
	check(after != before, "the slot moved")
	for _step in 20:
		_frame()
	check(not screen.is_moving(), "and the focus ring settles on it")


func test_lb_rb_go_on_to_the_inventory_once_and_choices_sound() -> void:
	_start()
	var sounds: Array[StringName] = []
	_bus.ui_sound_requested.connect(func(id: StringName) -> void: sounds.append(id))
	var screen: EquipmentScript = _open()
	_press(&"accept")
	check(sounds.has(UiSounds.CHOOSE), "opening a list is a choice's sound")
	sounds.clear()
	_press(&"accept")
	check_equal(sounds, [UiSounds.CHOOSE] as Array[StringName], "equipping one sound")
	_press(&"page_next")
	check(_hud.get_inventory(0).is_open() and not screen.is_open(), "RB: the Inventory tab")
	_frame()
	_frame()
	check(_hud.get_inventory(0).is_open() and not screen.is_open(), "and it stays: the press is not heard twice")


func test_a_hand_offers_the_other_hands_staffs_and_swaps() -> void:
	# The owner, 2026-12-07: "Yes, offer swaps".
	_start()
	var screen: EquipmentScript = _open()
	_press(&"accept")
	var swap: Dictionary = screen.candidates()[2]
	check_equal([swap["number"], swap["from_hand"]], [1, 1], "RT's staff is offered, marked as RT's")
	_pick(1)
	var mark: ActionGlyphScript = screen.get_node("ListClip/List/ListHand2") as ActionGlyphScript
	check(mark.visible and mark.action() == &"staff_2", "its row shows RT's button")
	check(not (screen.get_node("ListClip/List/ListHand1") as ActionGlyphScript).visible, "the bag's staff has no button")
	var bagged_row: Rect2 = screen.list_row_rect(1)
	check(mark.position.x > bagged_row.size.x * 0.5, "the mark sits at the row's right, by the tally (on the list's canvas)")
	_press(&"back")
	for _step in 4:
		_frame()
	check(not mark.visible, "rolled up: the mark goes with the list")
	_press(&"accept")
	_pick(1)
	_press(&"accept")
	check_equal(_asks, [[&"hand", 0, 1, 0]], "RT's staff asked onto RB")
	_frame()
	check_equal([screen.mirror().on_hand(0), screen.mirror().on_hand(1)], [1, 0], "the two hands changed places")
	check_equal(Slots.requests_for(screen.mirror(), Slots.slot(Slots.Kind.HAND, 2), {"what": Slots.What.STAFF, "number": 0, "from_hand": 1}).map(func(ask: Dictionary) -> Array: return [ask["ask"], ask["staff"], ask["hand"]]), [[Slots.Ask.HAND, 0, 2]], "the model: the other hand's staff onto this hand")
