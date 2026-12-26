extends "res://tests/support/suite.gd"
## The licences page (`hud/menus/licences/`): it holds Godot's licence in full, every library in the engine with its
## owners, and the text of every licence those name; the main menu opens it and gets its buttons back; a push rolls it,
## a jump goes to the next section, and no letter of it is missing from its face.

const MenuScene: PackedScene = preload("res://hud/menus/main_menu/main_menu.tscn")
const EventsScript := preload("res://core/events/events.gd")
const PageScript := preload("res://hud/menus/licences/licences_page.gd")
const TextsScript := preload("res://hud/menus/licences/licence_texts.gd")
const DT: float = 1.0 / 60.0


func _page() -> PageScript:
	var page: PageScript = PageScript.new()
	page.size = Vector2(640.0, 360.0)
	root.add_child(own(page))
	page.open()
	for i in 60:
		if page.is_laid_out():
			break
		await process_frame
	await process_frame
	page.set_process(false)
	return page


func test_it_says_all_the_engine_asks() -> void:
	var sections: Array[PackedStringArray] = TextsScript.sections()
	check(sections[1][1].contains(Engine.get_license_text().strip_edges()), "Godot's licence, whole")
	var named: String = sections[2][1]
	for library: Dictionary in Engine.get_copyright_info():
		check(named.contains(String(library["name"])), "names %s" % library["name"])
		for part: Dictionary in library["parts"]:
			for owner: String in part["copyright"]:
				check(named.contains(owner), "and its owner %s" % owner)
	check_equal(sections.size(), 3 + Engine.get_license_info().size(), "every licence's text")


func test_no_letter_is_missing() -> void:
	var page: PageScript = await _page()
	for body: Node in page._sheet.get_children():
		var label: Label = body as Label
		var face: Font = label.get_theme_font(&"font")
		for letter in label.text:
			if letter.unicode_at(0) > 32 and not face.has_char(letter.unicode_at(0)):
				check(false, "no %s in the face" % letter)
				return
	check(true, "every letter is drawn")


func test_a_push_rolls_it_and_a_jump_goes_to_the_next_section() -> void:
	var page: PageScript = await _page()
	for i in 60:
		page.roll(1.0, DT)
	check(page._scroll.scroll_vertical > 200, "a held push rolls it down")
	for i in 120:
		page.roll(-1.0, DT)
	check_equal(page._scroll.scroll_vertical, 0, "and up, to its top")
	for i in 60:
		page.roll(0.0, DT)
	page.jump(1)
	page.jump(1)
	for i in 120:
		page.roll(0.0, DT)
	check_equal(page._scroll.scroll_vertical, roundi(page._titles[2].position.y), "two jumps: the third section")
	page.jump(-1)
	for i in 120:
		page.roll(0.0, DT)
	check_equal(page._scroll.scroll_vertical, roundi(page._titles[1].position.y), "and one back")
	for i in 40:
		page.jump(1)
	for i in 120:
		page.roll(0.0, DT)
	check_equal(page._scroll.scroll_vertical, roundi(page._end()), "the last ones end at the end")
	page._scroll.scroll_vertical = 100
	page.roll(0.0, DT)
	check_equal(page._scroll.scroll_vertical, 100, "the wheel's place is kept")


func test_the_menu_opens_it_and_has_its_buttons_back() -> void:
	var menu: Control = MenuScene.instantiate() as Control
	menu.set("events", own(EventsScript.new()))
	menu.set("display", null)
	root.add_child(own(menu))
	await process_frame
	var button: Button = menu.get_node("%Licences") as Button
	check(menu.get("licences") == null, "not made before it is asked for")
	var press: InputEventJoypadButton = InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	(menu.call("pad") as Node)._source.feed(press)
	button.pressed.emit()
	var page: PageScript = menu.get("licences") as PageScript
	check(page.is_open() and page.has_focus(), "open, with the focus")
	check(page.pad().is_pad(), "it knows a gamepad opened it")
	check(not (menu.get_node("%Lines") as Control).visible and not button.visible, "the menu's buttons make room")
	var back: InputEventAction = InputEventAction.new()
	back.action = &"ui_cancel"
	back.pressed = true
	page._unhandled_input(back)
	check(not page.is_open(), "B closes it")
	check((menu.get_node("%Lines") as Control).visible and button.has_focus(), "the buttons are back, the focus where it was")
	for i in 60:
		await process_frame
	check(not page.visible, "and it has faded away")
