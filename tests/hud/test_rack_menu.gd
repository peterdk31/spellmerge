extends "res://tests/support/suite.gd"
## The menu at the hub's rack (docs/milestones/kept-staffs.md, KS4; hud/menus/rack, hud/panels): A there opens the seat's
## own list of the staffs kept, A takes one along or hangs it back, one another player has is not to be had, and an
## empty rack says what it is for.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const RackMenuScript := preload("res://hud/menus/rack/rack_menu.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const RACK: Vector2 = Vector2(40, 30)
const NOBODY: PackedInt32Array = [-1, -1, -1, -1]

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
## Every `rack_take_requested` sent, as [seat, peg].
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
	_bus.rack_take_requested.connect(func(seat: int, peg: int) -> void: _asked.append([seat, peg]))
	for seat in 4:
		_input.add_virtual_device(seat)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_rack_menu_save.cfg")
	root.add_child(_hud)
	own(_hud)
	for seat in 4:
		_bus.player_joined.emit(seat)
	_bus.room_entered.emit(&"test_room", 0)


func _press(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)
	_hud.poll()
	_focus.poll()


func _tell(ids: Array[StringName], takes: PackedInt32Array = NOBODY) -> void:
	var staffs: Array[KeptStaff] = []
	for id in ids:
		var kept := KeptStaff.new()
		kept.id = id
		kept.numbers = StaffNumbers.new()
		kept.numbers.name = "Old %s" % id
		staffs.append(kept)
	_bus.rack_told.emit(true, RACK, staffs, takes)
	ViewLater.run()


## The hub has `heartwood` to spend.
func _tell_heartwood(heartwood: int) -> void:
	var meta := RunMeta.new()
	meta.set_heartwood(heartwood)
	_bus.hub_meta_told.emit(meta)
	ViewLater.run()


func _stand(seat: int, there: bool = true) -> void:
	_bus.place_near_changed.emit(seat, PropBase.PLACE_STAFF_RACK if there else &"", RACK)
	ViewLater.run()


func test_an_empty_rack_says_what_it_is_for() -> void:
	_tell([])
	_stand(0)
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Staffs you send home hang here", "a note")
	_press(0, &"take")
	check(not _hud.get_rack(0).is_open(), "and A opens nothing")
	_tell([&"moon"])
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Visit Staff Rack", "one came: A opens it")


func test_a_takes_one_along_and_hangs_it_back() -> void:
	_tell([&"moon", &"star"])
	_stand(0)
	_press(0, &"take")
	var menu: RackMenuScript = _hud.get_rack(0)
	check(menu.is_open() and not _hud.get_rack(1).is_open() and not _hud.get_place(0).is_open(), "A opens its own, nobody else's")
	check_equal([menu.rows()[0].call(&"words"), menu.rows()[1].call(&"words")], ["Old moon", "Old star"], "a row a staff")
	_press(0, &"move_down")
	_press(0, &"accept")
	check_equal([menu.sheet_of(), menu.title_text(), _asked], [1, "Old star", []], "A on one shows its sheet")
	_press(0, &"accept")
	_press(0, &"accept")
	check_equal(_asked, [[0, 1]], "A there takes it along: asked for once, until it is answered")
	_tell([&"moon", &"star"], PackedInt32Array([1, -1, -1, -1]))
	check_equal([menu.sheet_of(), menu._choose_word()], [1, "Hang back"], "it stays open, and A hangs it back now")
	_press(0, &"accept")
	check_equal(_asked, [[0, 1], [0, 1]], "by the same command")
	_tell([&"moon", &"star"])
	_tell([&"moon", &"star"], PackedInt32Array([1, -1, -1, -1]))
	_press(0, &"back")
	check(menu.is_open() and menu.focused_row() == 1, "B goes back to the staffs, on the same one")
	check_equal(menu.rows()[1].call(&"note_words"), "With you", "which says who has it")
	_press(0, &"back")
	check(not menu.is_open(), "B again closes it")


func test_one_another_player_has_is_not_to_be_had() -> void:
	_tell([&"moon"], PackedInt32Array([-1, 0, -1, -1]))
	for seat in 2:
		_stand(seat)
		_press(seat, &"take")
	var menu: RackMenuScript = _hud.get_rack(0)
	check(menu.is_open() and _hud.get_rack(1).is_open(), "both look at once")
	check_equal(menu.rows()[0].call(&"note_words"), "Player 2", "it says whose")
	_press(0, &"accept")
	_press(0, &"accept")
	check_equal([_asked, menu.title_text()], [[], "Player 2 takes that one"], "A says so and sends nothing")
	_bus.rack_refused.emit(0, &"busy")
	ViewLater.run()
	check_equal(menu.title_text(), "Not in the middle of a spell", "a refusal says why")
	_stand(0, false)
	check(not menu.is_open() and _hud.get_rack(1).is_open(), "who walks off closes only theirs")


func test_a_staff_this_build_has_not_is_left_out() -> void:
	_tell([&"no_such_staff", &"moon"])
	_stand(0)
	_press(0, &"take")
	_press(0, &"accept")
	_press(0, &"accept")
	check_equal(_asked, [[0, 1]], "its peg is still its own")


## Its sheet (kept staffs KS6): each number that grows with its next and its price, asked for with the hub's one place
## command; what it can't pay says so and sends nothing; undoing asks first.
func test_a_staff_grows_on_its_sheet() -> void:
	var acts: Array = []
	_bus.place_act_requested.connect(func(seat: int, place: StringName, row: StringName, arg: int) -> void: acts.append([seat, place, row, arg]))
	_tell([&"moon"])
	_tell_heartwood(5)
	_stand(0)
	_press(0, &"take")
	_press(0, &"accept")
	var menu: RackMenuScript = _hud.get_rack(0)
	_press(0, &"move_down")
	check_equal(menu._items.map(func(row: Dictionary) -> StringName: return row["key"]), [&"take", &"grow_slots", &"grow_max_mana", &"grow_mana_regen", &"grow_cooldown", &"grow_damage_mult"], "its rows")
	check_equal([menu.rows()[1].call(&"number_words"), menu.rows()[1].call(&"price_words")], ["4 > 5", "5"], "the next rung and its price")
	check_equal([menu._items[5]["now"], menu._items[5]["next"], menu._items[5]["price"]], ["100%", "120%", 100], "the damage too")
	_press(0, &"accept")
	_press(0, &"accept")
	check_equal(acts, [[0, PropBase.PLACE_STAFF_RACK, &"grow_slots", 0]], "asked for once")
	_bus.place_act_done.emit(0, PropBase.PLACE_STAFF_RACK, &"grow_slots", "")
	_tell_heartwood(0)
	var grown := KeptStaff.new()
	grown.id = &"moon"
	grown.numbers = StaffNumbers.new()
	_bus.rack_told.emit(true, RACK, [grown.grown(&"slots", 5.0, 5)] as Array[KeptStaff], NOBODY)
	ViewLater.run()
	_press(0, &"accept")
	check_equal([acts.size(), menu.title_text()], [1, GrowRow.SHORT], "too little: it says so and sends nothing")
	_press(0, &"move_up")
	_press(0, &"move_up")
	check_equal([menu._focused()["key"], menu._focused()["price"]], [UngrowRow.ID, 5], "what it grew can be undone")
	_press(0, &"accept")
	check_equal([acts.size(), menu.title_text()], [1, RackMenuScript.SURE_TEXT], "it asks")
	_press(0, &"back")
	check(menu.sheet_of() == 0 and menu.title_text() != RackMenuScript.SURE_TEXT, "B takes the question back")
	_press(0, &"accept")
	_press(0, &"accept")
	check_equal(acts.back(), [0, PropBase.PLACE_STAFF_RACK, UngrowRow.ID, 0], "twice: undone")


func test_undoing_says_that_its_cards_go_too() -> void:
	var menu := own(RackMenuScript.new()) as RackMenuScript
	var kept := KeptStaff.new()
	kept.id = &"moon"
	kept.numbers = StaffNumbers.new()
	menu._staffs = [{"peg": 0, "kept": kept}] as Array[Dictionary]
	menu._peg = 0
	check_equal(menu._sure_text(), RackMenuScript.SURE_TEXT, "nothing built in")
	kept.numbers.built_in = [&"homing"] as Array[StringName]
	check_equal(menu._sure_text(), RackMenuScript.SURE_CARDS_TEXT, "a card built in")


func test_a_unique_staff_only_goes_along() -> void:
	_tell([&"wellspring"])
	_stand(0)
	_press(0, &"take")
	_press(0, &"accept")
	check_equal(_hud.get_rack(0)._items.size(), 1, "nothing of it grows")


## Regression: a question asked of a row that another player's press took away was still asked of the row now there.
func test_a_question_goes_with_its_row() -> void:
	var grown := KeptStaff.new()
	grown.id = &"moon"
	grown.numbers = StaffNumbers.new()
	_bus.rack_told.emit(true, RACK, [grown.grown(&"slots", 5.0, 5)] as Array[KeptStaff], NOBODY)
	_tell_heartwood(500)
	_stand(0)
	_press(0, &"take")
	_press(0, &"accept")
	_press(0, &"move_up")
	_press(0, &"accept")
	var menu: RackMenuScript = _hud.get_rack(0)
	check_equal(menu.title_text(), RackMenuScript.SURE_TEXT, "asked")
	_bus.rack_told.emit(true, RACK, [grown] as Array[KeptStaff], NOBODY)
	ViewLater.run()
	check(menu.title_text() != RackMenuScript.SURE_TEXT and not menu._asked, "another undid it: nothing is asked any more")


## The staff a seat looks at is told, for the rack to lift it, and that it looks at none as its menu closes.
func test_the_staff_looked_at_is_told() -> void:
	var looked: Array = []
	_bus.rack_looked.connect(func(seat: int, peg: int) -> void: looked.append([seat, peg]))
	_tell([&"moon", &"star"])
	_stand(0)
	for action: StringName in [&"take", &"move_down", &"accept", &"back", &"back"]:
		_press(0, action)
	check_equal(looked, [[0, 0], [0, 1], [0, -1]], "each once, its page too")
	check_equal(_hud.get_rack(0).rows()[0].call(&"damage_words"), "Damage 100%", "its damage is said, always")


## Regression: an open menu stayed where it was, or jumped, as its room changed.
func test_it_glides_to_a_new_room_and_stands_on_its_bottom() -> void:
	_tell([&"moon", &"star"])
	_stand(0)
	_press(0, &"take")
	var menu: RackMenuScript = _hud.get_rack(0)
	for frame in 20:
		menu.step()
	check_equal(menu.position.y + menu.size.y, menu.room.end.y, "on its room's bottom")
	var was: Vector2 = menu.position
	menu.move_room(Rect2(menu.room.position - Vector2(0.0, 60.0), menu.room.size - Vector2(80.0, 20.0)))
	check_equal(menu.position, was, "it does not jump")
	menu.step()
	check(menu.position.y < was.y and menu.position.y > was.y - 40.0, "it glides")
	for frame in 40:
		menu.step()
	check(not menu.is_moving(), "and comes to rest")
	check_equal(menu.position.y + menu.size.y, menu.room.end.y, "on the new one's")


## Regression: another player's taking re-armed A before this seat's own was answered.
func test_another_s_taking_is_no_answer_to_this_seat_s() -> void:
	_tell([&"moon", &"star"])
	_stand(0)
	for action: StringName in [&"take", &"accept", &"accept"]:
		_press(0, action)
	_tell([&"moon", &"star"], PackedInt32Array([-1, 1, -1, -1]))
	_press(0, &"accept")
	check_equal(_asked, [[0, 0]], "still waiting")
	_tell([&"moon", &"star"], PackedInt32Array([0, 1, -1, -1]))
	_press(0, &"accept")
	check_equal(_asked, [[0, 0], [0, 0]], "answered: it can be hung back")


## An open menu follows as other seats come and go: below the rack while nobody has the quarter under its seat's, up in its
## own as one joins there, and down again as they leave, gliding each way.
func test_it_makes_room_as_a_player_joins_and_leaves() -> void:
	# All four are in play here: nobody under seat 0 to begin with.
	_bus.player_left.emit(2)
	_tell([&"moon", &"star"])
	_stand(0)
	_press(0, &"take")
	var menu: RackMenuScript = _hud.get_rack(0)
	var half: float = (_hud.get_node("Root") as Control).size.y * 0.5
	_rest(menu)
	check(menu.position.y >= half, "below the rack, in the lower half (%s)" % menu.position)
	var was: Vector2 = menu.position
	_bus.player_joined.emit(2)
	_hud.step_corners()
	check_equal(menu.position, was, "it does not jump as one joins under it")
	menu.step()
	check(menu.position.y < was.y and menu.position.y > half * 0.5, "it glides up (%s)" % menu.position)
	_rest(menu)
	check(menu.is_open() and menu.position.y + menu.size.y <= half, "its own quarter now (%s)" % menu.position)
	var up: Vector2 = menu.position
	_bus.player_left.emit(2)
	_hud.step_corners()
	menu.step()
	check(menu.position.y > up.y and menu.position.y < was.y, "it glides down (%s)" % menu.position)
	_rest(menu)
	check_equal(menu.position, was, "and back as they leave")


## The HUD's frames until `menu` rests.
func _rest(menu: RackMenuScript) -> void:
	for frame in 90:
		_hud.step_corners()
		menu.step()
