extends "res://tests/support/screenshot.gd"
## The main menu's still (art/menu/still.png; hud/menus/main_menu/README.md): the living picture's first
## moment, all of it (1680 x 960), at half its size with hard pixels. After a change of the picture run this
## and copy `main_menu_still` over art/menu/still.png.

const PictureScript := preload("res://hud/menus/main_menu/picture/menu_picture.gd")


func _init() -> void:
	warm_first = false


func take() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(PictureScript.WHOLE.size)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var picture: PictureScript = PictureScript.new()
	picture.position = -PictureScript.WHOLE.position
	view.add_child(picture)
	picture.set_process(false)
	await settle(3)
	await frame_drawn()
	var image: Image = view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.resize(view.size.x / 2, view.size.y / 2, Image.INTERPOLATE_NEAREST)
	image.save_png("%s/main_menu_still.png" % SHOTS_DIR)
	print("SHOT: main_menu_still (%dx%d)" % [image.get_width(), image.get_height()])
	view.queue_free()
