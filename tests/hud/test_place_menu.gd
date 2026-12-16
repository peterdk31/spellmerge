extends "res://tests/support/suite.gd"
## The one generic place menu at a hub place (meta progression MP6; hud/menus/place, hud/panels): a seat
## at the Runekeeper (`place_near_changed`) is shown "Visit Runekeeper", and its A opens its own menu of
## the place's rows (the registry's `PlaceRow`s there: the four boons), each the `RowView` of the hub's
## meta told (`hub_meta_told`); A on a row it can pay sends the one place command once (A waits for the
## answer, `place_act_done`), the answer shows in its title, and a row it cannot pay sends nothing and
## says why; B, or leaving the place, closes it. Four seats' menus open at once and nothing pauses.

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
