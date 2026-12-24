extends "res://tests/support/suite.gd"
## The boss's invitation prompts (hud/panels/boss_join_prompts.gd; open-world OW12, decision 17): a
## seat offered to join a boss fight (`boss_join_offered`) is shown "<glyph> to join the boss" with its
## own device's `take` glyph, a bar under it draining to the seal; it fades in and out (Smooth), never
## shows for a seat not offered, not joined or under a menu, and is wanted (the panels' take sends
## `boss_join_requested`) only while shown.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const MapCoversScript := preload("res://hud/panels/map_covers.gd")
const BossJoinPromptsScript := preload("res://hud/panels/boss_join_prompts.gd")
const ItemHintScript := preload("res://hud/widgets/item_hint.gd")

const DT: float = 1.0 / 60.0
const NO_MENUS: Array[bool] = [false, false, false, false]
const BOSS_ROOM: int = 7

var _bus: EventsScript
var _input: InputManagerScript
var _prompts: BossJoinPromptsScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.joy_name_provider = func(_device: int) -> String: return "Xbox One Controller"
	_prompts = BossJoinPromptsScript.new()
	root.add_child(_prompts)
	own(_prompts)
	_prompts.bind(_bus, _input)
	_input.join(InputManagerScript.KEYBOARD)
	_input.join(0)


func _frames(count: int, menus: Array[bool] = NO_MENUS) -> void:
	for i in count:
		_prompts.step(DT, menus)


func test_an_offered_seat_is_shown_to_join_with_its_take_glyph() -> void:
	_bus.boss_join_offered.emit(1, BOSS_ROOM, 10.0)
	_frames(30)
	var prompt: ItemHintScript = _prompts.prompt_of(1)
	check(prompt.visible, "the offered seat's prompt shows")
	check_equal(prompt.title(), BossJoinPromptsScript.TO_JOIN, "its words")
	check_equal(String(prompt.row().glyph_of(&"take").call("current_glyph")["label"]), "A", "its pad's take glyph")
	check(_prompts.wants(1), "its take joins")
	check(not _prompts.wants(0) and not _prompts.prompt_of(0).visible, "a seat not offered is shown nothing")


func test_it_fades_in_and_out_and_its_bar_drains() -> void:
	_bus.boss_join_offered.emit(0, BOSS_ROOM, 10.0)
	_frames(1)
	var first: float = _prompts.shown_of(0)
	check(first > 0.0 and first < 1.0, "a frame in, partly shown: %f" % first)
	_frames(60)
	check_equal(_prompts.shown_of(0), 1.0, "then fully")
	var bar: float = _prompts.bar_of(0)
	check(bar > 0.8 and bar < 1.0, "a second gone of ten: the bar drained a tenth: %f" % bar)
	_bus.boss_join_offered.emit(0, -1, 0.0)
	_frames(1)
	var going: float = _prompts.shown_of(0)
	check(going > 0.0 and going < 1.0 and _prompts.prompt_of(0).visible, "the offer gone: fading, still drawn: %f" % going)
	check(not _prompts.wants(0), "and no longer taken")
	_frames(30)
	check(not _prompts.prompt_of(0).visible, "then gone")


func test_none_under_a_menu_or_for_a_seat_not_joined() -> void:
	_bus.boss_join_offered.emit(0, BOSS_ROOM, 10.0)
	_bus.boss_join_offered.emit(2, BOSS_ROOM, 10.0)
	var menus: Array[bool] = [true, false, false, false]
	_frames(30, menus)
	check(not _prompts.wants(0) and not _prompts.prompt_of(0).visible, "a seat with a menu open is shown nothing")
	check(not _prompts.wants(2), "a seat not joined neither")


## Regression (the pad routing pass, 2026-12-16): the bar drained on real time while the game stood
## paused, so a paused player came back to a sealed-looking offer.
func test_the_bar_stands_still_while_the_game_is_paused() -> void:
	_bus.boss_join_offered.emit(0, BOSS_ROOM, 10.0)
	_frames(30)
	var before: float = _prompts.bar_of(0)
	for i in 120:
		_prompts.step(DT, NO_MENUS, null, Transform2D.IDENTITY, PackedVector2Array(), true)
	check_equal(_prompts.bar_of(0), before, "two seconds paused: the bar as it was")
	_frames(60)
	check(_prompts.bar_of(0) < before, "unpaused: it drains again")


## Regression (2026-12-23): a seat's "Open reward" stood over a teammate's open large map.
func test_a_note_fades_under_a_teammates_open_map() -> void:
	var covers := MapCoversScript.new()
	covers.bind(_bus)
	_prompts.covers = covers
	var spots := SeatSpots.new()
	spots.at[0] = Vector2(300.0, 200.0)
	spots.drawn |= 1
	var frames := func(count: int) -> void:
		for i in count:
			covers.step(DT, Transform2D.IDENTITY)
			_prompts.step(DT, NO_MENUS, null, Transform2D.IDENTITY, PackedVector2Array(), false, spots)
	_prompts.set_note(0, "Open", "reward")
	frames.call(30)
	var prompt: ItemHintScript = _prompts.prompt_of(0)
	check_equal(prompt.modulate.a, 1.0, "shown over its wizard")
	_bus.map_frame_shown.emit(1, Rect2i(100, 50, 400, 300), true)
	frames.call(2)
	check(prompt.modulate.a > 0.0 and prompt.modulate.a < 1.0, "it fades, never in a jump")
	frames.call(30)
	check_equal(prompt.modulate.a, 0.0, "none over the map")
	_bus.map_frame_shown.emit(1, Rect2i(700, 50, 400, 300), true)
	frames.call(30)
	check_equal(prompt.modulate.a, 1.0, "a map beside it covers nothing")
	_bus.map_frame_shown.emit(1, Rect2i(100, 50, 400, 300), true)
	frames.call(30)
	_bus.map_frame_shown.emit(1, Rect2i(), false)
	frames.call(30)
	check_equal(prompt.modulate.a, 1.0, "back as the map shuts")


## Regression (2026-12-16): A did something lying nowhere in the world (an offer rolled while away, the
## online altar) with no prompt anywhere; the note says it under the seat's panel, the invitation first.
func test_a_note_says_what_a_does_where_nothing_in_the_world_does() -> void:
	_prompts.set_note(0, "Open", "reward")
	_frames(30)
	var prompt: ItemHintScript = _prompts.prompt_of(0)
	check(prompt.visible and _prompts.showing(0) == BossJoinPromptsScript.NOTE, "the note shows")
	check_equal(prompt.row().words(), "Open reward", "with its words")
	check(prompt.row().glyph_of(&"take") != null, "after the take glyph")
	check(not _prompts.wants(0), "a note is never the invitation's A")
	_bus.boss_join_offered.emit(0, BOSS_ROOM, 10.0)
	_frames(1)
	check_equal(_prompts.showing(0), BossJoinPromptsScript.NOTE, "an invitation: the note fades out first (Smooth)")
	check(_prompts.shown_of(0) < 1.0, "fading")
	check(_prompts.wants(0), "the invitation takes A at once")
	_frames(30)
	check_equal(_prompts.showing(0), BossJoinPromptsScript.BOSS_JOIN, "then the invitation shows")
	check_equal(_prompts.shown_of(0), 1.0, "faded in")
	_bus.boss_join_offered.emit(0, -1, 0.0)
	_prompts.set_note(0, "", "")
	_frames(30)
	check(not prompt.visible, "nothing to say: gone (faded)")
	_prompts.set_note(1, "Play", "online")
	_frames(30, [false, true, false, false])
	check(not _prompts.prompt_of(1).visible, "never under a menu")


## A note that comes in at another place, under a teammate's map there, never flashes over the map.
func test_a_note_moving_under_a_map_never_flashes_over_it() -> void:
	var covers := MapCoversScript.new()
	covers.bind(_bus)
	_prompts.covers = covers
	var spots := SeatSpots.new()
	spots.set_spot(0, Vector2(400.0, 300.0), 2.0)
	var over_map: Array[float] = [0.0]
	var map := Rect2(200, 360, 500, 300)
	var frames := func(count: int) -> void:
		for i in count:
			covers.step(DT, Transform2D.IDENTITY)
			_prompts.step(DT, NO_MENUS, null, Transform2D.IDENTITY, PackedVector2Array(), false, spots)
			var hint: ItemHintScript = _prompts.prompt_of(0)
			if hint.get_rect().intersects(map):
				over_map[0] = maxf(over_map[0], hint.modulate.a)
	_bus.map_frame_shown.emit(1, Rect2i(map), true)
	_prompts.set_note(0, "Open", "reward")
	frames.call(30)
	check_equal(_prompts.prompt_of(0).modulate.a, 1.0, "over its wizard, clear of the map")
	# A teammate steps in behind: the note goes under its wizard, where the map is.
	spots.set_spot(1, Vector2(400.0, 230.0), 2.0)
	frames.call(40)
	check(_prompts.prompt_of(0).get_rect().intersects(map), "it stands under the map now")
	check_equal(over_map[0], 0.0, "and was never seen over it")
