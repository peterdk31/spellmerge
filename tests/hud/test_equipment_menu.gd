extends "res://tests/support/suite.gd"
## Tests for the Equipment panel (hud/menus/equipment/; the owner's B3, 2026-12-21: one panel for what
## is worn and the bag, in place of the Equipment and Inventory tabs). Select opens it, centred and
## sized to what it holds with one player, in its seat's corner with several; one cursor moves over
## the slots and the bag in 2D and scrolls the bag; slot first (A on a slot lights what fits it, A puts
## the pick in), item first (A picks up a bag item, A on a slot it fits puts it there, B or the bag puts
## it back); Y unequips or moves the cards, X drops a bag item or a worn staff or relic from its slot;
## the popover compares a staff with the slot's and offers only what does something; the mouse picks up,
## drags and drops, its right button lists the actions and its wheel scrolls; it answers only its owner;
## four seats each have theirs in their quarter; Large text still fits.
## The wizard is real (the real registry and spell runtime), so every request is answered as in the
## game and the panel shows the answer.
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const EquipmentScript := preload("res://hud/menus/equipment/equipment_menu.gd")
const Slots := preload("res://hud/menus/equipment/equipment_slots.gd")
const Rows := preload("res://hud/menus/equipment/bag_rows.gd")
const Layout := preload("res://hud/menus/equipment/panel_layout.gd")
const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_no_save.cfg"

const STEP: float = 0.0625

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
var _world: WizardFixture
var _wizard: Actor
var _short: StaffBase
var _long: StaffBase
var _bagged: StaffBase
## Every request the panel sent, as [name, args...].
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
	_bus.bag_drop_requested.connect(func(player: int, bag: StringName, id: StringName, staff: int, _body: int, level: int) -> void: _asks.append([&"drop", player, bag, id, staff, level]))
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
		_panel(player).step(STEP)
	if _wizard != null:
		_world.step_one(_wizard)


func _press(action: StringName, seat: int = 0) -> void:
	_tap(action, seat)
	_frame()


func _panel(seat: int = 0) -> EquipmentScript:
	return _hud.get_equipment(seat)


func _open() -> EquipmentScript:
	_press(&"inventory")
	return _panel()


## The d-pad `times` steps `action` ("quick_up"... the menus' moves).
func _move(action: StringName, times: int = 1) -> void:
	for _step in times:
		_press(action)


## The bag cell of the first item matching `key` = `value` (its index in the bag), or -1.
func _cell_of(panel: EquipmentScript, key: String, value: Variant) -> int:
	var cells: Array[Dictionary] = panel.cells()
	for at in cells.size():
		if cells[at][key] == value:
			return at
	return -1


## The cursor onto bag cell `at`.
func _to_cell(panel: EquipmentScript, at: int) -> void:
	check(panel.focus_cell(at), "the cursor onto the bag's cell %d" % at)
	_frame()


## The cursor onto slot `key` (straight there: the d-pad's own steps are tested apart).
func _to_key(panel: EquipmentScript, key: String) -> void:
	check(panel.focus_key(key), "the cursor onto %s" % key)
	_frame()


func test_select_opens_it_centred_and_sized_to_what_it_holds_and_closes_it() -> void:
	_start()
	var panel: EquipmentScript = _open()
	check(panel.is_open(), "Select opens the panel")
	check(not panel.is_compact(), "one player: the whole view's layout")
	var view: Vector2 = panel.size
	var glass: Rect2 = panel.panel_rect()
	check(glass.size.x < view.x * 0.75 and glass.size.y < view.y * 0.75, "not the whole view: %s in %s" % [glass, view])
	check(absf(glass.get_center().x - view.x * 0.5) <= 1.0 and absf(glass.get_center().y - view.y * 0.5) <= 1.0, "centred: %s" % glass.get_center())
	check_equal(panel.cursor(), "hand0", "the cursor on RB's staff")
	_press(&"inventory")
	check(not panel.is_open(), "Select closes it")
	_open()
	_press(&"back")
	check(not panel.is_open(), "B with nothing carried or chosen closes it")


func test_the_cursor_moves_in_2d_over_the_slots_and_the_bag() -> void:
	_start()
	var panel: EquipmentScript = _open()
	_press(&"quick_right")
	check_equal(panel.cursor(), "hand1", "right: RT's staff")
	_move(&"quick_right", 3)
	check(panel.cursor().begins_with("quick"), "right past LT's staff: the quick slots (%s)" % panel.cursor())
	_move(&"quick_right", 3)
	check(panel.cursor().begins_with("relic"), "and on to the relic slots (%s)" % panel.cursor())
	_to_key(panel, "hand0")
	_press(&"quick_up")
	check_equal(panel.cursor(), "socket0_0", "up from RB's staff: its socket")
	_press(&"quick_down")
	check_equal(panel.cursor(), "hand0", "down from it: the staff")
	_press(&"quick_down")
	check_equal(Layout.bag_place(panel.cursor()).y, 0, "down off RB's staff: the bag's first row (%s)" % panel.cursor())
	_press(&"quick_left")
	_press(&"quick_left")
	check_equal(panel.cursor(), Layout.bag_key(0, 0), "left along it to its first cell")
	check_equal(panel.cursor_cell()["number"], _wizard.inventory.stacks_in(&"staffs")[0].number, "the bag's staff, the first in kind order")
	_press(&"quick_up")
	check(panel.cursor_slot().get("kind") == Slots.Kind.HAND, "up: back to a staff tile (%s)" % panel.cursor())


func test_the_bag_scrolls_with_the_cursor_and_the_wheel() -> void:
	_start()
	for id: StringName in [&"fire", &"frost", &"bolt", &"bounce", &"homing", &"chain", &"pierce", &"bigger", &"orbit", &"lightning", &"beam", &"dash", &"lob", &"oil", &"water", &"storm", &"void", &"mend", &"blast", &"echo", &"heavy", &"ghost", &"growth", &"pull", &"reach", &"return", &"shield", &"siphon", &"skyfall", &"slow", &"recoil", &"plow", &"nova", &"mirror", &"magnet", &"linger", &"jolt", &"hold", &"faster", &"deflect", &"charge", &"barrier", &"atom", &"wall", &"whip", &"spray", &"saw", &"rune", &"rocket"]:
		_wizard.inventory.add(ItemStack.of(ItemKinds.CARD, id, 1))
	var panel: EquipmentScript = _open()
	var shown: int = panel.bag_columns() * panel.bag_rows_shown()
	check(panel.cells().size() > shown, "more cards than the bag shows (%d > %d)" % [panel.cells().size(), shown])
	_to_cell(panel, 0)
	for _step in panel.bag_rows_shown():
		_press(&"quick_down")
	check_equal(panel.scroll(), 1, "down past the last row shown: the bag scrolls a row")
	check_equal(Layout.bag_place(panel.cursor()).y, panel.bag_rows_shown() - 1, "the cursor on the last row shown")
	panel.press_mouse(MOUSE_BUTTON_WHEEL_UP, Vector2.ZERO)
	check_equal(panel.scroll(), 0, "the wheel scrolls back")
	panel.press_mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2.ZERO)
	panel.press_mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2.ZERO)
	check_equal(panel.scroll(), 2, "and on")
	for _step in 30:
		_frame()
	check(not panel.is_moving(), "the rows glide and settle")


func test_slot_first_lights_what_fits_and_a_puts_the_pick_in() -> void:
	_start()
	var panel: EquipmentScript = _open()
	var number: int = bagged_number(panel)
	_press(&"accept")
	check_equal(panel.chosen(), Slots.slot(Slots.Kind.HAND, 0), "A on RB chooses it")
	var bagged: int = _cell_of(panel, "number", _wizard.inventory.stacks_in(&"staffs")[0].number)
	check(panel.targets().has("hand1"), "RT's staff is lit: a swap")
	check(panel.targets().has("cell%d" % bagged), "the bag's staff is lit")
	check_equal(panel.targets().size(), 2, "nothing else: %s" % [panel.targets()])
	check(panel.cursor_slot().is_empty(), "the cursor into the bag, on a lit one")
	check_equal(panel.cursor_cell().get("number"), number, "on the bag's staff")
	for _step in 6:
		_frame()
	check(not panel.popover().rows().is_empty(), "the popover compares it with RB's staff")
	check(panel.action_words().has("Swap"), "A swaps it in: %s" % [panel.action_words()])
	_press(&"accept")
	check_equal(_asks, [[&"hand", 0, number, 0]], "it is asked onto RB")
	check(panel.chosen().is_empty(), "the slot let go")
	check_equal(panel.cursor(), "hand0", "the cursor back on RB")


func bagged_number(_panel: EquipmentScript) -> int:
	return _wizard.inventory.stacks_in(&"staffs")[0].number if not _wizard.inventory.stacks_in(&"staffs").is_empty() else -1


func test_b_goes_back_to_the_slot_chosen() -> void:
	_start()
	var panel: EquipmentScript = _open()
	_press(&"accept")
	_press(&"back")
	check(panel.chosen().is_empty() and panel.is_open(), "B lets the slot go, the panel stays")
	check_equal(panel.cursor(), "hand0", "back on RB")
	check(_asks.is_empty(), "nothing asked")


func test_item_first_carries_a_bag_item_onto_a_slot_it_fits() -> void:
	_start()
	var panel: EquipmentScript = _open()
	var number: int = bagged_number(panel)
	_to_cell(panel, _cell_of(panel, "number", number))
	_press(&"accept")
	check_equal(panel.carried().get("number"), number, "A picks the staff up")
	_to_key(panel, "hand2")
	for _step in 6:
		_frame()
	check(panel.action_words().has("Equip"), "over an empty slot A equips it: %s" % [panel.action_words()])
	_press(&"accept")
	check_equal(_asks, [[&"hand", 0, number, 2]], "put down on LB: asked onto LB")
	check(panel.carried().is_empty(), "nothing carried")
	_frame()
	check_equal(panel.mirror().on_hand(2), number, "and shown there")


func test_a_carried_item_goes_back_with_b_or_on_the_bag_and_nowhere_it_does_not_fit() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 1)), "a potion")
	var panel: EquipmentScript = _open()
	var potion: int = _cell_of(panel, "id", &"healing")
	_to_cell(panel, potion)
	_press(&"accept")
	check_equal(panel.carried().get("id"), &"healing", "carried")
	_to_key(panel, "hand0")
	_press(&"accept")
	check(_asks.is_empty() and not panel.carried().is_empty(), "a potion on a staff slot: nothing, still carried")
	check_equal(panel.note_text(), EquipmentScript.NOT_THERE, "and it says why")
	_press(&"back")
	check(panel.carried().is_empty() and panel.is_open(), "B puts it back")
	check_equal(panel.cursor_cell().get("id"), &"healing", "the cursor on it again")
	_press(&"accept")
	_press(&"quick_left")
	_press(&"accept")
	check(panel.carried().is_empty() and _asks.is_empty(), "A on the bag puts it back too")


func test_a_card_has_no_slot_and_x_drops_it() -> void:
	_start()
	var panel: EquipmentScript = _open()
	var bolt: int = _cell_of(panel, "id", &"bolt")
	check(bolt >= 0, "a bolt in the bag")
	_to_cell(panel, bolt)
	_press(&"accept")
	check(panel.carried().is_empty(), "a card is not picked up")
	check_equal(panel.note_text(), EquipmentScript.NO_SLOT_FOR, "and it says so")
	check_equal(panel.action_words(), ["Drop", "Close"] as Array[String], "its popover: Drop and Close")
	_press(&"alternate")
	check_equal(_asks, [[&"drop", 0, &"cards", &"bolt", -1, CardLevels.FIRST]], "X drops one, at its level")


func test_y_unequips_and_x_drops_a_worn_staff_or_relic_from_its_slot() -> void:
	_start()
	for id: StringName in [&"ember_ward", &"rime_ward"]:
		check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1)), "%s worn" % id)
	var panel: EquipmentScript = _open()
	check_equal(panel.action_words(), ["Choose", "Unequip", "Drop", "Close"] as Array[String], "RB's staff: choose, unequip, drop")
	_press(&"extra")
	check_equal(_asks, [[&"hand", 0, 0, -1]], "Y takes it off into the bag")
	_asks.clear()
	_frame()
	_press(&"quick_right")
	_press(&"alternate")
	check_equal(_asks, [[&"drop", 0, &"staffs", &"long", 1, 0]], "X drops RT's staff from its slot, by its number")
	_frame()
	check_equal(_wizard.inventory.hands()[1], Inventory.NO_STAFF, "it is off the slot")
	_asks.clear()
	_to_key(panel, "relic0")
	_press(&"alternate")
	check_equal(_asks, [[&"drop", 0, &"relics", &"ember_ward", -1, 0]], "X drops the worn relic")
	_frame()
	check_equal(_wizard.inventory.worn_relics()[0], &"", "its slot is free")
	check_equal(_wizard.inventory.count_of(&"relics", &"ember_ward"), 0, "and it is gone from the bag")


## The owner, 2026-12-21: "A staff should drop with the cards in it!" (`Inventory.drop_staff`: a staff
## moves whole).
func test_a_staff_dropped_from_its_slot_keeps_its_cards() -> void:
	_start()
	var panel: EquipmentScript = _open()
	var bolts: int = _wizard.inventory.count_of(&"cards", &"bolt")
	_press(&"alternate")
	_frame()
	check_equal(_wizard.inventory.hands()[0], Inventory.NO_STAFF, "RB's staff dropped")
	check_equal(_wizard.inventory.count_of(&"cards", &"bolt"), bolts, "its bolt went with it, not into the bag")


func test_y_equips_and_moves_the_cards() -> void:
	_start()
	var panel: EquipmentScript = _open()
	var number: int = bagged_number(panel)
	_press(&"accept")
	for _step in 4:
		_frame()
	check(panel.action_words().has(EquipmentScript.MOVE_VERB), "RB holds a bolt: Y moves it: %s" % [panel.action_words()])
	_press(&"extra")
	check_equal(_asks, [[&"move", 0, number, 0]], "Y asks the move")
	check(panel.chosen().is_empty(), "the slot let go")


func test_a_relic_carried_onto_a_full_slot_names_what_it_swaps() -> void:
	_start()
	for id: StringName in [&"ember_ward", &"rime_ward", &"spark_ward"]:
		check(_wizard.inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1)), "%s taken" % id)
	var panel: EquipmentScript = _open()
	var spark: int = _cell_of(panel, "id", &"spark_ward")
	check(spark >= 0 and _cell_of(panel, "id", &"ember_ward") < 0, "only the relic not worn is in the bag")
	_to_cell(panel, spark)
	_press(&"accept")
	_to_key(panel, "relic1")
	for _step in 8:
		_frame()
	check(panel.popover().note().contains("swaps out"), "the popover says what it swaps out: %s" % panel.popover().note())
	_press(&"accept")
	check_equal(_asks, [[&"wear", 0, 1, &"spark_ward"]], "worn in slot 2")


func test_a_sigil_socket_lights_the_bags_sigils() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 1)), "a sigil")
	var panel: EquipmentScript = _open()
	check(panel.rect_of("socket0_0").size.x > 0.0, "RB's staff has a socket")
	check(panel.rect_of("socket2_0").size.x <= 0.0, "an empty slot has none")
	_to_key(panel, "socket0_0")
	_press(&"accept")
	check_equal(panel.chosen(), Slots.slot(Slots.Kind.SIGIL, 0, 0), "the socket chosen")
	check_equal(panel.cursor_cell().get("id"), &"cast_when_hurt", "the cursor on the sigil")
	_press(&"accept")
	check_equal(_asks, [[&"put", 0, 0, &"cast_when_hurt"]], "A puts it on")
	_frame()
	check(panel.rect_of("socket0_1").size.x > 0.0, "a second socket now")


## A hand with no staff once stopped the panel's drawing (an untyped list for its sigils, 2026-12-26).
func test_a_hand_with_no_staff_has_no_sigils_and_a_typed_list() -> void:
	_start()
	var panel: EquipmentScript = _open()
	var none: Array = panel.sigils_on(2)
	check(none.is_empty(), "no staff on the third slot, so no sigils")
	check(none.is_typed(), "its list is of names, as the drawing takes it")
	check(panel.sigils_on(0).is_typed(), "as a held staff's is")


func test_a_quick_slot_binds_a_usable_item() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2)), "two healing potions")
	var panel: EquipmentScript = _open()
	check_equal(panel.mirror().quick_id(0), &"healing", "bound to the up arm as taken")
	_to_key(panel, "quick2")
	_press(&"accept")
	check_equal(panel.cursor_cell().get("id"), &"healing", "the potion lit")
	_press(&"accept")
	check_equal(_asks, [[&"bind", 0, 2, &"potions", &"healing"]], "bound to the down arm")


func test_a_slot_nothing_fits_says_so() -> void:
	_start()
	var panel: EquipmentScript = _open()
	_to_key(panel, "quick3")
	_press(&"accept")
	check(panel.chosen().is_empty(), "nothing chosen")
	check_equal(panel.note_text(), EquipmentScript.NOTHING_FITS, "it says nothing fits")


func test_the_mouse_drags_and_drops_and_its_right_button_lists_the_actions() -> void:
	_start()
	var panel: EquipmentScript = _open()
	var number: int = bagged_number(panel)
	var cell: int = _cell_of(panel, "number", number)
	_to_cell(panel, cell)
	var from: Vector2 = panel.rect_of(panel.cursor()).get_center()
	_to_key(panel, "hand0")
	panel.point(from)
	check_equal(panel.cursor_cell().get("number"), number, "pointing moves the cursor")
	panel.press_mouse(MOUSE_BUTTON_LEFT, from)
	check_equal(panel.carried().get("number"), number, "a press picks it up")
	var to: Vector2 = panel.rect_of("hand3").get_center()
	panel.point(to)
	panel.release_mouse(MOUSE_BUTTON_LEFT, to)
	check_equal(_asks, [[&"hand", 0, number, 3]], "let go on LT: put there")
	_asks.clear()
	_frame()
	panel.point(panel.rect_of("hand1").get_center())
	panel.press_mouse(MOUSE_BUTTON_RIGHT, panel.rect_of("hand1").get_center())
	check_equal(panel.context_words(), ["Choose", "Unequip", "Drop", "Close"] as Array[String], "the right button lists RT's actions")
	panel.press_mouse(MOUSE_BUTTON_LEFT, _context_row(panel, 2))
	check_equal(_asks, [[&"drop", 0, &"staffs", &"long", 1, 0]], "clicking Drop drops it")
	check(panel.context_words().is_empty(), "the list closed")


## Regression (review): a socket lies inside its tile, and the mouse found the tile first.
func test_the_mouse_points_at_and_clicks_a_sigil_socket() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 1)), "a sigil")
	var panel: EquipmentScript = _open()
	var socket: Vector2 = panel.rect_of("socket0_0").get_center()
	panel.point(socket)
	check_equal(panel.cursor(), "socket0_0", "pointing at the socket: the socket, not its tile")
	panel.press_mouse(MOUSE_BUTTON_LEFT, socket)
	check_equal(panel.chosen(), Slots.slot(Slots.Kind.SIGIL, 0, 0), "a click chooses it")


## Regression (review): a slot chosen when the panel closed left the other staffs outlined.
func test_closing_forgets_the_slot_chosen() -> void:
	_start()
	var panel: EquipmentScript = _open()
	_press(&"accept")
	check(not panel.targets().is_empty(), "lit")
	_press(&"inventory")
	_open()
	check(panel.chosen().is_empty() and panel.targets().is_empty(), "opened again: nothing chosen or lit")


## The middle of the right-click list's row `row`.
func _context_row(panel: EquipmentScript, row: int) -> Vector2:
	var context: Dictionary = panel.get("_context")
	return ((context["rows"] as Array)[row]["rect"] as Rect2).get_center()


func test_a_click_picks_up_and_a_click_puts_down() -> void:
	_start()
	var panel: EquipmentScript = _open()
	var number: int = bagged_number(panel)
	_to_cell(panel, _cell_of(panel, "number", number))
	var at: Vector2 = panel.rect_of(panel.cursor()).get_center()
	panel.press_mouse(MOUSE_BUTTON_LEFT, at)
	panel.release_mouse(MOUSE_BUTTON_LEFT, at)
	check_equal(panel.carried().get("number"), number, "click: carried")
	var slot: Vector2 = panel.rect_of("hand2").get_center()
	panel.point(slot)
	panel.press_mouse(MOUSE_BUTTON_LEFT, slot)
	check_equal(_asks, [[&"hand", 0, number, 2]], "click on LB: put there")
	panel.release_mouse(MOUSE_BUTTON_LEFT, slot)
	check_equal(_asks.size(), 1, "the release asks nothing more")


func test_it_answers_only_its_owner() -> void:
	_start()
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	var panel: EquipmentScript = _open()
	_press(&"quick_right", 1)
	_press(&"accept", 1)
	check_equal(panel.cursor(), "hand0", "P2's d-pad moves nothing of P1's")
	check(panel.chosen().is_empty(), "nor chooses")


func test_four_seats_each_have_theirs_in_their_corner() -> void:
	_start()
	for seat in range(1, 4):
		_input.add_virtual_device(seat)
		_bus.player_joined.emit(seat)
	for seat in 4:
		_tap(&"inventory", seat)
	_frame()
	var view: Vector2 = (_hud.get_node("Root") as Control).size
	for seat in 4:
		var panel: EquipmentScript = _panel(seat)
		check(panel.is_open(), "P%d's open" % (seat + 1))
		check(panel.is_compact(), "P%d's in its quarter's layout" % (seat + 1))
		_check_fits(panel, "P%d's quarter" % (seat + 1))
		var glass := Rect2(panel.position + panel.panel_rect().position, panel.panel_rect().size)
		var right: bool = panel.position.x > 0.0
		var bottom: bool = panel.position.y > 0.0
		check(absf((glass.end.x if right else glass.position.x) - (view.x if right else 0.0)) <= Layout.MARGIN_QUARTER + 1.0, "P%d's against the view's %s edge" % [seat + 1, "right" if right else "left"])
		check(absf((glass.end.y if bottom else glass.position.y) - (view.y if bottom else 0.0)) <= Layout.MARGIN_QUARTER + 1.0, "P%d's against the view's %s edge" % [seat + 1, "bottom" if bottom else "top"])


func test_two_players_each_in_their_corner() -> void:
	_start()
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	_tap(&"inventory", 0)
	_tap(&"inventory", 1)
	_frame()
	for seat in 2:
		check(_panel(seat).is_open() and _panel(seat).is_compact(), "P%d's open in a quarter" % (seat + 1))
		_check_fits(_panel(seat), "P%d, two players" % (seat + 1))
	var a := Rect2(_panel(0).position + _panel(0).panel_rect().position, _panel(0).panel_rect().size)
	var b := Rect2(_panel(1).position + _panel(1).panel_rect().position, _panel(1).panel_rect().size)
	check(not a.intersects(b), "the two never overlap")


func test_large_text_still_fits() -> void:
	_start()
	check(_wizard.inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 1)), "a sigil")
	UiText.apply(TextSize.LARGE)
	var panel: EquipmentScript = _open()
	_check_fits(panel, "the whole view, Large")
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	_frame()
	check(panel.is_compact(), "a quarter now")
	_check_fits(panel, "a quarter, Large")


## The panel inside its room, every cell inside the panel and none overlapping another.
func _check_fits(panel: EquipmentScript, what: String) -> void:
	var glass: Rect2 = panel.panel_rect()
	check(Rect2(Vector2.ZERO, panel.size).encloses(glass), "%s: the panel %s inside the room %s" % [what, glass, panel.size])
	var all: Array[Rect2] = []
	for key: String in panel.keys():
		var rect: Rect2 = panel.rect_of(key)
		check(glass.encloses(rect), "%s: %s %s inside the panel" % [what, key, rect])
		if key.begins_with("socket"):
			continue
		for other: Rect2 in all:
			check(not other.intersects(rect), "%s: %s apart from %s" % [what, key, other])
		all.append(rect)


func test_a_seat_joining_moves_the_open_panel_into_its_corner() -> void:
	_start()
	var panel: EquipmentScript = _open()
	var before: Rect2 = panel.panel_rect()
	_input.add_virtual_device(1)
	_bus.player_joined.emit(1)
	_frame()
	check(panel.is_compact(), "it moves into its quarter")
	check(panel.panel_rect() != before, "laid out anew")
	for _step in 20:
		_frame()
	check(not panel.is_moving(), "and the ring settles")


func test_choices_sound() -> void:
	_start()
	var sounds: Array[StringName] = []
	_bus.ui_sound_requested.connect(func(id: StringName) -> void: sounds.append(id))
	_open()
	_press(&"accept")
	check(sounds.has(UiSounds.CHOOSE), "choosing a slot is a choice's sound")


func test_the_bag_lists_what_is_held_and_not_worn_in_kind_order() -> void:
	var mirror := MirrorScript.new()
	mirror.hear_staff(0, {"staff": _short, "cards": []})
	mirror.hear_staff(4, {"staff": _bagged, "cards": []})
	mirror.hear_hands(PackedInt32Array([0, -1, -1, -1]))
	mirror.hear_bag(&"staffs", [&"bagged"] as Array[StringName], PackedInt32Array([1]), -1)
	mirror.hear_bag(&"relics", [&"ember_ward", &"spark_ward"] as Array[StringName], PackedInt32Array([2, 1]), -1)
	mirror.hear_worn([&"ember_ward", &"spark_ward"] as Array[StringName])
	mirror.hear_bag(&"cards", [&"bolt"] as Array[StringName], PackedInt32Array([3]), -1)
	mirror.hear_bag(&"currency", [&"coin"] as Array[StringName], PackedInt32Array([12]), -1)
	var cells: Array[Dictionary] = Rows.cells(mirror)
	check_equal(cells.map(func(cell: Dictionary) -> Array: return [cell["bag"], cell["id"], cell["count"]]), [[&"staffs", &"bagged", 1], [&"cards", &"bolt", 3], [&"relics", &"ember_ward", 1], [&"currency", &"coin", 12]], "the bag's staff, the cards, a relic's copy not worn, the coins; not the worn spark ward")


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




func test_the_layout_neighbour_steps_the_nearest_way() -> void:
	var rects: Dictionary = {"a": Rect2(0, 0, 10, 10), "b": Rect2(20, 0, 10, 10), "c": Rect2(20, 30, 10, 10), "d": Rect2(0, 30, 10, 10)}
	check_equal(Layout.neighbour(rects, "a", Vector2i.RIGHT), "b", "right: b")
	check_equal(Layout.neighbour(rects, "a", Vector2i.DOWN), "d", "down: d, in its line")
	check_equal(Layout.neighbour(rects, "a", Vector2i.LEFT), "a", "nothing left: stays")
	check_equal(Layout.neighbour(rects, "b", Vector2i.DOWN, ["d"] as Array[String]), "d", "only what is allowed")
