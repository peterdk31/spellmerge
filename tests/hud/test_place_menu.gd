extends "res://tests/support/suite.gd"
## The one generic place menu at a hub place (meta progression MP6; hud/menus/place, hud/panels): a seat
## at the Runekeeper (`place_near_changed`) is shown "Visit Runekeeper", and its A opens its own menu of
## the place's rows (the registry's `PlaceRow`s there: the four boons), each the `RowView` of the hub's
## meta told (`hub_meta_told`); A on a row it can pay sends the one place command once (A waits for the
## answer, `place_act_done`), the answer shows in its title, and a row it cannot pay sends nothing and
## says why; B, or leaving the place, closes it. Four seats' menus open at once and nothing pauses.

const RowTileScript := preload("res://hud/menus/place/row_tile.gd")
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const PlaceMenuScript := preload("res://hud/menus/place/place_menu.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const KEEPER: Vector2 = Vector2(40, 30)

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
## Every `place_act_requested` sent, as [seat, place, row, arg].
var _asked: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.events = _bus
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	_asked = []
	_bus.place_act_requested.connect(func(seat: int, place: StringName, row: StringName, arg: int) -> void: _asked.append([seat, place, row, arg]))
	for seat in 4:
		_input.add_virtual_device(seat)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_place_menu_save.cfg")
	root.add_child(_hud)
	own(_hud)
	for seat in 4:
		_bus.player_joined.emit(seat)
	_bus.room_entered.emit(&"test_room", 0)
	_told(25)


## The hub's meta told with `runedust` and Full Purse at `rank`.
func _told(runedust: int, rank: int = 0) -> void:
	var meta := RunMeta.new()
	meta.set_runedust(runedust)
	if rank > 0:
		meta.set_rank(&"full_purse", rank)
	_bus.hub_meta_told.emit(meta)


func _tap(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)


func _frame() -> void:
	_hud.poll()
	_focus.poll()


func _settle(menu: PlaceMenuScript, most: int = 30) -> int:
	var frames: int = 0
	while menu.is_moving() and frames < most:
		menu.step()
		frames += 1
	return frames


func _open(seat: int) -> PlaceMenuScript:
	_bus.place_near_changed.emit(seat, &"runekeeper", KEEPER)
	_tap(seat, &"take")
	_frame()
	var menu: PlaceMenuScript = _hud.get_place(seat)
	_settle(menu)
	return menu


func test_a_at_the_runekeeper_opens_the_seats_menu_of_its_boons() -> void:
	var menu: PlaceMenuScript = _hud.get_place(0)
	_tap(0, &"take")
	_frame()
	check(not menu.is_open(), "away from a place, A opens nothing")
	_bus.place_near_changed.emit(0, &"runekeeper", KEEPER)
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Visit Runekeeper", "at the place: A visits it")
	_tap(0, &"take")
	_frame()
	check(menu.is_open() and menu.visible, "A at the place opens the seat's menu")
	check(not _hud.get_place(1).is_open(), "nobody else's")
	check_equal(menu.title_text(), "Runekeeper", "the place's name")
	check_equal(menu.balance(), 25, "the hub's Runedust")
	var shown: Array[String] = []
	for row in menu.rows():
		if row.visible:
			shown.append(row.words())
	check_equal(shown, ["Full Purse", "Rich Dead", "Lucky Find", "Mending Drops"] as Array[String], "a row a boon, in order")
	check_equal(menu.rows()[0].price_words(), "10", "the next rank's price")
	check(_hud.reward_room(0).encloses(Rect2(menu.position, Vector2(menu.size.x, 1.0))), "in its seat's room")


func test_a_on_a_row_asks_once_and_the_answer_shows_in_the_title() -> void:
	var menu: PlaceMenuScript = _open(0)
	_tap(0, &"accept")
	_frame()
	_tap(0, &"accept")
	_frame()
	check_equal(_asked, [[0, &"runekeeper", &"full_purse", 0]], "the place command sent once: A waits for the answer")
	_told(35, 1)
	_bus.place_act_done.emit(0, &"runekeeper", &"full_purse", "")
	check_equal(menu.title_text(), "Bought: Full Purse", "done: it says so")
	check_equal(menu.balance(), 35, "the balance follows the hub's meta")
	check_equal(menu.rows()[0].view.rank, 1, "the row follows it: rank 1")
	check_equal(menu.rows()[0].price_words(), "20", "the next rank's price")
	_tap(0, &"accept")
	_frame()
	check_equal(_asked.size(), 2, "answered: A asks again")
	_bus.place_act_done.emit(0, &"runekeeper", &"full_purse", "Not enough Runedust")
	check_equal(menu.title_text(), "Not enough Runedust", "a refusal says why")
	check(menu.is_open(), "and it stays open")


func test_a_row_it_cannot_pay_sends_nothing_and_says_why() -> void:
	_told(5)
	var menu: PlaceMenuScript = _open(0)
	check(menu.rows()[0].view.short, "the price is marked short")
	_tap(0, &"accept")
	_frame()
	check(_asked.is_empty(), "nothing sent")
	check_equal(menu.title_text(), "Not enough Runedust", "the title says why")


func test_b_or_leaving_the_place_closes_it() -> void:
	var menu: PlaceMenuScript = _open(0)
	_tap(0, &"back")
	_frame()
	check(not menu.is_open(), "B closes it")
	check_equal(_settle(menu), PlaceMenuScript.OPEN_FRAMES, "it rolls up a step a frame")
	check(not menu.visible, "then hides")
	_frame()
	menu = _open(0)
	check(menu.is_open(), "open again")
	_bus.place_near_changed.emit(0, &"", Vector2.ZERO)
	check(not menu.is_open(), "out of the place's reach it closes")


func test_four_seats_shop_at_once_and_nothing_pauses() -> void:
	for seat in 4:
		_bus.place_near_changed.emit(seat, &"runekeeper", KEEPER)
		_tap(seat, &"take")
	_frame()
	for seat in 4:
		check(_hud.get_place(seat).is_open(), "seat %d's menu open" % seat)
	check(not root.get_tree().paused, "nothing paused")
	for seat in 4:
		_tap(seat, &"accept")
	_frame()
	check_equal(_asked.size(), 4, "each seat asks in the same frame")


## A row at a test place (a place offering more rows than VISIBLE_ROWS).
class LongRow extends PlaceRow:
	var at: int = 0

	func row_place() -> StringName:
		return &"long_place"

	func row_id() -> StringName:
		return StringName("row%02d" % at)

	func row_order() -> int:
		return at


## A registry of `count` LongRows (anything with `get_folders` and `get_all`).
class LongRegistry extends RefCounted:
	var rows: Array = []

	func _init(count: int) -> void:
		for at in count:
			var row := LongRow.new()
			row.at = at
			rows.append(row)

	func get_folders() -> Array[StringName]:
		return [&"rows"] as Array[StringName]

	func get_all(_folder: StringName) -> Array:
		return rows


## A place menu of its own for seat 0 over a place with `count` rows, opened.
func _long_menu(count: int) -> PlaceMenuScript:
	var menu := PlaceMenuScript.new()
	menu.index = 0
	root.add_child(menu)
	own(menu)
	menu.bind(_bus, _focus, LongRegistry.new(count))
	_bus.place_near_changed.emit(0, &"long_place", KEEPER)
	_told(25)
	check(menu.open_menu(), "opened")
	_settle(menu)
	return menu


func _drawn(menu: PlaceMenuScript) -> Array[String]:
	var out: Array[String] = []
	for row in menu.rows():
		if row.visible:
			out.append(row.words())
	return out


## A regression of the owner's audit (2026-12-16): past MOST_ROWS = 8 rows could not be reached. Now
## the list scrolls: down reaches the twelfth row, drawn.
func test_a_long_place_scrolls_to_every_row() -> void:
	var menu: PlaceMenuScript = _long_menu(12)
	check_equal(_drawn(menu).size(), menu.list_window().visible(), "a window of rows")
	for _at in 11:
		_tap(0, &"move_down")
		_focus.poll()
		_settle(menu)
	check_equal(menu.focused_row(), 11, "down reaches the twelfth row")
	check(menu.first_shown() > 0, "the list scrolled")
	check(_drawn(menu).has("Row 11"), "its row is drawn: %s" % [_drawn(menu)])
	_tap(0, &"move_down")
	_focus.poll()
	check_equal(menu.focused_row(), 0, "a fresh press at the end wraps to the first")
	check_equal(menu.actions().actions(), [&"accept", &"back", &"staff_4"] as Array[StringName], "A, B, and LT and RT for a long list")


func test_lt_and_rt_page_a_long_place() -> void:
	var menu: PlaceMenuScript = _long_menu(12)
	_tap(0, &"staff_2")
	_focus.poll()
	check_equal(menu.focused_row(), menu.list_window().visible(), "RT: a screen on")
	_tap(0, &"staff_4")
	_focus.poll()
	check_equal(menu.focused_row(), 0, "LT: a screen back")
	_input.send_virtual(0, &"move_down", 1.0)
	for _at in 80:
		_focus.poll(0.05)
	check_equal(menu.focused_row(), 11, "held, it stops at the last")
	_input.send_virtual(0, &"move_down", 0.0)
	_focus.poll()


## The owner, 2026-12-16: menus remember focus per seat until the run ends, by the row's id at its
## place.
func test_it_opens_again_on_the_row_it_closed_on_until_the_run_ends() -> void:
	var menu: PlaceMenuScript = _long_menu(12)
	for _at in 9:
		_tap(0, &"move_down")
		_focus.poll()
	menu.close_menu()
	_settle(menu)
	check(menu.open_menu(), "opened again")
	check_equal(menu.focused_row(), 9, "on the row it closed on")
	check(_drawn(menu).has("Row 09"), "in view")
	menu.close_menu()
	_settle(menu)
	_bus.run_started.emit(1)
	check(menu.open_menu(), "opened in a new run")
	check_equal(menu.focused_row(), 0, "from the first again")


func test_the_action_row_says_buy_and_close() -> void:
	var menu: PlaceMenuScript = _open(0)
	check_equal(menu.actions().actions(), [&"accept", &"back"] as Array[StringName], "A and B; four rows need no paging")
	check_equal(menu.actions().words(), "Buy", "A buys")


## The review of 2026-12-16: walking from a place straight to another remembers the row at the place
## it was open on, never against the new one.
func test_leaving_for_another_place_remembers_the_row_where_it_was() -> void:
	var menu: PlaceMenuScript = _long_menu(12)
	for _at in 5:
		_tap(0, &"move_down")
		_focus.poll()
	_bus.place_near_changed.emit(0, &"runekeeper", KEEPER)
	check(not menu.is_open(), "at another place: it closes")
	_settle(menu)
	_bus.place_near_changed.emit(0, &"long_place", KEEPER)
	check(menu.open_menu(), "back at the long place")
	check_equal(menu.focused_row(), 5, "on the row it was on there")


## A row with nothing to pay (an islet's raising: the owner's answer 14, no Runedust; meta progression
## MP8, the orchestrator's decision of 2026-12-16) says "Free", never a price of 0; a price says its
## number, and a row that cannot be acted on its word.
func test_a_price_of_nothing_says_free() -> void:
	var tile: Control = own(load("res://hud/menus/place/row_tile.gd").new()) as Control
	var view: RowView = RowView.make(&"raise", "Raise the Wright's islet")
	view.price = 0
	view.enabled = true
	tile.set(&"view", view)
	check_equal(tile.call(&"price_words"), "Free", "a price of nothing is free")
	view.price = 10
	check_equal(tile.call(&"price_words"), "10", "a price its number")
	view.price = -1
	view.done = true
	check_equal(tile.call(&"price_words"), "Built", "done: its word")


## The blueprint table (meta progression MP9): its rows are the blueprints found and not yet built
## (`PlaceRow.shown`); none found, it opens saying so; one built says "Built" and leaves the list.
func test_the_blueprint_table_lists_the_blueprints_found_and_not_built() -> void:
	var menu: PlaceMenuScript = _hud.get_place(0)
	_bus.place_near_changed.emit(0, &"blueprint_table", KEEPER)
	_tap(0, &"take")
	_frame()
	_settle(menu)
	check(menu.is_open(), "a place with rows opens, though none is found")
	check_equal(menu.title_text(), "Nothing here yet", "and says so")
	var visible: int = 0
	for row in menu.rows():
		if row.visible:
			visible += 1
	check_equal(visible, 0, "no row shown")
	var meta := RunMeta.new()
	meta.set_runedust(50)
	meta.add(RunMeta.BLUEPRINTS, &"frost")
	meta.add(RunMeta.BLUEPRINTS, &"penta")
	_bus.hub_meta_told.emit(meta)
	var shown: Array[String] = []
	for row in menu.rows():
		if row.visible:
			shown.append(row.words())
	check_equal(shown.size(), 1, "the found one with a blueprint row (penta is a deed's, never built here): %s" % [shown])
	check(menu.rows()[0].view.enabled and menu.rows()[0].view.id == &"frost", "it can be built")
	_tap(0, &"accept")
	_frame()
	check_equal(_asked.back(), [0, &"blueprint_table", &"frost", 0], "the place command")
	_bus.place_act_done.emit(0, &"blueprint_table", &"frost", "")
	check(menu.title_text().begins_with("Built: "), "done: built (%s)" % menu.title_text())
	var built: RunMeta = meta.copy()
	built.set_rank(&"frost", 1)
	_bus.hub_meta_told.emit(built)
	check(not menu.rows()[0].visible, "built: it leaves the list")


## Meta progression MP13: a row may say its own word for A (`RowView.act_word`): at the pact stone, a
## pact unlocked says "Turn on", once on "Turn off", and a pact still for sale "Buy".
func test_a_row_s_own_word_for_a_shows_on_the_action_row() -> void:
	var meta := RunMeta.new()
	meta.set_runedust(10)
	meta.set_rank(&"thin_veil", 1)
	_bus.hub_meta_told.emit(meta)
	var menu: PlaceMenuScript = _hud.get_place(0)
	_bus.place_near_changed.emit(0, PactBase.PLACE, KEEPER)
	_tap(0, &"take")
	_frame()
	_settle(menu)
	check(menu.is_open(), "the pact stone's menu opens")
	check_equal(menu.act_word(), "Turn on", "Thin Veil, unlocked and off, first: A turns it on")
	_settle(menu, 60)
	check_equal(menu.actions().words(), "Turn on", "and the action row says so")
	var on := meta.copy()
	on.add(RunMeta.PACTS_ON, &"thin_veil")
	_bus.hub_meta_told.emit(on)
	check_equal(menu.act_word(), "Turn off", "once on: A turns it off")
	_settle(menu, 60)
	check_equal(menu.actions().words(), "Turn off", "the action row follows")
	_tap(0, &"move_down")
	_focus.poll()
	_settle(menu, 60)
	check_equal(menu.act_word(), "Buy", "a locked pact's row: the menu's own word")


## Every row of the hub's menus says what it does on its one line, uncut, at both text sizes.
func test_every_row_s_line_fits_its_row() -> void:
	var registry: Node = root.get_node("Registry")
	var checked: int = 0
	var kept: int = UiText.text_size
	for size: int in [TextSize.NORMAL, TextSize.LARGE]:
		UiText.apply(size)
		for folder: StringName in [&"meta", &"perks", &"pacts", &"codex", &"islets"]:
			for res: Resource in registry.call(&"get_all", folder):
				var perk: PerkBase = res as PerkBase
				var row: Object = PerkRow.of_perk(perk, &"", [] as Array[PerkBase], 0) if perk != null else res
				if not row.has_method(&"view"):
					continue
				var detail: String = (row.call(&"view", RunMeta.new()) as RowView).detail
				var width: float = UiText.font().get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(RowTileScript.DETAIL_ROLE)).x
				check(width <= RowTileScript.WORDS_WIDTH, "%s, text size %d: %d px in %d (%s)" % [res.resource_path.get_file(), size, width, RowTileScript.WORDS_WIDTH, detail])
				checked += 1
	UiText.apply(kept)
	check(checked > 0, "the rows are found")
