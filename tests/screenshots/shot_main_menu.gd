extends "res://tests/support/screenshot.gd"
## The main menu over its picture (hud/menus/main_menu/README.md): as it rests, `main_menu`; the save
## picker and the online box at its left, `main_menu_picker`, `main_menu_online`; a strip of it moving, the
## eyes going to the button in focus, and of the drop into the dark after a slot is chosen,
## `main_menu_strip`; and windows of other shapes, `main_menu_4x3`, `main_menu_21x9`, `main_menu_phone`.

const MenuScene: PackedScene = preload("res://hud/menus/main_menu/main_menu.tscn")
const BackdropScript := preload("res://hud/menus/main_menu/picture/menu_backdrop.gd")
const StartScreen := preload("res://tests/support/start_screen.gd")
const PictureScript := preload("res://hud/menus/main_menu/picture/menu_picture.gd")
const SLOTS: String = "user://shot_main_menu_slot_"
## Other windows' pictures, as `Display.filled_size` and the engine make them: 4:3, 21:9 and a phone.
const SHAPES: Dictionary[String, Vector2i] = {"4x3": Vector2i(1280, 960), "21x9": Vector2i(1720, 720), "phone": Vector2i(1560, 720)}
## The strip: pictures across, a picture's size, the seconds between them at rest and in the drop.
const ACROSS: int = 4
const SMALL: Vector2i = Vector2i(480, 270)
const REST_STEP: float = 0.7
const DROP_STEP: float = 0.15
## The most frames the living picture may take to load.
const LOAD_FRAMES: int = 1200

var _slots: SaveSlots = SaveSlots.new(SLOTS)


func _init() -> void:
	warm_first = false


func take() -> void:
	_slots.delete(0)
	var menu: Control = await _open(root)
	if menu == null:
		return
	await shot("main_menu")
	(menu.get_node("%Play") as Button).pressed.emit()
	await settle(6)
	await shot("main_menu_picker")
	menu.get("picker").call("_on_back_pressed")
	(menu.get_node("%Join") as Button).pressed.emit()
	await settle(6)
	await shot("main_menu_online")
	(menu.get_node("%Cancel") as Button).pressed.emit()
	(menu.get_node("%Play") as Button).grab_focus()
	await _strip(menu)
	menu.queue_free()
	for shape: String in SHAPES:
		await _shape(shape)


## The menu in `into`, its living picture there and the still faded.
func _open(into: Viewport) -> Control:
	var menu: Control = MenuScene.instantiate() as Control
	menu.set("events", EventBus.new())
	menu.set("slots", _slots)
	into.add_child(menu)
	var backdrop: BackdropScript = menu.get_node("%Backdrop") as BackdropScript
	for i in LOAD_FRAMES:
		if backdrop.live() != null:
			await settle(30)
			return menu
		await process_frame
	fail("the menu's living picture did not load")
	return null


func _strip(menu: Control) -> void:
	var picture: PictureScript = (menu.get_node("%Backdrop") as BackdropScript).live() as PictureScript
	picture.set_process(false)
	var rows: int = 3
	var strip: Image = Image.create_empty(SMALL.x * ACROSS, SMALL.y * rows, false, Image.FORMAT_RGB8)
	for i in ACROSS * rows:
		if i == 2:
			(menu.get_node("%Host") as Button).grab_focus()
		if i == ACROSS:
			(menu.get_node("%Play") as Button).pressed.emit()
			((menu.get("picker") as Control).call("cards")[0] as Button).pressed.emit()
			if not StartScreen.start(menu):
				fail("the start screen did not start")
				return
		for k in 9:
			picture.step((REST_STEP if i < ACROSS else DROP_STEP) / 9.0)
		await settle(1)
		var image: Image = await grab()
		image.convert(Image.FORMAT_RGB8)
		image.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_LANCZOS)
		strip.blit_rect(image, Rect2i(Vector2i.ZERO, SMALL), Vector2i(i % ACROSS, i / ACROSS) * SMALL)
	strip.save_png("%s/main_menu_strip.png" % SHOTS_DIR)
	print("SHOT: main_menu_strip")


func _shape(shape: String) -> void:
	var view := SubViewport.new()
	view.size = SHAPES[shape]
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	if await _open(view) == null:
		return
	await frame_drawn()
	view.get_texture().get_image().save_png("%s/main_menu_%s.png" % [SHOTS_DIR, shape])
	print("SHOT: main_menu_%s" % shape)
	view.queue_free()
