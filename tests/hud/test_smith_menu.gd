extends "res://tests/support/suite.gd"
## The Staffsmith's menu (docs/milestones/staffsmith.md; hud/menus/smith, hud/panels): A at him opens the seat's own list
## of the staffs on the rack, a staff's sheet has its places, and the next one, each asked for by the
## hub's one place command; the draw runs past and settles on the card that came, and any press ends it.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const SmithMenuScript := preload("res://hud/menus/smith/smith_menu.gd")
const SmithRowScript := preload("res://hud/menus/smith/smith_row.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const SPOT: Vector2 = Vector2(40, 30)
const NOBODY: PackedInt32Array = [-1, -1, -1, -1]

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
## Every place act sent, as [seat, row, arg].
var _acts: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.events = _bus
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	_acts = []
	_bus.place_act_requested.connect(func(seat: int, place: StringName, row: StringName, arg: int) -> void:
		check_equal(place, Staffsmith.PLACE, "at his place")
		_acts.append([seat, row, arg]))
	for seat in 2:
		_input.add_virtual_device(seat)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_smith_menu_save.cfg")
	root.add_child(_hud)
	own(_hud)
	for seat in 2:
		_bus.player_joined.emit(seat)
	_bus.room_entered.emit(&"test_room", 0)


func _press(action: StringName, seat: int = 0) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)
	_hud.poll()
	_focus.poll()


func _staff(cards: Array[StringName] = [], id: StringName = &"moon") -> KeptStaff:
	var kept := KeptStaff.new()
	kept.id = id
	kept.numbers = StaffNumbers.new()
	kept.numbers.name = "Old %s" % id
	for card in cards:
		kept = kept.opened(card, 40)
	return kept


## It with `card` drawn in place 0 after `staff`'s.
func _drawn(staff: KeptStaff, card: StringName) -> KeptStaff:
	return staff.redrawn(0, card, 10)


func _tell(staff: KeptStaff, heartwood: int = 1000) -> void:
	_bus.rack_told.emit(true, SPOT, [staff] as Array[KeptStaff], NOBODY)
	var meta := RunMeta.new()
	meta.set_heartwood(heartwood)
	_bus.hub_meta_told.emit(meta)
	ViewLater.run()


func _stand(seat: int = 0) -> void:
	_bus.place_near_changed.emit(seat, Staffsmith.PLACE, SPOT)
	ViewLater.run()


## The sheet of the only staff, open.
func _sheet(staff: KeptStaff, heartwood: int = 1000) -> SmithMenuScript:
	_tell(staff, heartwood)
	_stand()
	_press(&"take")
	_press(&"accept")
	return _hud.get_smith(0)


func _answer(row: StringName, why: String = "") -> void:
	_bus.place_act_done.emit(0, Staffsmith.PLACE, row, why)
	ViewLater.run()


## The moment after a draw in which A does nothing passes.
func _rest(menu: SmithMenuScript) -> void:
	for frame in 30:
		menu.step()


func _keys(menu: SmithMenuScript) -> Array:
	return menu._items.map(func(item: Dictionary) -> StringName: return item["key"])


func _row_of(menu: SmithMenuScript, at: int) -> SmithRowScript:
	for row in menu.rows():
		if int((row as SmithRowScript).view.get("at", -1)) == at:
			return row as SmithRowScript
	return null


func test_his_list_and_a_staff_s_sheet() -> void:
	_tell(_staff([&"homing"]))
	_stand()
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Visit Staffsmith", "the hint")
	_press(&"take")
	var menu: SmithMenuScript = _hud.get_smith(0)
	check(menu.is_open() and not _hud.get_rack(0).is_open() and not _hud.get_place(0).is_open() and not _hud.get_smith(1).is_open(), "his menu, this seat's alone")
	check_equal([menu.title_text(), menu.rows()[0].call(&"words")], ["The Staffsmith", "Old moon"], "the staffs of the rack")
	_press(&"accept")
	check_equal(_keys(menu), [&"place_0", OpenPlaceRow.ID], "its place and the next")
	check_equal([menu._items[0]["title"], menu._items[0]["price"], menu._items[1]["price"]], ["Homing", 10, 95], "its card and the prices")
	_press(&"back")
	check(menu.is_open() and menu.sheet_of() == -1, "B goes back to the staffs")
	_press(&"back")
	check(not menu.is_open(), "and closes")


func test_a_place_is_asked_for_and_its_card_settles() -> void:
	var menu: SmithMenuScript = _sheet(_staff())
	_press(&"accept")
	_press(&"accept")
	check_equal(_acts, [[0, OpenPlaceRow.ID, 0]], "asked for once")
	_tell(_staff([&"fire"]), 960)
	var row: SmithRowScript = _row_of(menu, 0)
	check(row != null and row.reel != null and row.words() == SmithRowScript.WAITS, "the icons run where it will stand, its name not told")
	check(menu._head_texts(menu._shown()) != menu._wrapped(menu._items[0]["about"]), "nor what it does")
	_answer(OpenPlaceRow.ID)
	check_equal(menu.focused_row(), 0, "the focus is on it")
	for frame in 150:
		menu.step()
	check(row.reel == null and row.words() == "Fire", "and it settles on the card")
	check_equal(menu._focused()["price"], 10, "where another can be had")


## Regression: in the game the answer comes before the rack is told, and the draw was over before it showed.
func test_the_answer_may_come_before_the_staff() -> void:
	var menu: SmithMenuScript = _sheet(_staff())
	_press(&"accept")
	_answer(OpenPlaceRow.ID)
	_tell(_staff([&"fire"]), 960)
	check(_row_of(menu, 0).reel != null and menu.focused_row() == 0, "a new place: it runs, in focus")
	_press(&"back")
	_rest(menu)
	_press(&"accept")
	_answer(AnotherCardRow.ID)
	for frame in 60:
		menu.step()
	check(_row_of(menu, 0).reel != null, "another card: it does not settle on the old one")
	_tell(_drawn(_staff([&"fire"]), &"homing"), 950)
	for frame in 150:
		menu.step()
	check(_row_of(menu, 0).reel == null and _row_of(menu, 0).words() == "Homing", "but on the one that came")


func test_any_press_ends_the_draw() -> void:
	var staff: KeptStaff = _staff([&"homing"])
	var menu: SmithMenuScript = _sheet(staff)
	for action: StringName in [&"accept", &"back", &"move_down"]:
		menu._window.focus_to(0)
		_rest(menu)
		_press(&"accept")
		staff = _drawn(staff, &"fire" if staff.numbers.built_in[0] == &"homing" else &"homing")
		_tell(staff)
		_answer(AnotherCardRow.ID)
		check(_row_of(menu, 0).reel != null, "it runs")
		var sent: int = _acts.size()
		_press(action)
		check(_row_of(menu, 0).reel == null and _acts.size() == sent and menu.sheet_of() == 0, "%s ends it, and does nothing else" % action)


func test_the_icons_stop_on_the_card_exactly() -> void:
	var some: Array[Texture2D] = [PlaceholderTexture2D.new(), PlaceholderTexture2D.new()]
	var last := PlaceholderTexture2D.new()
	var reel: SmithMenuScript.ReelScript = SmithMenuScript.ReelScript.through(some)
	for frame in 90:
		reel.step(1.0 / 60.0)
	check(not reel.is_over(), "it spins as long as the card is not known")
	reel.settle_on(last)
	var was: float = reel._at
	var step: float = 1.0
	var frames: int = 0
	while not reel.is_over() and frames < 300:
		reel.step(1.0 / 60.0)
		check(reel._at >= was and reel._at - was <= step + 0.05, "it only slows: %s after %s" % [reel._at - was, step])
		step = reel._at - was
		was = reel._at
		frames += 1
	check(frames < 120 and reel._at == floorf(reel._at) and reel._icon_at(int(reel._at)) == last, "on the card, after %d frames" % frames)


func test_what_can_t_be_done_says_so() -> void:
	var menu: SmithMenuScript = _sheet(_staff(), 39)
	_press(&"accept")
	check_equal([_acts, menu.title_text()], [[], GrowRow.SHORT], "too little: nothing is sent")
	_press(&"back")
	_tell(_staff([], &"wellspring"))
	_press(&"accept")
	check_equal(_keys(menu), [&"fixed"], "a boss's or the Wellspring: he won't")
	_press(&"accept")
	check_equal([_acts, menu.title_text()], [[], Staffsmith.FIXED], "and says so")


func test_a_refusal_ends_the_draw() -> void:
	var menu: SmithMenuScript = _sheet(_staff([&"homing"]))
	_press(&"accept")
	_answer(AnotherCardRow.ID, GrowRow.SHORT)
	check(_row_of(menu, 0).reel == null and menu.title_text() == GrowRow.SHORT, "its card is still there, and it says why")


func test_another_player_s_draw_shows_at_once() -> void:
	var menu: SmithMenuScript = _sheet(_staff([&"homing"]))
	_tell(_staff([&"fire"]))
	check(_row_of(menu, 0).reel == null and _row_of(menu, 0).words() == "Fire", "no icons run for what another asked")


## Regression: a press meant to end the draw came just after it had settled, and paid for another card.
func test_a_press_just_after_a_draw_pays_for_nothing() -> void:
	var menu: SmithMenuScript = _sheet(_staff([&"homing"]))
	_press(&"accept")
	_tell(_drawn(_staff([&"homing"]), &"fire"))
	_answer(AnotherCardRow.ID)
	_press(&"accept")
	_press(&"accept")
	check_equal(_acts.size(), 1, "one draw")
	_rest(menu)
	_press(&"accept")
	check_equal(_acts.size(), 2, "a moment later the next")


## Regression: with two players at one staff the icons settled on the other's card, or never.
func test_two_players_at_one_staff() -> void:
	var menu: SmithMenuScript = _sheet(_staff())
	_press(&"accept")
	_tell(_staff([&"homing"]))
	check(_row_of(menu, 0).reel == null or not menu._answered, "the other's place is not this seat's")
	_answer(OpenPlaceRow.ID)
	_tell(_staff([&"homing", &"fire"]))
	for frame in 150:
		menu.step()
	check_equal([_row_of(menu, 0).words(), _row_of(menu, 1).words(), menu.focused_row()], ["Homing", "Fire", 1], "its own in focus")
	_press(&"accept")
	_tell(_staff())
	check(menu._reel == null and menu.sheet_of() == 0, "all of it undone meanwhile: no draw runs on")
	_answer(AnotherCardRow.ID, Staffsmith.NO_PLACE)
	check_equal(menu.title_text(), Staffsmith.NO_PLACE, "and it says why")


func test_walking_off_ends_the_draw() -> void:
	var menu: SmithMenuScript = _sheet(_staff([&"homing"]))
	_press(&"accept")
	_bus.place_near_changed.emit(0, &"", SPOT)
	ViewLater.run()
	check(not menu.is_open() and menu._reel == null, "closed, nothing runs on")


func test_any_number_of_built_in_cards_fits_its_room() -> void:
	var tiles := preload("res://hud/widgets/built_in_tiles.gd")
	check(tiles.width(3, 8.0, 100.0) == tiles.width(3, 8.0), "a few stand side by side")
	check_equal([tiles.width(32, 8.0, 100.0), tiles.width(0, 8.0, 100.0)], [100.0, 0.0], "many overlap within it")
