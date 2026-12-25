extends "res://tests/support/suite.gd"
## The large map (the owner, 2026-12-08: "Tap opens a full map"; hud/panels/map_full.gd): a tap of Y
## (M) opens it and a hold is only the peek; open, it captures its seat's input as a menu does (the
## wizard stands still), the d-pad and a flick of the left stick step the pick, A teleports and closes
## it, B, Select, its pause press (opening the pause menu) or a press of Y close it and give the input back; the legend says what the
## buttons do and the A "Teleport" tag unrolls by the pick (hud/panels/map_legend.gd). Through the
## panels, with a real wizard (tests/gameplay/player/wizard_fixture.gd); and MapFull alone for its
## timing.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const MapFullScript := preload("res://hud/panels/map_full.gd")
const MapLegendScript := preload("res://hud/panels/map_legend.gd")
const MapPickerScript := preload("res://hud/panels/map_picker.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_no_save.cfg"
## A poll's real seconds: three polls are past a tap.
const POLL: float = 0.1

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
var _world: WizardFixture
var _wizard: Actor
## Every map_teleport_requested [player, room] and map_full_shown [player, open].
var _teleports: Array = []
var _shown: Array = []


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
	_teleports.clear()
	_shown.clear()
	_bus.map_teleport_requested.connect(func(player: int, room: int) -> void: _teleports.append([player, room]))
	_bus.map_full_shown.connect(func(player: int, open: bool) -> void: _shown.append([player, open]))
	_hud = own((load(HUD_SCENE_PATH) as PackedScene).instantiate()) as HudScript
	_hud.events = _bus
	_hud.settings = SettingsFile.new(NO_SAVE)
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.spells = _world.spells
	root.add_child(_hud)
	_input.add_virtual_device(0)
	_wizard = own(_world.wizard(0, Vector2.ZERO)) as Actor
	_bus.player_joined.emit(0)
	_bus.room_entered.emit(&"test_room", 0)
	# Three rooms: the middle one, one west of it, one north-east of it.
	_bus.teleport_rooms_shown.emit(0, PackedInt32Array([0, 3, 5]), PackedVector2Array([Vector2(500, 500), Vector2(100, 500), Vector2(900, 100)]))


func _tap(action: StringName) -> void:
	_input.send_virtual(0, action, 1.0)
	_input.send_virtual(0, action, 0.0)


## A tap of the map's button, polled.
func _open_full() -> void:
	_input.send_virtual(0, &"map", 1.0)
	_hud.poll(POLL)
	_input.send_virtual(0, &"map", 0.0)
	_hud.poll(POLL)


func test_a_tap_opens_the_large_map_and_a_hold_only_peeks() -> void:
	_input.send_virtual(0, &"map", 1.0)
	for _poll in 4:
		_hud.poll(POLL)
	_input.send_virtual(0, &"map", 0.0)
	_hud.poll(POLL)
	check(not _hud.get_map_full().is_open(0), "held past the tap's time: only the peek")
	check(_shown.is_empty(), "nothing told")
	_open_full()
	check(_hud.get_map_full().is_open(0), "a tap opens the large map")
	check_equal(_shown, [[0, true]], "told to the view")
	_tap(&"map")
	_hud.poll(POLL)
	check(not _hud.get_map_full().is_open(0), "a tap of Y on it closes it")
	check_equal(_shown.back(), [0, false], "told")
	_tap(&"map")
	_hud.poll(POLL)
	check(_hud.get_map_full().is_open(0), "a tap within one poll still opens it")


## Regression (2026-12-23): prompts stood over an open map. Here an item's hint under the peek, through
## the panels; a teammate's note: test_boss_join_prompts.gd.
func test_an_items_hint_fades_under_a_map() -> void:
	_bus.item_near_changed.emit(0, 3, Vector2(200.0, 200.0), {"kind": &"card", "id": &"bolt", "name": "Bolt"})
	var hint: Control = _hud.get_item_hints().hint_of(0)
	for _i in 30:
		_hud.step_hints(1.0 / 60.0)
	check(hint.visible and hint.modulate.a == 1.0, "shown")
	var over := Rect2i(0, 0, 4000, 4000)
	_bus.map_frame_shown.emit(1, over, true)
	_hud.step_hints(1.0 / 60.0)
	check(hint.modulate.a > 0.0 and hint.modulate.a < 1.0, "it fades")
	for _i in 30:
		_hud.step_hints(1.0 / 60.0)
	check_equal(hint.modulate.a, 0.0, "none over the map")
	check_equal(_hud.get_item_hints().item_of(0), 3, "its A still takes the item")
	_bus.item_near_changed.emit(0, -1, Vector2.ZERO, {})
	_hud.step_hints(1.0 / 60.0)
	_hud.step_hints(1.0 / 60.0)
	_bus.item_near_changed.emit(0, 4, Vector2(200.0, 200.0), {"kind": &"card", "id": &"bolt", "name": "Bolt"})
	_hud.step_hints(1.0 / 60.0)
	check(hint.visible and hint.modulate.a == 0.0, "one that comes under it never flashes")
	_bus.map_frame_shown.emit(1, Rect2i(), false)
	for _i in 30:
		_hud.step_hints(1.0 / 60.0)
	check_equal(hint.modulate.a, 1.0, "back as the map shuts")


func test_the_large_map_holds_the_input_and_gives_it_back() -> void:
	_open_full()
	check(_input.is_captured(0), "its seat's input is captured, as a menu's")
	_input.send_virtual(0, &"move_left", 1.0)
	check_equal(_input.get_move(0), Vector2.ZERO, "its wizard stands still")
	_input.send_virtual(0, &"move_left", 0.0)
	_tap(&"back")
	_hud.poll(POLL)
	check(not _hud.get_map_full().is_open(0), "B closes it")
	check(not _input.is_captured(0), "and gives the input back")
	_hud.poll(POLL)
	check(not _hud.get_radial(0).is_open(), "the B that closed it opens no builder")
	_hud.poll(POLL)
	_open_full()
	_tap(&"pause")
	_hud.poll(POLL)
	check(not _hud.get_map_full().is_open(0), "its pause press closes it")
	check(_hud.get_pause_menu().is_open(), "and opens the pause menu on the same press (the pad routing pass, 2026-12-16)")
	_hud.get_pause_menu().close_menu()
	_hud.poll(POLL)
	_hud.poll(POLL)
	_open_full()
	_tap(&"inventory")
	_hud.poll(POLL)
	check(not _hud.get_map_full().is_open(0), "Select closes it, as Start does")
	check(not _hud.get_equipment(0).is_open(), "and opens no Select menu on that press")
	_hud.poll(POLL)
	_open_full()
	_input.send_virtual(0, &"map", 1.0)
	_hud.poll(POLL)
	check(_hud.get_map_full().is_open(0), "Y pressed on it: still open while held (no peek under it)")
	check(_input.is_captured(0), "still captured")
	_input.send_virtual(0, &"map", 0.0)
	_hud.poll(POLL)
	check(not _hud.get_map_full().is_open(0), "let go: closed")
	check(not _input.is_captured(0), "input back")


func test_the_dpad_and_a_flick_of_the_stick_step_the_pick_and_a_teleports() -> void:
	_open_full()
	_hud.poll(POLL)
	check_equal(_hud.get_map_picker().pick_of(0), 0, "open: the first room picked")
	_tap(&"quick_left")
	_hud.poll(POLL)
	check_equal(_hud.get_map_picker().pick_of(0), 3, "the d-pad's left: the room west")
	_input.send_virtual(0, &"move_right", 1.0)
	_hud.poll(POLL)
	check_equal(_hud.get_map_picker().pick_of(0), 0, "a flick right: back to the middle")
	_hud.poll(POLL)
	_hud.poll(POLL)
	check_equal(_hud.get_map_picker().pick_of(0), 0, "held over: one step a flick")
	_input.send_virtual(0, &"move_right", 0.0)
	_hud.poll(POLL)
	_input.send_virtual(0, &"move_up", 1.0)
	_hud.poll(POLL)
	check_equal(_hud.get_map_picker().pick_of(0), 5, "back to rest, then up: the room north-east")
	_input.send_virtual(0, &"move_up", 0.0)
	_tap(&"take")
	_hud.poll(POLL)
	check_equal(_teleports, [[0, 5]], "A teleports there")
	check(not _hud.get_map_full().is_open(0), "and the map closes")
	check_equal(_hud.get_map_picker().pick_of(0), -1, "no pick left")
	check(not _input.is_captured(0), "input back")


func test_a_on_the_peek_or_in_play_is_never_the_maps() -> void:
	_input.send_virtual(0, &"map", 1.0)
	for _poll in 4:
		_hud.poll(POLL)
	_tap(&"take")
	_hud.poll(POLL)
	check(_teleports.is_empty(), "the peek held: A teleports nowhere")
	_input.send_virtual(0, &"map", 0.0)
	_hud.poll(POLL)
	_tap(&"take")
	_hud.poll(POLL)
	check(_teleports.is_empty(), "the map shut: nor now")


func test_nowhere_to_go_opens_the_map_with_no_pick() -> void:
	_bus.teleport_rooms_shown.emit(0, PackedInt32Array(), PackedVector2Array())
	_open_full()
	check(_hud.get_map_full().is_open(0), "it opens anytime, in a fight too")
	_tap(&"take")
	_hud.poll(POLL)
	check(_teleports.is_empty(), "no pick, no teleport")
	check(_hud.get_map_full().is_open(0), "and A does not close it")
	check_equal(_hud.get_map_picker().pick_of(0), -1, "nothing picked")


func test_it_closes_where_the_inventory_does() -> void:
	_open_full()
	_bus.boss_intro_opened.emit(7, "Boss", "", null, 0, true)
	check(not _hud.get_map_full().is_open(0), "a boss's intro closes it")
	check(not _input.is_captured(0), "input back")
	_hud.poll(POLL)
	_hud.poll(POLL)
	_bus.boss_intro_closed.emit(7)
	_hud.poll(POLL)
	_open_full()
	check(_hud.get_map_full().is_open(0), "opened again")
	_bus.player_stats_changed.emit(0, 0.0, 100.0, 0.0, 0.0)
	check(not _hud.get_map_full().is_open(0), "the wizard down closes it")


func test_no_menu_opens_while_it_is_open_and_none_lets_it_open() -> void:
	_tap(&"inventory")
	_hud.poll(POLL)
	_focus.poll()
	_open_full()
	check(not _hud.get_map_full().is_open(0), "a menu holds the seat: a tap opens no large map")


func test_the_legend_says_what_the_buttons_do_and_the_tag_unrolls_by_the_pick() -> void:
	var legend: MapLegendScript = _hud.get_map_legend()
	_bus.map_frame_shown.emit(0, Rect2i(40, 30, 200, 120), true)
	var stages: Array[int] = []
	for _step in 6:
		legend.step(1.0 / MapLegendScript.FPS, 0, 0, Transform2D.IDENTITY)
		stages.append(legend.stage_of(0))
	check_equal(stages, [1, 2, 3, 4, 4, 4], "the peek: it rises a stage a frame (Smooth)")
	check_equal(legend.says(0), MapLegendScript.Say.PEEK, "saying a tap opens the large map")
	var strip: Control = legend.strip_of(0)
	check_equal(strip.get_rect(), Rect2(40, 150 - MapLegendScript.HEIGHT, 200, MapLegendScript.HEIGHT), "along the inside of the frame's lower edge")
	stages.clear()
	for _step in 10:
		legend.step(1.0 / MapLegendScript.FPS, 1, 1, Transform2D.IDENTITY)
		stages.append(legend.stage_of(0))
	check_equal(stages, [3, 2, 1, 0, 1, 2, 3, 4, 4, 4], "the large map: it sinks and rises with the new words")
	check_equal(legend.says(0), MapLegendScript.Say.PICK, "move and close")
	check_equal(legend.tag_stage_of(0), 0, "no tag before the pick is drawn")
	_bus.map_pick_shown.emit(0, Rect2i(100, 50, 30, 20))
	stages.clear()
	for _step in 5:
		legend.step(1.0 / MapLegendScript.FPS, 1, 1, Transform2D.IDENTITY)
		stages.append(legend.tag_stage_of(0))
	check_equal(stages, [1, 2, 3, 4, 4], "the tag unrolls by stages")
	var tag: Control = legend.tag_of(0)
	check(tag.visible, "shown")
	check(tag.position.y >= 70.0 and tag.position.x < 130.0 and tag.position.x + tag.size.x > 100.0, "under the pick, beside it: %s" % tag.get_rect())
	# A room tall enough takes it inside its foot, covering no room under it (the short bridges,
	# 2026-12-08).
	var tall := Rect2i(100, 20, 60, MapLegendScript.HEIGHT * MapLegendScript.FOOT_ROWS)
	_bus.map_pick_shown.emit(0, tall)
	legend.step(1.0 / MapLegendScript.FPS, 1, 1, Transform2D.IDENTITY)
	check(tag.position.y > tall.get_center().y and tag.position.y + MapLegendScript.HEIGHT <= tall.end.y, "inside the tall pick's foot, under its middle: %s in %s" % [tag.get_rect(), tall])
	_bus.map_pick_shown.emit(0, Rect2i(100, 50, 30, 20))
	legend.step(1.0 / MapLegendScript.FPS, 1, 1, Transform2D.IDENTITY)
	_bus.map_pick_shown.emit(0, Rect2i())
	legend.step(1.0 / MapLegendScript.FPS, 1, 1, Transform2D.IDENTITY)
	check_equal(legend.tag_stage_of(0), 3, "the pick stepping out: the tag rolls up")
	for _step in 8:
		legend.step(1.0 / MapLegendScript.FPS, 1, 0, Transform2D.IDENTITY)
	check_equal(legend.says(0), MapLegendScript.Say.EMPTY, "nowhere to go: the one muted line and close")
	check_equal(legend.tag_stage_of(0), 0, "and no tag")


# --- MapFull alone ------------------------------------------------------------------------------


func test_a_tap_is_a_press_let_go_within_its_time() -> void:
	var full: MapFullScript = MapFullScript.new()
	full.poll(0, true, true, true, 0.0)
	full.poll(0, false, true, true, 0.2)
	full.poll(0, false, false, true, 0.04)
	check(full.is_open(0), "let go within 0.25 s: a tap")
	full.close(0)
	full.poll(0, true, true, true, 0.0)
	full.poll(0, false, true, true, 0.2)
	full.poll(0, false, true, true, 0.1)
	full.poll(0, false, false, true, 0.02)
	check(not full.is_open(0), "let go past it: a hold")
	full.poll(0, true, true, false, 0.0)
	full.poll(0, false, false, true, 0.05)
	check(not full.is_open(0), "pressed while not free: nothing")
	full.poll(0, true, true, true, 0.0)
	full.poll(0, false, false, false, 0.05)
	check(not full.is_open(0), "let go while not free: nothing")
	full.poll(0, true, true, true, 0.0)
	full.spoil(0)
	full.poll(0, false, false, true, 0.05)
	check(not full.is_open(0), "a press spent on an altar's step: nothing")
	full.poll(1, true, false, true, 0.0)
	check(full.is_open(1) and not full.is_open(0), "a seat's own")


## The map steps by its own menu stepper (core/ui_focus/menu_stepper.gd): one rule for every menu, a
## held push repeating, a push held as it opens stepping nothing until let go.
func test_it_steps_by_its_own_menu_stepper() -> void:
	var full: MapFullScript = MapFullScript.new()
	full.input = _input
	check_equal(full.step(0, POLL), Vector2i.ZERO, "shut: no step")
	_input.send_virtual(0, &"move_right", 1.0)
	full.poll(0, true, true, true, 0.0)
	full.poll(0, false, false, true, 0.05)
	check(full.is_open(0), "opened with the stick pushed")
	check_equal(full.step(0, POLL), Vector2i.ZERO, "the push held as it opened steps nothing")
	_input.send_virtual(0, &"move_right", 0.0)
	full.step(0, POLL)
	_input.send_virtual(0, &"move_right", 1.0)
	check_equal(full.step(0, POLL), Vector2i.RIGHT, "a fresh push: a step")
	check_equal(full.step(0, POLL), Vector2i.ZERO, "held: no second at once")
	var repeats: int = 0
	for i in 10:
		if full.step(0, POLL) != Vector2i.ZERO:
			repeats += 1
	check(repeats > 0, "held on: it repeats, as every menu (%d)" % repeats)
	_input.send_virtual(0, &"move_right", 0.0)
	full.close(0)


## Start in the same poll as the teleport's A opens no pause menu: the A was the map's (the review of
## 2026-12-16; the pause menu opens only where the seat may open a menu, `_may_open_menu`).
func test_start_with_a_teleport_opens_no_pause_menu() -> void:
	_open_full()
	_hud.poll(POLL)
	_tap(&"take")
	_tap(&"pause")
	_hud.poll(POLL)
	check(not _hud.get_map_full().is_open(0), "the teleport closes the map")
	check(not _hud.get_pause_menu().is_open(), "and Start in that poll opens nothing")


## Regression (the pad routing pass, 2026-12-16): two d-pad arms pressed in one poll stepped by the last
## arm in the loop, which disagreed with `arm_of`; the stepper reads one way, the dominant.
func test_two_arms_at_once_step_one_way() -> void:
	_open_full()
	_hud.poll(POLL)
	_input.send_virtual(0, &"quick_left", 1.0)
	_input.send_virtual(0, &"quick_up", 1.0)
	_hud.poll(POLL)
	var pick: int = _hud.get_map_picker().pick_of(0)
	check_equal(MapPickerScript.arm_of(Vector2(-1.0, -1.0)), 0, "an even diagonal is up's")
	check_equal(pick, 5, "one step, up's room as `arm_of` reads it (the last arm, left, went west)")
	_input.send_virtual(0, &"quick_left", 0.0)
	_input.send_virtual(0, &"quick_up", 0.0)


func test_the_line_says_why_flow_told_there_is_nowhere_to_go() -> void:
	var legend: MapLegendScript = _hud.get_map_legend()
	_bus.map_frame_shown.emit(0, Rect2i(40, 30, 200, 120), true)
	_bus.teleport_reason_shown.emit(0, &"fight")
	for _step in 6:
		legend.step(1.0 / MapLegendScript.FPS, 1, 0, Transform2D.IDENTITY)
	check_equal(legend.says(0), MapLegendScript.Say.EMPTY, "nowhere to go")
	var words: PackedStringArray = (legend.strip_of(0).get("row") as Object).get("words")
	check_equal(words[0], "No teleport during a fight", "in a fight, as Flow told it")
	_bus.teleport_reason_shown.emit(0, &"down")
	var stages: Array[int] = []
	for _step in 9:
		legend.step(1.0 / MapLegendScript.FPS, 1, 0, Transform2D.IDENTITY)
		stages.append(legend.stage_of(0))
	check_equal(stages, [3, 2, 1, 0, 1, 2, 3, 4, 4], "a new reason: the line sinks and rises with it (Smooth)")
	words = (legend.strip_of(0).get("row") as Object).get("words")
	check_equal(words[0], "No teleport while down", "down")
	_bus.teleport_reason_shown.emit(0, &"")
	for _step in 9:
		legend.step(1.0 / MapLegendScript.FPS, 1, 0, Transform2D.IDENTITY)
	words = (legend.strip_of(0).get("row") as Object).get("words")
	check_equal(words[0], MapLegendScript.EMPTY_WORDS, "no reason (nothing cleared yet): the neutral line")
	_bus.teleport_reason_shown.emit(0, &"doors")
	for _step in 9:
		legend.step(1.0 / MapLegendScript.FPS, 1, 0, Transform2D.IDENTITY)
	words = (legend.strip_of(0).get("row") as Object).get("words")
	check_equal(words[0], "No teleport in the chambers", "a chamber run, where the doors take the party on")


func test_the_peek_hides_its_tap_hint_where_a_tap_does_something_else() -> void:
	var legend: MapLegendScript = _hud.get_map_legend()
	_bus.map_frame_shown.emit(0, Rect2i(40, 30, 200, 120), true)
	for _step in 6:
		legend.step(1.0 / MapLegendScript.FPS, 0, 0, Transform2D.IDENTITY, 1)
	check_equal(legend.stage_of(0), 0, "at an altar on a pad (a tap of Y steps it): no hint")
	check(not legend.strip_of(0).visible, "nothing shown")
	for _step in 6:
		legend.step(1.0 / MapLegendScript.FPS, 0, 0, Transform2D.IDENTITY, 0)
	check_equal(legend.says(0), MapLegendScript.Say.PEEK, "away from it: the hint rises")
	check(not _hud.call("_map_tap_spent", 0), "the keyboard's M is never the altar's R, nor here with no altar")
