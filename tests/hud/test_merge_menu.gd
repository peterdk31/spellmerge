extends "res://tests/support/suite.gd"
## The merge menu at a Spellmerger's stone (docs/milestones/run-loop.md, RL6b; hud/menus/merge,
## hud/panels): a seat's body at the stone is shown "Merge cards" (a note with nothing to merge), and
## its A opens its own merge menu, a row a pair it may merge; down moves the focus, A on a row sends the
## command `card_merge_requested` once (A waits for the answer), a merge and a refusal show in its
## title; B closes it, and so does leaving the stone's reach. Four seats' menus open at once and
## nothing pauses. Opening and moving the focus play their frames (Smooth).

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const MergeMenuScript := preload("res://hud/menus/merge/merge_menu.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const STONE: Vector2 = Vector2(40, 30)

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
## Every `card_merge_requested` sent, as [seat, card, level].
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
	_bus.card_merge_requested.connect(func(seat: int, card: StringName, level: int) -> void: _asked.append([seat, card, level]))
	for seat in 4:
		_input.add_virtual_device(seat)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_merge_menu_save.cfg")
	root.add_child(_hud)
	own(_hud)
	for seat in 4:
		_bus.player_joined.emit(seat)
	_bus.room_entered.emit(&"test_room", 0)


func _tap(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)


func _frame() -> void:
	_hud.poll()
	_focus.poll()


## Two pairs as the Rewards area says them: two bolts to level 2 (paid for), two level 2 leaps to 3.
func _pairs() -> Array[Dictionary]:
	return [
		{"kind": ItemKinds.CARD, "id": &"bolt", "level": 2, "from": 1, "name": "Bolt, level 2", "icon": null, "description": "", "tier": 0, "price": 15, "afford": true},
		{"kind": ItemKinds.CARD, "id": &"leap", "level": 3, "from": 2, "name": "Leap, level 3", "icon": null, "description": "", "tier": 0, "price": 40, "afford": false},
	]


func _at_stone(seat: int, pairs: Array[Dictionary] = _pairs()) -> void:
	_bus.merger_near_changed.emit(seat, true, STONE, pairs)


func _settle(menu: MergeMenuScript, most: int = 30) -> int:
	var frames: int = 0
	while menu.is_moving() and frames < most:
		menu.step()
		frames += 1
	return frames


func _open(seat: int) -> MergeMenuScript:
	_at_stone(seat)
	_tap(seat, &"take")
	_frame()
	var menu: MergeMenuScript = _hud.get_merge(seat)
	_settle(menu)
	return menu


func test_a_at_the_stone_opens_the_seats_merge_menu() -> void:
	var menu: MergeMenuScript = _hud.get_merge(0)
	_tap(0, &"take")
	_frame()
	check(not menu.is_open(), "away from a stone, A opens nothing")
	_at_stone(0, [] as Array[Dictionary])
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Two copies merge here", "nothing to merge: a note")
	_tap(0, &"take")
	_frame()
	check(not menu.is_open(), "and A opens nothing")
	_at_stone(0)
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Merge cards", "a pair to merge: A merges")
	_tap(0, &"take")
	_frame()
	check(menu.is_open() and menu.visible, "A at the stone opens the seat's merge menu")
	check(not _hud.get_merge(1).is_open(), "nobody else's")
	check_equal(menu.title_text(), "Spellmerger", "its title")
	var shown: Array[String] = []
	for row in menu.rows():
		if row.visible:
			shown.append(row.words())
	check_equal(shown, ["Bolt, level 2", "Leap, level 3"] as Array[String], "a row a pair, the card a level up")
	check_equal(menu.rows()[0].price_words(), "15 coins", "with its price")
	check(_hud.reward_room(0).encloses(Rect2(menu.position, Vector2(menu.size.x, 1.0))), "in its seat's room")


func test_a_on_a_row_asks_once_and_the_answer_shows_in_the_title() -> void:
	var menu: MergeMenuScript = _open(0)
	_tap(0, &"move_down")
	_frame()
	check_equal(menu.focused_row(), 1, "down moves to the second pair")
	_tap(0, &"accept")
	_frame()
	_tap(0, &"accept")
	_frame()
	check_equal(_asked, [[0, &"leap", 2]], "the second pair's merge asked once: A waits for the answer")
	_bus.card_merge_refused.emit(0, Merger.REFUSED_NO_COINS)
	check_equal(menu.title_text(), "Not enough coins", "the refusal says why")
	_tap(0, &"move_up")
	_frame()
	_tap(0, &"accept")
	_frame()
	check_equal(_asked.back(), [0, &"bolt", 1], "answered: A asks again")
	_bus.card_merged.emit(0, &"bolt", 2, 15, STONE)
	check_equal(menu.title_text(), "Merged: Bolt, level 2", "the merge says so")
	check(menu.is_open(), "and it stays open for the next")


func test_b_or_leaving_the_stone_closes_it() -> void:
	var menu: MergeMenuScript = _open(0)
	_tap(0, &"back")
	_frame()
	check(not menu.is_open(), "B closes it")
	check_equal(_settle(menu), MergeMenuScript.OPEN_FRAMES, "it rolls up a step a frame")
	check(not menu.visible, "then hides")
	# A frame with no menu (the press that closed one never opens another).
	_frame()
	menu = _open(0)
	check(menu.is_open(), "open again")
	_bus.merger_near_changed.emit(0, false, Vector2.ZERO, [] as Array[Dictionary])
	check(not menu.is_open(), "out of the stone's reach it closes")
	check(_asked.is_empty(), "nothing asked")


func test_four_seats_merge_at_once_and_nothing_pauses() -> void:
	for seat in 4:
		_at_stone(seat)
		_tap(seat, &"take")
	_frame()
	for seat in 4:
		check(_hud.get_merge(seat).is_open(), "seat %d's menu open" % seat)
	check(not root.get_tree().paused, "nothing paused")
	for seat in 4:
		_tap(seat, &"accept")
	_frame()
	check_equal(_asked.size(), 4, "each seat asks its own merge in the same frame")


func test_opening_and_moving_play_their_frames() -> void:
	_at_stone(0)
	_tap(0, &"take")
	_frame()
	var menu: MergeMenuScript = _hud.get_merge(0)
	var heights: Array[float] = []
	while menu.is_moving() and heights.size() < 20:
		menu.step()
		heights.append(menu.size.y)
	check(heights.size() >= 3, "it unrolls over 3 frames at least (%d)" % heights.size())
	for at in range(1, heights.size()):
		check(heights[at] > heights[at - 1], "a step down each frame")
	_tap(0, &"move_down")
	_frame()
	check(menu.is_moving(), "the rim slides to the next row")
	check(_settle(menu) >= 3, "over 3 frames at least")
	_at_stone(0, [_pairs()[0]] as Array[Dictionary])
	check(menu.is_moving(), "a pair gone: its height steps to the new one")
	check(_settle(menu) >= 1, "by frames, never in one jump")


## The flat look (HUD redesign H5a): the focus ring eases in as it opens, and the rows follow the Text
## size, laid out again without overlapping, the height stepping to the new one.
func test_the_ring_eases_in_and_the_rows_follow_the_text_size() -> void:
	_at_stone(0)
	_tap(0, &"take")
	_frame()
	var menu: MergeMenuScript = _hud.get_merge(0)
	check(menu.is_moving(), "it opens over frames, the ring easing in")
	_settle(menu)
	var normal: float = menu.size.y
	UiText.apply(TextSize.LARGE)
	for row in menu.rows():
		row.notification(Control.NOTIFICATION_THEME_CHANGED)
	menu.notification(Control.NOTIFICATION_THEME_CHANGED)
	var frames: int = _settle(menu)
	var large: float = menu.size.y
	var rows: Array = menu.rows()
	var apart: bool = rows[1].position.y >= rows[0].position.y + rows[0].size.y
	UiText.apply(TextSize.NORMAL)
	for row in menu.rows():
		row.notification(Control.NOTIFICATION_THEME_CHANGED)
	menu.notification(Control.NOTIFICATION_THEME_CHANGED)
	_settle(menu)
	check(large > normal, "taller at Large: %s to %s" % [normal, large])
	check(frames >= 1, "stepping there, a step a frame (%d)" % frames)
	check(apart, "its rows apart at Large")
	check_equal(menu.size.y, normal, "back at Normal")


## `count` pairs, each a card of its own (a seat holding many pairs: more than VISIBLE_ROWS).
func _many(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for at in count:
		out.append({"kind": ItemKinds.CARD, "id": StringName("card%d" % at), "level": 2, "from": 1, "name": "Card %d, level 2" % at, "icon": null, "description": "", "tier": 0, "price": 10, "afford": true})
	return out


func _open_many(seat: int, count: int) -> MergeMenuScript:
	_at_stone(seat, _many(count))
	_tap(seat, &"take")
	_frame()
	var menu: MergeMenuScript = _hud.get_merge(seat)
	_settle(menu)
	return menu


## The words of the rows drawn now, in order.
func _drawn(menu: MergeMenuScript) -> Array[String]:
	var out: Array[String] = []
	for row in menu.rows():
		if row.visible:
			out.append(row.words())
	return out


## A regression of the owner's audit (2026-12-16): past MOST_ROWS = 6 pairs could not be reached. Now
## the list scrolls: down reaches the tenth pair, its row drawn, and A asks for it.
func test_a_long_list_scrolls_to_every_pair() -> void:
	var menu: MergeMenuScript = _open_many(0, 10)
	check_equal(_drawn(menu).size(), menu.list_window().visible(), "a window of rows")
	check(menu.size.y <= _hud.reward_room(0).size.y, "inside its room: %s in %s" % [menu.size, _hud.reward_room(0)])
	for _at in 9:
		_tap(0, &"move_down")
		_frame()
		_settle(menu)
	check_equal(menu.focused_row(), 9, "down reaches the tenth pair")
	check(menu.first_shown() > 0, "the list scrolled")
	check(_drawn(menu).has("Card 9, level 2"), "the tenth pair's row is drawn")
	_tap(0, &"accept")
	_frame()
	check_equal(_asked, [[0, &"card9", 1]], "A asks for the tenth pair")
	_tap(0, &"move_down")
	_frame()
	check_equal(menu.focused_row(), 0, "a fresh press at the end wraps to the first")
	check(menu.is_moving(), "the list scrolls back over frames, never in one jump")
	_settle(menu, 120)
	check_equal(menu.first_shown(), 0, "back at the top")


func test_a_held_press_stops_at_the_end() -> void:
	var menu: MergeMenuScript = _open_many(0, 10)
	_input.send_virtual(0, &"move_down", 1.0)
	for _at in 80:
		_hud.poll()
		_focus.poll(0.05)
	check_equal(menu.focused_row(), 9, "held, it repeats down to the last pair and stops there")
	_input.send_virtual(0, &"move_down", 0.0)
	_frame()


func test_lt_and_rt_page_by_a_screen() -> void:
	var menu: MergeMenuScript = _open_many(0, 10)
	var screen: int = menu.list_window().visible()
	_tap(0, &"staff_2")
	_frame()
	check_equal(menu.focused_row(), screen, "RT: a screen on")
	var presses: int = 1
	while menu.focused_row() < 9 and presses < 10:
		_tap(0, &"staff_2")
		_frame()
		presses += 1
		check(menu.focused_row() == mini(screen * presses, 9), "RT stops at the last first (%d)" % menu.focused_row())
	_tap(0, &"staff_2")
	_frame()
	check_equal(menu.focused_row(), 0, "and from the last goes round to the first")
	_tap(0, &"staff_4")
	_frame()
	check_equal(menu.focused_row(), 9, "LT from the first goes round to the last")
	_tap(0, &"staff_4")
	_frame()
	check_equal(menu.focused_row(), 9 - screen, "LT: a screen back")


func test_left_and_right_do_nothing_in_the_list() -> void:
	var menu: MergeMenuScript = _open_many(0, 4)
	_tap(0, &"move_right")
	_frame()
	_tap(0, &"move_left")
	_frame()
	check_equal(menu.focused_row(), 0, "the list hears only up and down")


func test_the_action_row_says_merge_and_close_and_page_while_it_scrolls() -> void:
	var menu: MergeMenuScript = _open(0)
	check_equal(menu.actions().actions(), [&"accept", &"back"] as Array[StringName], "A and B")
	check_equal(menu.actions().words(), "Merge", "A merges")
	check_equal(String(menu.actions().entry_of(&"back").get(&"lead", "")), "Close", "B closes")
	_tap(0, &"back")
	_frame()
	_settle(menu)
	_frame()
	menu = _open_many(0, 10)
	check_equal(menu.actions().actions(), [&"accept", &"back", &"staff_4"] as Array[StringName], "LT and RT page a long list")


## The owner, 2026-12-16: menus remember focus per seat until the run ends, by the pair where pairs
## change.
func test_it_opens_again_on_the_pair_it_closed_on_until_the_run_ends() -> void:
	var menu: MergeMenuScript = _open_many(0, 10)
	for _at in 7:
		_tap(0, &"move_down")
		_frame()
	_tap(0, &"back")
	_frame()
	_settle(menu)
	_frame()
	menu = _open_many(0, 10)
	check_equal(menu.focused_row(), 7, "opened again on the pair it closed on")
	check(_drawn(menu).has("Card 7, level 2"), "in view")
	_tap(0, &"back")
	_frame()
	_settle(menu)
	_frame()
	var fewer: Array[Dictionary] = _many(10)
	fewer.remove_at(2)
	menu = _hud.get_merge(0)
	_at_stone(0, fewer)
	_tap(0, &"take")
	_frame()
	check_equal(menu.focused_row(), 6, "a pair before it gone: found again by its card")
	_tap(0, &"back")
	_frame()
	_settle(menu)
	_frame()
	_bus.run_ended.emit(true)
	menu = _open_many(0, 10)
	check_equal(menu.focused_row(), 0, "the run over: from the first again")


## The review of 2026-12-16: a pair above the focused one going keeps the focus (and its rim) on its
## pair; the last pair merged rolls the menu up with its rows in place; a run ending while it is open
## is not undone as it closes.
func test_pairs_changing_while_open_keep_the_focus_and_the_rows() -> void:
	var menu: MergeMenuScript = _open_many(0, 10)
	for _at in 5:
		_tap(0, &"move_down")
		_frame()
	_settle(menu, 120)
	var fewer: Array[Dictionary] = _many(10)
	fewer.remove_at(1)
	_at_stone(0, fewer)
	check_equal(menu.focused_row(), 4, "the focus stays on its pair, a row up")
	check(menu.is_moving(), "the rim slides to it")
	_settle(menu, 120)
	var rim: Rect2 = menu.call("_rim_now")
	var row_y: float = menu.list_window().row_y(4, menu.call("_pitch"))
	check_equal(rim.position.y, roundf(menu.get_node("List").position.y + row_y), "the rim on the focused row")
	var list_height: float = (menu.get_node("List") as Control).size.y
	_at_stone(0, [] as Array[Dictionary])
	check(not menu.is_open(), "nothing left to merge: it closes")
	menu.step()
	check_equal((menu.get_node("List") as Control).size.y, list_height, "its rows stay as it rolls up, never collapsing at once")
	_settle(menu)
	menu = _open_many(0, 10)
	for _at in 3:
		_tap(0, &"move_down")
		_frame()
	_bus.run_ended.emit(false)
	_tap(0, &"back")
	_frame()
	_settle(menu)
	_frame()
	menu = _open_many(0, 10)
	check_equal(menu.focused_row(), 0, "a run ended while it was open: from the first again")
