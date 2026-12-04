extends "res://tests/support/suite.gd"
## The run starter's prompts (hud/panels/stone_prompts.gd; the owner's playtest of 2026-12-04): while
## the hub's stone is lit each joined seat with no menu open is shown "<glyph> to begin" over the
## stone, the `take` glyph of its own device (F on the keyboard, A on a pad), in the item hint's look;
## it fades in and out (Smooth), stacks for several seats and never shows unlit or under a menu.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const StonePromptsScript := preload("res://hud/panels/stone_prompts.gd")
const ItemHintScript := preload("res://hud/widgets/item_hint.gd")

const DT: float = 1.0 / 60.0
const STONE_AT: Vector2 = Vector2(200, 150)
const NO_MENUS: Array[bool] = [false, false, false, false]

var _bus: EventsScript
var _input: InputManagerScript
var _prompts: StonePromptsScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.joy_name_provider = func(_device: int) -> String: return "Xbox One Controller"
	_prompts = StonePromptsScript.new()
	root.add_child(_prompts)
	own(_prompts)
	_prompts.bind(_bus, _input)


## Seat 0 on the keyboard and seat 1 on an Xbox pad; the stone placed and lit.
func _lit_for_two() -> void:
	_input.join(InputManagerScript.KEYBOARD)
	_input.join(0)
	_bus.start_stone_placed.emit(true, STONE_AT)
	_bus.start_stone_changed.emit(2, 2, true)


func _frames(count: int, menus: Array[bool] = NO_MENUS) -> void:
	for i in count:
		_prompts.step(DT, menus, Transform2D.IDENTITY)


func _glyph_label(player: int) -> String:
	var glyph: Node = _prompts.prompt_of(player).get_node(^"Glyph")
	return String(glyph.call("current_glyph")["label"])


func test_it_says_to_begin_with_the_take_glyph_of_each_seats_device() -> void:
	_lit_for_two()
	_frames(30)
	for player in 2:
		var prompt: ItemHintScript = _prompts.prompt_of(player)
		check(prompt.visible, "seat %d's prompt shows" % player)
		check_equal(prompt.title(), "to begin", "seat %d: the words after the glyph" % player)
		check_equal(String(prompt.get_node(^"Glyph").call("action")), "take", "seat %d: the pickup key's glyph" % player)
	check_equal(_glyph_label(0), "F", "the keyboard seat: F")
	check_equal(_glyph_label(1), "A", "the pad seat: A")
	check(not _prompts.prompt_of(2).visible and not _prompts.prompt_of(3).visible, "no prompt for a seat not joined")


func test_it_fades_in_and_out_never_pops() -> void:
	_lit_for_two()
	_frames(1)
	var first: float = _prompts.shown_of(0)
	check(first > 0.0 and first < 1.0, "a frame in, partly shown: %f" % first)
	check(_prompts.prompt_of(0).visible and _prompts.prompt_of(0).modulate.a < 1.0, "drawn faint")
	_frames(30)
	check_equal(_prompts.shown_of(0), 1.0, "then fully")
	_bus.start_stone_changed.emit(1, 2, false)
	_frames(1)
	var going: float = _prompts.shown_of(0)
	check(going > 0.0 and going < 1.0 and _prompts.prompt_of(0).visible, "the stone out: fading, still drawn: %f" % going)
	_frames(30)
	check(not _prompts.prompt_of(0).visible, "then gone")


func test_none_while_the_stone_is_out() -> void:
	_input.join(InputManagerScript.KEYBOARD)
	_bus.start_stone_placed.emit(true, STONE_AT)
	_bus.start_stone_changed.emit(0, 1, false)
	_frames(30)
	check(not _prompts.prompt_of(0).visible, "not lit: no prompt")


func test_none_for_a_seat_with_a_menu_open() -> void:
	_lit_for_two()
	_frames(30, [true, false, false, false])
	check(not _prompts.prompt_of(0).visible, "seat 0's menu covers its prompt")
	check(_prompts.prompt_of(1).visible, "seat 1's shows")


func test_the_seats_prompts_stack_over_the_stone() -> void:
	_lit_for_two()
	_frames(30)
	var lower: Control = _prompts.prompt_of(0)
	var upper: Control = _prompts.prompt_of(1)
	check(lower.position.y + lower.size.y <= STONE_AT.y, "over the stone")
	check(upper.position.y + upper.size.y <= lower.position.y, "the second seat's above the first's")
	check(absf(lower.position.x + lower.size.x * 0.5 - STONE_AT.x) <= 1.0, "centred on the stone")


func test_none_once_the_hub_is_left() -> void:
	_lit_for_two()
	_frames(30)
	_bus.start_stone_changed.emit(0, 0, false)
	_bus.start_stone_placed.emit(false, Vector2.ZERO)
	_frames(30)
	check(not _prompts.prompt_of(0).visible and not _prompts.prompt_of(1).visible, "left the hub: none")


## The run begun (the party rising, then departing): the prompts go, though the stone stays lit.
func test_none_once_the_party_departs() -> void:
	_lit_for_two()
	_frames(30)
	_bus.party_rising.emit(true)
	_frames(30)
	check(not _prompts.prompt_of(0).visible, "rising: no prompt")
	_bus.party_rising.emit(false)
	_bus.run_departure_changed.emit(true)
	_frames(30)
	check(not _prompts.prompt_of(0).visible, "departing: no prompt")


## Split, each seat in its own view (both showing the stone the same): neither prompt stacks on the
## other's, which is in another view.
func test_split_prompts_stack_only_within_their_view() -> void:
	_lit_for_two()
	var views := ScreenViews.new()
	views.count = 2
	views.screen = Vector2(640, 360)
	var cell: Array[Vector2] = [Vector2(0, 0), Vector2(640, 0), Vector2(640, 360), Vector2(0, 360)]
	for view in 2:
		views.seats[view] = 1 << view
		views.to_screen[view] = Transform2D.IDENTITY
		views.cell_counts[view] = cell.size()
		for i in cell.size():
			views.cell_points[view * ScreenViews.CORNERS_MOST + i] = cell[i]
	for i in 30:
		_prompts.step(DT, NO_MENUS, Transform2D.IDENTITY, views)
	check(_prompts.prompt_of(0).visible and _prompts.prompt_of(1).visible, "both shown")
	check_equal(_prompts.prompt_of(1).position.y, _prompts.prompt_of(0).position.y, "each at the stone in its own view, unstacked")
