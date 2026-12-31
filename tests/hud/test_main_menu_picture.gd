extends "res://tests/support/suite.gd"
## The main menu's picture (hud/menus/main_menu/README.md): the still shows from the first frame and
## fades into the living picture once it is loaded; a slot chosen lets the staffs fall before
## `hub_requested`, a press hurries it, and with nothing living yet it waits for nothing; the eyes go to
## the button in focus; and the picture covers a window of any shape.

const MenuScene: PackedScene = preload("res://hud/menus/main_menu/main_menu.tscn")
const EventsScript := preload("res://core/events/events.gd")
const BackdropScript := preload("res://hud/menus/main_menu/picture/menu_backdrop.gd")
const PictureScript := preload("res://hud/menus/main_menu/picture/menu_picture.gd")
const StartScreen := preload("res://tests/support/start_screen.gd")
const SLOTS: String = "user://test_main_menu_picture_slot_"
## The most frames waited for the picture to load.
const LOAD_FRAMES: int = 600

var _bus: EventsScript
var _menu: Control
var _backdrop: BackdropScript
var _hubs: Array[int] = []


func before_each() -> void:
	_hubs.clear()
	_bus = own(EventsScript.new()) as EventsScript
	_bus.hub_requested.connect(func(player: int) -> void: _hubs.append(player))
	_menu = null


## The menu, not yet open. Only where a test uses it: one that never opens leaves the parts it adds in its
## `_ready` behind.
func _make() -> void:
	_menu = own(MenuScene.instantiate()) as Control
	_menu.set("events", _bus)
	_menu.set("slots", SaveSlots.new(SLOTS))
	_backdrop = _menu.get_node("%Backdrop") as BackdropScript


func after_each() -> void:
	for slot in SaveSlots.COUNT:
		SaveSlots.new(SLOTS).delete(slot)


func _open(living: bool) -> void:
	if _menu == null:
		_make()
	_backdrop.live_wanted = living
	root.add_child(_menu)
	await process_frame


func _open_living() -> PictureScript:
	await _open(true)
	for i in LOAD_FRAMES:
		if _backdrop.live() != null:
			break
		await process_frame
	check(_backdrop.live() != null, "the living picture is loaded")
	return _backdrop.live() as PictureScript


func _choose_a_slot() -> void:
	(_menu.get_node("%Play") as Button).pressed.emit()
	((_menu.get("picker") as Control).call("cards")[0] as Button).pressed.emit()
	check(StartScreen.start(_menu), "started on the start screen")


func test_the_still_shows_what_the_living_picture_does() -> void:
	check_equal(BackdropScript.STILL_AT, PictureScript.WHOLE, "the still is the whole of the picture")
	check_equal(BackdropScript.FRAME, PictureScript.FRAME, "and both mean the same 16:9 window")


func test_the_still_is_there_at_once_and_fades_into_the_living_picture() -> void:
	await _open(true)
	check(_backdrop.live() == null, "the menu opens without waiting for the living picture")
	var still: TextureRect = _backdrop.get_node(NodePath(_backdrop.get_child(0).name)) as TextureRect
	check(still.visible and still.modulate.a == 1.0, "the still shows")
	for i in LOAD_FRAMES:
		if _backdrop.live() != null:
			break
		await process_frame
	check(still.visible and still.modulate.a > 0.5, "still there as the living one comes")
	_backdrop._process(0.05)
	check(still.modulate.a < 1.0 and still.modulate.a > 0.0, "it fades, no jump")
	for i in 20:
		_backdrop._process(0.05)
	check(not still.visible, "and is gone")


func test_with_nothing_living_a_slot_chosen_waits_for_nothing() -> void:
	await _open(false)
	_choose_a_slot()
	check_equal(_hubs, [0] as Array[int], "hub_requested at once")


func test_a_slot_chosen_lets_them_fall_and_then_asks_for_the_hub_once() -> void:
	var picture: PictureScript = await _open_living()
	_choose_a_slot()
	check(_hubs.is_empty() and _backdrop.is_falling(), "they fall first")
	picture.step(PictureScript.DROP_TIME * 0.5)
	check(_hubs.is_empty(), "half way: not yet")
	picture.step(PictureScript.DROP_TIME)
	check_equal(_hubs, [0] as Array[int], "down: the hub")
	check_equal(picture.modulate, Color.BLACK, "in the dark")
	check(not _backdrop.is_falling(), "and a press is the game's again, while the hub loads")
	_backdrop.drop()
	check_equal(_hubs.size(), 1, "never asked for twice")


## The wall's shader writes COLOR itself, and so did not go dark with the picture.
func test_the_shaders_of_the_picture_keep_the_nodes_own_colour() -> void:
	check((PictureScript.WALL as Shader).code.contains("colour * COLOR.rgb"), "the wall goes dark with the picture")
	check((PictureScript.PartsScript.SHADER as Shader).code.contains("own * tint"), "the parts are tinted, their texture once")


func test_with_no_hub_the_menu_comes_back() -> void:
	await _open(false)
	_choose_a_slot()
	var lines: Control = _menu.get_node("%Lines") as Control
	check(not lines.visible and not (_menu.get_node("%Version") as Label).visible, "gone while the hub is on its way")
	_menu.call("_come_back")
	check((_menu.get_node("%Version") as Label).visible, "the build line too")
	check(lines.visible and (_menu.get_node("%Play") as Button).has_focus(), "no hub came: something to press")


func test_with_flashes_off_the_spells_light_is_steady() -> void:
	var settings := SettingsFile.new()
	var was: Variant = settings.get_setting(&"screen_flash", true)
	settings.set_setting(&"screen_flash", false)
	var picture: PictureScript = await _open_living()
	settings.set_setting(&"screen_flash", was)
	check_equal(picture.wall_material().get_shader_parameter(&"flickers"), 0.0, "the setting reaches the light")


func test_the_four_staffs_keep_clear_of_the_menu_and_of_each_other() -> void:
	var picture: PictureScript = own(PictureScript.new()) as PictureScript
	root.add_child(picture)
	picture.set_process(false)
	var worst: String = ""
	for i in 240:
		picture.step(0.25)
		var outlines: Array[PackedVector2Array] = picture.staff_outlines()
		for a in outlines.size():
			for corner: Vector2 in outlines[a]:
				if corner.x < PictureScript.MENU_STRIP and corner.y < PictureScript.WHOLE.end.y:
					worst = "staff %d at %s, in the menu's strip" % [a, corner]
			for b in a:
				if not Geometry2D.intersect_polygons(outlines[a], outlines[b]).is_empty():
					worst = "staffs %d and %d touch after %.1f s" % [b, a, i * 0.25]
	check_equal(worst, "", "a minute of falling")


func test_a_menu_closed_while_its_picture_loads_leaves_it_to_the_next() -> void:
	await _open(true)
	await process_frame
	root.remove_child(_menu)
	before_each()
	await _open_living()


func test_a_press_hurries_the_fall() -> void:
	var picture: PictureScript = await _open_living()
	_choose_a_slot()
	var press := InputEventKey.new()
	press.pressed = true
	press.keycode = KEY_ENTER
	_menu._input(press)
	picture.step(PictureScript.DROP_TIME / PictureScript.HURRY)
	check_equal(_hubs, [0] as Array[int], "over in an eighth of the time")


func test_the_eyes_go_to_the_button_in_focus_and_back() -> void:
	var picture: PictureScript = await _open_living()
	var benchmark: Button = _menu.get_node("%Benchmark") as Button
	benchmark.grab_focus()
	var to: Vector2 = benchmark.get_global_rect().get_center()
	check((picture.get_global_transform() * picture.looks_at()).distance_to(to) < 1.0, "they look at the button")
	picture.step(PictureScript.GLANCE + 0.1)
	check_equal(picture.looks_at(), Vector2.INF, "and at the fall again after a moment")


func test_the_picture_covers_a_window_of_any_shape() -> void:
	var was: Vector2i = root.content_scale_size
	var aspect: Window.ContentScaleAspect = root.content_scale_aspect
	# The shapes are given here, not by the window service.
	_make()
	_menu.set("display", own(DisplaySpy.new()))
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	var picture: PictureScript = await _open_living()
	for shape: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 960), Vector2i(1680, 720), Vector2i(2560, 720), Vector2i(1366, 768)]:
		root.content_scale_size = shape
		await process_frame
		var shown: Rect2 = Rect2(Vector2.ZERO, root.get_visible_rect().size)
		check_equal(shown.size, Vector2(shape), "the window shows this shape")
		var covered: Rect2 = picture.get_global_transform() * picture.covered()
		check(covered.grow(0.5).encloses(shown), "%s: the wall reaches %s of %s" % [shape, covered, shown])
		var logo: Rect2 = (_menu.get_node("%Logo") as Control).get_global_rect()
		check(shown.encloses(logo) and logo.position.x < 60.0, "%s: the name at the window's left edge" % shape)
	root.content_scale_size = was
	root.content_scale_aspect = aspect


func test_a_benchmark_started_from_the_menu_gets_the_games_own_picture() -> void:
	var display := DisplaySpy.new()
	own(display)
	_make()
	_menu.set("display", display)
	_menu.set("runner_factory", func() -> Node: return own(Node.new()) as Node)
	await _open(false)
	check_equal(display.fills, [true] as Array[bool], "the menu fills the window")
	(_menu.get_node("%Benchmark") as Button).pressed.emit()
	check_equal(display.fills, [true, false] as Array[bool], "the benchmark does not")


class DisplaySpy extends Node:
	signal fullscreen_changed(on: bool)
	var fills: Array[bool] = []

	func fill_window(on: bool) -> void:
		fills.append(on)

	func is_fullscreen() -> bool:
		return false
