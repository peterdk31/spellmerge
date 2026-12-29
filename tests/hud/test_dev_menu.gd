extends "res://tests/support/suite.gd"
## The developer menu (the owner, 2026-12-09; hud/menus/dev/): its rows list every kind of item the
## registry holds and every enemy and boss, found by folder; its combo (a gamepad's Back and Start, or
## the keyboard's F12, held `DevCombo.HOLD_SECONDS`) opens it for that seat, in its room, and Back's
## and Start's own menus do not open meanwhile (a tap of either still does, as let go); B and Start
## close it; A sends the row's command; a machine that is no host opens none. Through the panels, with
## a real wizard (tests/gameplay/player/wizard_fixture.gd); and DevCombo and DevRows alone.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const DevCombo := preload("res://hud/menus/dev/dev_combo.gd")
const Rows := preload("res://hud/menus/dev/dev_rows.gd")
const ListWindow := preload("res://hud/widgets/list_window.gd")
const PerfOverlayScript := preload("res://hud/menus/dev/perf_overlay.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_no_save.cfg"
const POLL: float = 0.1
## The real gamepad seat 1 plays on.
const PAD: int = 3

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
var _world: WizardFixture
## Every dev_give_requested [player, kind, id, level] and dev_spawn_requested [player, id].
var _gives: Array = []
var _spawns: Array = []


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
	_gives.clear()
	_spawns.clear()
	_bus.dev_give_requested.connect(func(player: int, kind: StringName, id: StringName, level: int) -> void: _gives.append([player, kind, id, level]))
	_bus.dev_spawn_requested.connect(func(player: int, id: StringName) -> void: _spawns.append([player, id]))
	_hud = own((load(HUD_SCENE_PATH) as PackedScene).instantiate()) as HudScript
	_hud.events = _bus
	_hud.settings = SettingsFile.new(NO_SAVE)
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.spells = _world.spells
	root.add_child(_hud)
	_hud.get_dev_menus().set_registry(_world.registry)
	_input.joy_name_provider = func(_device: int) -> String: return "Xbox Controller"
	_input.add_virtual_device(0)
	own(_world.wizard(0, Vector2.ZERO))
	_bus.player_joined.emit(0)
	# Seat 1 on a real gamepad.
	_button(JOY_BUTTON_A, true)
	_button(JOY_BUTTON_A, false)
	own(_world.wizard(1, Vector2(64.0, 0.0)))
	_bus.player_joined.emit(1)
	_bus.room_entered.emit(&"test_room", 0)
	_hud.poll(POLL)


func _button(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = PAD
	event.button_index = button
	event.pressed = down
	_input.handle_event(event)


func _polls(count: int) -> void:
	for i in count:
		_hud.poll(POLL)


func _menu(seat: int) -> Control:
	return _hud.get_dev_menus().menu(seat)


## Polls past the hold's length.
func _hold_polls() -> int:
	return ceili(DevCombo.HOLD_SECONDS / POLL) + 1


# --- The rows ---------------------------------------------------------------------------------

func test_give_lists_every_kind_of_item_the_registry_holds() -> void:
	var listed: Dictionary = {}
	for section: StringName in Rows.sections(Rows.GIVE):
		for row: Dictionary in Rows.rows(Rows.GIVE, section, _world.registry, _world.spells):
			listed["%s/%s" % [row["kind"], row["id"]]] = row
			check(String(row["name"]) != "", "%s %s has a name" % [row["kind"], row["id"]])
	for kind: StringName in ItemKinds.kinds():
		for folder: StringName in ItemKinds.content_of(kind):
			for id: StringName in _world.registry.get_ids(folder):
				if ItemKinds.is_content(kind, _world.registry.get_resource(folder, id)):
					check(listed.has("%s/%s" % [kind, id]), "the %s %s is listed" % [kind, id])
	var premade: int = 0
	for folder: StringName in ItemKinds.premade_of(ItemKinds.STAFF):
		for id: StringName in _world.registry.get_ids(folder):
			# The folder holds other items too (open-world OW13: the rift shard, a curio, listed as one
			# above): only a staff is a premade staff.
			if not _world.registry.get_resource(folder, id) is StaffItem:
				continue
			premade += 1
			check(listed.has("%s/%s" % [ItemKinds.STAFF, id]), "the premade staff %s is listed" % id)
			var row: Dictionary = listed.get("%s/%s" % [ItemKinds.STAFF, id], {})
			check(row.get("head") != null, "with its head for an icon")
	check(premade > 0, "the premade staffs are found (%d)" % premade)
	for id: StringName in _world.registry.get_ids(Rows.ROLL_FOLDER):
		check(listed.has("%s/%s" % [Rows.ROLLED, id]), "a staff rolled by the %s tier is listed" % id)
	var relic: Dictionary = listed.get("%s/%s" % [ItemKinds.RELIC, _world.registry.get_ids(&"relics")[0]], {})
	check(relic.get("icon") != null, "a relic with its icon")
	check(listed.has("%s/%s" % [ItemKinds.KEY, KeyBase.ID]) and listed.has("%s/%s" % [ItemKinds.COIN, CoinBase.ID]), "keys and coins")


func test_a_cards_rows_follow_the_level() -> void:
	var cards: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var first: Array[Dictionary] = Rows.rows(Rows.GIVE, cards, _world.registry, _world.spells, 1)
	var top: Array[Dictionary] = Rows.rows(Rows.GIVE, cards, _world.registry, _world.spells, CardLevels.TOP)
	check(not first.is_empty() and first.size() == top.size(), "the same cards at each level")
	check_equal(int(top[0]["level"]), CardLevels.TOP, "given at the level")
	check(int(top[0]["tier"]) >= int(first[0]["tier"]), "a level up is no lower a tier")
	check_equal(Rows.give_of(top[0]), {"kind": ItemKinds.CARD, "id": top[0]["id"], "level": CardLevels.TOP}, "its command")


func test_spawn_lists_every_enemy_and_boss() -> void:
	var listed: Dictionary = {}
	for section: StringName in Rows.sections(Rows.SPAWN):
		for row: Dictionary in Rows.rows(Rows.SPAWN, section, _world.registry, _world.spells):
			listed[row["id"]] = row
	for folder: StringName in EnemyBase.FOLDERS:
		for id: StringName in _world.registry.get_ids(folder):
			var data := _world.registry.get_resource(folder, id) as EnemyBase
			if data != null and data.scene != null:
				check(listed.has(id), "%s is listed" % id)
	check_equal(String(listed.get(&"old_broom", {}).get("tag", "")), Rows.BOSS_TAG, "a boss is tagged")
	check_equal(String(listed.get(&"bound_three", {}).get("tag", "")), Rows.MINI_BOSS_TAG, "a mini boss is tagged")
	check_equal(String(listed.get(&"crypt_mite", {}).get("tag", "")), "", "an enemy has no tag")


# --- The combo --------------------------------------------------------------------------------

func test_the_hold_fills_once_and_again_only_after_letting_go() -> void:
	var combo := DevCombo.new()
	check(not combo.hold(0, true, true, DevCombo.HOLD_SECONDS * 0.5), "half a hold is not enough")
	check(is_equal_approx(combo.share(0), 0.5), "half full")
	check(combo.hold(0, true, true, DevCombo.HOLD_SECONDS * 0.5), "the whole hold fills")
	check(not combo.hold(0, true, true, DevCombo.HOLD_SECONDS * 2.0), "held on, it fills no more")
	check(not combo.hold(0, false, true, POLL), "let go")
	check(not combo.hold(0, true, false, DevCombo.HOLD_SECONDS * 2.0), "where it may not open, it never fills")
	check_equal(combo.share(0), 0.0, "and shows nothing")
	check(combo.hold(0, true, true, DevCombo.HOLD_SECONDS), "held again where it may, it fills")


func test_backs_and_starts_presses_act_as_let_go_and_never_for_the_combo() -> void:
	var combo := DevCombo.new()
	check_equal(combo.gate(0, true, true, DevCombo.PAUSE, DevCombo.PAUSE), 0, "a pad's Start held waits")
	check_equal(combo.gate(0, true, true, 0, 0), DevCombo.PAUSE, "and acts as let go")
	check_equal(combo.gate(0, true, true, DevCombo.SELECT, 0), DevCombo.SELECT, "a tap within a poll acts at once")
	check_equal(combo.gate(0, true, true, DevCombo.PAUSE, DevCombo.PAUSE), 0, "Start down")
	check_equal(combo.gate(0, true, true, DevCombo.SELECT, DevCombo.BOTH), 0, "then Back: the combo")
	check_equal(combo.gate(0, true, true, 0, DevCombo.SELECT), 0, "Start let go: nothing")
	check_equal(combo.gate(0, true, true, 0, 0), 0, "both let go: nothing")
	check_equal(combo.gate(0, true, true, DevCombo.PAUSE, 0), DevCombo.PAUSE, "the next tap acts again")
	check_equal(combo.gate(0, false, true, DevCombo.PAUSE, DevCombo.PAUSE), DevCombo.PAUSE, "the keyboard's press acts at once")
	check_equal(combo.gate(0, true, false, DevCombo.PAUSE, DevCombo.PAUSE), DevCombo.PAUSE, "in a menu, a pad's press acts at once")


func test_a_pads_back_and_start_held_open_its_menu_and_neither_of_theirs() -> void:
	_button(JOY_BUTTON_START, true)
	_hud.poll(POLL)
	_button(JOY_BUTTON_BACK, true)
	_polls(3)
	check(_hud.get_dev_menus().hold_share(1) > 0.0, "the hold fills")
	_polls(_hold_polls())
	check(_menu(1).is_open(), "held long enough, seat 1's menu opens")
	check(not _menu(0).is_open(), "nobody else's")
	check(_input.is_captured(1), "it holds the seat's input")
	check(not _input.is_captured(0), "and no one else's")
	check(not _hud.get_pause_menu().is_open(), "Start's pause menu did not open")
	check(not _hud.get_equipment(1).is_open(), "Back's Select menu did not open")
	_button(JOY_BUTTON_START, false)
	_button(JOY_BUTTON_BACK, false)
	_polls(2)
	check(not _hud.get_pause_menu().is_open(), "nor as they are let go")
	check_equal(_menu(1).get_global_rect().size, _hud.select_room(1).size, "in the seat's room")
	_button(JOY_BUTTON_START, true)
	_hud.poll(POLL)
	check(not _menu(1).is_open(), "Start closes it")
	_button(JOY_BUTTON_START, false)
	_polls(2)
	check(not _hud.get_pause_menu().is_open(), "and opens no pause menu as let go")


func test_a_tap_of_start_on_a_pad_still_opens_the_pause_menu() -> void:
	_button(JOY_BUTTON_START, true)
	_hud.poll(POLL)
	check(not _hud.get_pause_menu().is_open(), "held, not yet")
	_button(JOY_BUTTON_START, false)
	_hud.poll(POLL)
	check(_hud.get_pause_menu().is_open(), "let go, the pause menu opens")


func test_the_keyboards_key_held_opens_its_seats_menu_and_b_closes_it() -> void:
	_hud.get_dev_menus().press_key(KEY_F12, true)
	_polls(_hold_polls())
	check(_menu(0).is_open(), "F12 held opens the keyboard's seat's menu (this machine's first)")
	_hud.get_dev_menus().press_key(KEY_F12, false)
	_focus.cancel(0)
	check(not _menu(0).is_open(), "B in the column closes it")
	check(not _input.is_captured(0), "and gives the input back")


func test_a_rows_a_sends_its_command() -> void:
	_hud.get_dev_menus().press_key(KEY_F12, true)
	_polls(_hold_polls())
	_hud.get_dev_menus().press_key(KEY_F12, false)
	var menu: Control = _menu(0)
	# Down to Cards, in, level 2, A.
	while menu.call(&"focused_section") != ItemKinds.bag_of(ItemKinds.CARD):
		menu.call(&"move", Vector2i(0, 1))
	menu.call(&"accept")
	check(menu.call(&"in_list"), "in the cards' list")
	menu.call(&"step_level")
	menu.call(&"accept")
	var row: Dictionary = menu.call(&"picked")
	check_equal(_gives, [[0, ItemKinds.CARD, row["id"], 2]], "A gives the picked card at level 2")
	check(String(menu.call(&"note_text")).begins_with("Sent"), "and says so")
	menu.call(&"show_tab", Rows.SPAWN)
	menu.call(&"move", Vector2i(0, 1))
	menu.call(&"accept")
	menu.call(&"accept")
	row = menu.call(&"picked")
	check_equal(_spawns, [[0, row["id"]]], "A spawns the picked enemy")


func test_a_machine_that_is_no_host_opens_none() -> void:
	_hud.get_dev_menus().is_host = func() -> bool: return false
	_button(JOY_BUTTON_START, true)
	_button(JOY_BUTTON_BACK, true)
	_hud.get_dev_menus().press_key(KEY_F12, true)
	_polls(_hold_polls() * 2)
	check(not _menu(0).is_open() and not _menu(1).is_open(), "no menu opens")
	check_equal(_hud.get_dev_menus().hold_share(1), 0.0, "and no hold fills")
	check(_gives.is_empty() and _spawns.is_empty(), "nothing sent")


## Regression (the pad routing pass, 2026-12-16): a pad's Start and Back in play acted only as let go
## (so the developer combo opens neither's menu) even where the combo can never open: on a client.
func test_start_acts_as_it_goes_down_where_no_combo_can_open() -> void:
	_button(JOY_BUTTON_START, true)
	_hud.poll(POLL)
	check(not _hud.get_pause_menu().is_open(), "the host's pad: Start held waits for the combo")
	_button(JOY_BUTTON_START, false)
	_hud.poll(POLL)
	check(_hud.get_pause_menu().is_open() and _hud.get_pause_menu().owner_player == 1, "and acts as let go")
	_hud.get_pause_menu().close_menu()
	_polls(2)
	_hud.get_dev_menus().is_host = func() -> bool: return false
	_button(JOY_BUTTON_START, true)
	_hud.poll(POLL)
	check(_hud.get_pause_menu().is_open(), "no host here: Start acts as it goes down")
	_button(JOY_BUTTON_START, false)
	_hud.poll(POLL)
	check(_hud.get_pause_menu().is_open(), "and its let go does not act again")


# --- Navigating with a gamepad (the owner, 2026-12-16) ----------------------------------------------

## Open seat 0's menu by the keyboard's combo.
func _open_menu() -> Control:
	_hud.get_dev_menus().press_key(KEY_F12, true)
	_polls(_hold_polls())
	_hud.get_dev_menus().press_key(KEY_F12, false)
	_polls(1)
	return _menu(0)


## Down the column to `section`, then into its list.
func _enter(menu: Control, section: StringName) -> void:
	while menu.call(&"focused_section") != section:
		menu.call(&"move", Vector2i(0, 1))
	menu.call(&"accept")


func test_lt_and_rt_page_a_long_list_by_a_screen_and_a_fresh_press_goes_round() -> void:
	var menu: Control = _open_menu()
	_enter(menu, ItemKinds.bag_of(ItemKinds.CARD))
	var win: ListWindow = menu.call(&"window")
	check(win.rows() > win.visible(), "the cards are a long list (%d rows, %d shown)" % [win.rows(), win.visible()])
	_focus.jumped.emit(0, 1)
	check_equal(win.focus(), win.visible(), "RT: a screen on")
	_focus.jumped.emit(0, -1)
	check_equal(win.focus(), 0, "LT: a screen back")
	menu.call(&"move", Vector2i(0, -1), false)
	check_equal(win.focus(), 0, "a held repeat stops at the first row")
	menu.call(&"move", Vector2i(0, -1), true)
	check_equal(win.focus(), win.rows() - 1, "a fresh press goes round to the last")
	menu.call(&"move", Vector2i(0, 1), false)
	check_equal(win.focus(), win.rows() - 1, "a held repeat stops at the last row")
	menu.call(&"move", Vector2i(0, 1), true)
	check_equal(win.focus(), 0, "a fresh press goes round to the first")
	check(win.scrolls(), "and the window has a scroll cue")


func test_the_column_wraps_on_a_fresh_press_only() -> void:
	var menu: Control = _open_menu()
	var last: int = (menu.call(&"sections") as Array).size()
	for _i in last:
		menu.call(&"move", Vector2i(0, 1))
	menu.call(&"move", Vector2i(0, 1), false)
	check_equal(menu.call(&"focused_section"), (menu.call(&"sections") as Array)[last - 1], "a held repeat stops at the last section")
	menu.call(&"move", Vector2i(0, 1), true)
	check(menu.call(&"focused_section") == &"", "a fresh press goes round to the tab row")


func test_it_remembers_the_section_and_each_sections_pick_until_the_run_ends() -> void:
	var menu: Control = _open_menu()
	var cards: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	_enter(menu, cards)
	for _i in 5:
		menu.call(&"move", Vector2i(0, 1))
	var card: StringName = (menu.call(&"picked") as Dictionary)["id"]
	menu.call(&"back")
	menu.call(&"move", Vector2i(0, 1))
	menu.call(&"move", Vector2i(0, -1))
	menu.call(&"accept")
	check_equal((menu.call(&"picked") as Dictionary)["id"], card, "moving in the column and back keeps a section's pick")
	_focus.cancel(0)
	_focus.cancel(0)
	check(not menu.is_open(), "closed")
	menu = _open_menu()
	check_equal(menu.call(&"focused_section"), cards, "it opens on the section it was left on")
	menu.call(&"accept")
	check_equal((menu.call(&"picked") as Dictionary)["id"], card, "with the pick kept")
	_focus.cancel(0)
	_focus.cancel(0)
	_bus.run_ended.emit(false)
	_bus.room_entered.emit(&"test_room", 0)
	_hud.poll(POLL)
	menu = _open_menu()
	check_equal(menu.call(&"focused_section"), (menu.call(&"sections") as Array)[0], "the run's end forgets the section")
	menu.call(&"accept")
	check_equal(menu.call(&"window").focus(), 0, "and the pick")


func test_a_diagonal_is_one_step_not_two() -> void:
	# The stepper gives one way a step; in a list, left only backs out and down only moves.
	var menu: Control = _open_menu()
	_enter(menu, ItemKinds.bag_of(ItemKinds.CARD))
	menu.call(&"move", Vector2i(0, 1))
	check(menu.call(&"in_list"), "a step down stays in the list")
	check_equal(menu.call(&"window").focus(), 1, "and moves one row")
	menu.call(&"move", Vector2i(-1, 0))
	check(not menu.call(&"in_list"), "a step left only goes back")
	var section: StringName = menu.call(&"focused_section")
	check_equal(section, ItemKinds.bag_of(ItemKinds.CARD), "to the same section")


func test_the_tools_tab_switches_the_performance_overlay() -> void:
	# The game's HUD makes its own overlay; a test's HUD has none, so this one is the group's first.
	var overlay: Node = root.get_tree().get_first_node_in_group(PerfOverlayScript.GROUP)
	if overlay == null:
		overlay = PerfOverlayScript.new()
		overlay.set(&"view", DevView.new())
		root.add_child(overlay)
		own(overlay)
	var menu: Control = _open_menu()
	menu.call(&"show_tab", Rows.TOOLS)
	menu.call(&"move", Vector2i(0, 1))
	menu.call(&"accept")
	check_equal((menu.call(&"rows") as Array)[0]["tag"], Rows.OFF_TAG, "off to begin with")
	menu.call(&"accept")
	check(overlay.shown, "A switches it on (%s)" % menu.call(&"note_text"))
	check_equal((menu.call(&"rows") as Array)[0]["tag"], Rows.ON_TAG, "its row says so")
	menu.call(&"accept")
	check(not overlay.shown, "and off again")
	menu.call(&"move", Vector2i(0, 1))
	check_equal(menu.call(&"picked")["id"], Rows.MEASURE_TOOL, "the measure's row is under it")
	menu.call(&"accept")
	check(overlay.call(&"is_measuring"), "A measures")
	overlay.call(&"set_shown", false)
	check(_gives.is_empty() and _spawns.is_empty(), "no command to the simulation")


func test_the_tools_tab_switches_the_ticks_in_a_row() -> void:
	var was: bool = TickRow.on
	TickRow.on = true
	var menu: Control = _open_menu()
	menu.call(&"show_tab", Rows.TOOLS)
	menu.call(&"move", Vector2i(0, 1))
	menu.call(&"accept")
	for _i in (menu.call(&"rows") as Array).size():
		if menu.call(&"picked")["id"] == Rows.ROW_TOOL:
			break
		menu.call(&"move", Vector2i(0, 1))
	check_equal([menu.call(&"picked")["id"], menu.call(&"picked")["tag"]], [Rows.ROW_TOOL, Rows.ON_TAG], "on to begin with")
	menu.call(&"accept")
	check(not TickRow.on, "A switches them off")
	check_equal(menu.call(&"picked")["tag"], Rows.OFF_TAG, "its row says so")
	TickRow.on = was


func test_the_tools_tab_lists_the_trial_runs_and_starts_one() -> void:
	var asked: Array = []
	_bus.dev_run_requested.connect(func(player: int, id: StringName) -> void: asked.append([player, id]))
	var menu: Control = _open_menu()
	menu.call(&"show_tab", Rows.TOOLS)
	menu.call(&"move", Vector2i(0, 1))
	menu.call(&"move", Vector2i(0, 1))
	check_equal(menu.call(&"focused_section"), Rows.TRIALS_SECTION, "after the overlays")
	menu.call(&"accept")
	var rows: Array = menu.call(&"rows")
	check(rows.any(func(row: Dictionary) -> bool: return row["id"] == &"shore_trial"), "the beach's trial is listed")
	check(not rows.any(func(row: Dictionary) -> bool: return row["id"] == &"crypt"), "no run that is on no trial")
	# The trials stand in the registry's order: down to the beach's, however many stand before it.
	for _i in rows.size():
		if menu.call(&"picked")["id"] == &"shore_trial":
			break
		menu.call(&"move", Vector2i(0, 1))
	check(String(menu.call(&"action_words")).contains("Start"), "A starts it")
	menu.call(&"accept")
	check_equal(asked, [[0, &"shore_trial"]], "the command is sent")
	check(not menu.call(&"is_open"), "and the menu closes")


# --- The sounds -----------------------------------------------------------------------------------

func _sounds_menu(tried: Array) -> Control:
	_bus.sounds_requested.connect(func(_player: int, _ui: Array[StringName]) -> void:
		_bus.sounds_listed.emit([{"id": &"song", "section": &"new_sounds", "tag": "NEW"}, {"id": &"thud", "section": &"new_sounds", "tag": "MENDED"}, {"id": &"song", "section": &"music", "tag": "NEW"}] as Array[Dictionary]))
	_bus.sound_try_requested.connect(func(_player: int, id: StringName) -> void: tried.append(id))
	_bus.sound_light_requested.connect(func(share: float) -> void: tried.append(share))
	var menu: Control = _open_menu()
	menu.call(&"show_tab", Rows.SOUNDS)
	return menu


func test_the_sounds_tab_lists_and_plays_what_feel_has() -> void:
	var tried: Array = []
	var menu: Control = _sounds_menu(tried)
	check_equal(tried, [1.0], "asked for as the tab opens, every candle lit")
	menu.call(&"move", Vector2i(0, 1))
	check_equal((menu.call(&"rows") as Array).size(), 2, "the new ones first")
	menu.call(&"accept")
	menu.call(&"accept")
	check_equal(tried, [1.0, &"song"], "A plays it")
	_bus.sound_tried.emit(&"song")
	check_equal(menu.call(&"picked")["tag"], Rows.PLAYING_TAG, "its row says it goes on")
	check(String(menu.call(&"action_words")).contains("Stop"), "A stops it")
	menu.call(&"step_candles")
	check_equal(tried.back(), 0.0, "X: after all the candles, none")
	menu.call(&"step_candles")
	check_equal(tried.back(), 0.25, "then a quarter")
	menu.call(&"close_menu")
	check_equal(tried.back(), &"", "closed: it lets go")
	check(_gives.is_empty() and _spawns.is_empty(), "no command to the simulation")


func test_leaving_the_sounds_tab_lets_go() -> void:
	var tried: Array = []
	var menu: Control = _sounds_menu(tried)
	menu.call(&"show_tab", Rows.GIVE)
	check_equal(tried, [1.0, &""], "once")
	menu.call(&"close_menu")
	check_equal(tried.size(), 2, "and not again as it closes")


func test_the_mouse_works_the_menu() -> void:
	var tried: Array = []
	var menu: Control = _sounds_menu(tried)
	menu.call(&"press_mouse", MOUSE_BUTTON_LEFT, (menu.get("_section_rows") as Array[Rect2])[0].get_center())
	check_equal(menu.call(&"focused_section"), &"new_sounds", "a click on a section shows it")
	menu.call(&"point", (menu.call(&"row_rect", 1) as Rect2).get_center())
	check_equal(menu.call(&"picked")["id"], &"thud", "the row pointed at is picked")
	menu.call(&"press_mouse", MOUSE_BUTTON_LEFT, (menu.call(&"row_rect", 0) as Rect2).get_center())
	check_equal(tried.back(), &"song", "a click plays the row under it")
	menu.call(&"press_mouse", MOUSE_BUTTON_WHEEL_DOWN, Vector2.ZERO)
	check_equal(menu.call(&"picked")["id"], &"thud", "the wheel moves the pick")
	var line: Rect2 = menu.call(&"candles_rect")
	menu.call(&"press_mouse", MOUSE_BUTTON_LEFT, line.get_center())
	check_equal(tried.back(), 0.5, "a click on the candles' line lights as many")
	menu.call(&"point", line.end + Vector2(40.0, 30.0))
	check_equal(tried.back(), 1.0, "and a drag goes on")
	menu.set("_drags", false)
	var tabs: Control = menu.get("_tabs")
	menu.call(&"press_mouse", MOUSE_BUTTON_LEFT, tabs.position + (tabs.call(&"tab_rect", Rows.TOOLS) as Rect2).get_center())
	check_equal(menu.call(&"tab"), Rows.TOOLS, "a click on a tab shows it")
	check(not (menu.call(&"rows") as Array).is_empty(), "with its first section open")
	var sounds: Vector2 = tabs.position + (tabs.call(&"tab_rect", Rows.SOUNDS) as Rect2).get_center()
	menu.call(&"press_mouse", MOUSE_BUTTON_LEFT, sounds)
	menu.call(&"press_mouse", MOUSE_BUTTON_LEFT, (menu.get("_section_rows") as Array[Rect2])[1].get_center())
	menu.call(&"press_mouse", MOUSE_BUTTON_LEFT, sounds)
	check_equal(menu.call(&"focused_section"), &"music", "a click on the tab shown changes nothing")
	menu.call(&"press_mouse", MOUSE_BUTTON_LEFT, tabs.position + (tabs.call(&"tab_rect", Rows.TOOLS) as Rect2).get_center())
	menu.call(&"press_mouse", MOUSE_BUTTON_LEFT, sounds)
	check_equal(menu.call(&"focused_section"), &"music", "back on a tab: the section left there")


## Through the window's own input: the keyboard's seat alone, and never a closed menu.
func test_only_the_keyboards_seat_has_the_mouse() -> void:
	var tried: Array = []
	var menu: Control = _sounds_menu(tried)
	menu.call(&"move", Vector2i(0, 1))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = menu.get_global_transform_with_canvas() * (menu.call(&"row_rect", 1) as Rect2).get_center()
	var before: int = tried.size()
	menu.call(&"_unhandled_input", click)
	check_equal(tried.size(), before, "a seat on another device: nothing")
	_input.leave(0)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	_input.handle_event(key)
	var seat: int = _input.player_of(InputManagerScript.KEYBOARD)
	check(seat >= 0, "the keyboard has a seat")
	var theirs: Control = _menu(seat)
	theirs.call(&"move_room", Rect2(0.0, 0.0, 640.0, 360.0))
	check(bool(theirs.call(&"uses_mouse")), "and the mouse")
	theirs.call(&"_unhandled_input", click)
	check(not theirs.call(&"is_open"), "closed: nothing")
	check(theirs.call(&"open_menu"), "opened, at the new sounds as it was left")
	check_equal(theirs.call(&"focused_section"), &"new_sounds", "the section it remembers")
	click.position = theirs.get_global_transform_with_canvas() * (theirs.call(&"row_rect", 1) as Rect2).get_center()
	theirs.call(&"_unhandled_input", click)
	check_equal(str(tried.back()), "thud", "its click plays the row")
	# The same click is the keyboard seat's RT as well, which pages a list.
	theirs.call(&"point", (theirs.call(&"row_rect", 0) as Rect2).get_center())
	var focus: Node = theirs.get("_ui_focus")
	focus.call(&"poll", 0.0)
	_input.handle_event(click)
	click.pressed = false
	_input.handle_event(click)
	focus.call(&"poll", 0.0)
	check_equal((theirs.call(&"window") as RefCounted).call(&"focus"), 0, "the click pages nothing")
	key.keycode = KEY_J
	key.physical_keycode = KEY_J
	_input.handle_event(key)
	focus.call(&"poll", 0.0)
	check_equal((theirs.call(&"window") as RefCounted).call(&"focus"), 1, "its key does")


func test_the_candles_are_one_for_every_seat() -> void:
	var menu: Control = _sounds_menu([])
	_bus.sound_light_requested.emit(0.25)
	check_equal(menu.call(&"candles"), 0.25, "another seat's shows here")
