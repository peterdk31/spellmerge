extends "res://tests/support/screenshot.gd"

func _init() -> void:
	warm_first = false

func take() -> void:
	for letter: String in ["A", "B", "C"]:
		var menu: Control = load("res://hud/menus/main_menu/main_menu.tscn").instantiate()
		var image := Image.load_from_file("/tmp/claude-0/s/972930697463/scratchpad/art/%s_2.png" % letter)
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(image)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.size = Vector2(640, 360)
		menu.add_child(picture)
		menu.move_child(picture, 1)
		root.add_child(menu)
		var lines: Control = menu.get_node("Center/Lines")
		var title: Label = lines.get_node("Title")
		var tagline: Label = lines.get_node("Tagline")
		var hint: Label = menu.find_child("Hint", true, false)
		var version: Label = menu.find_child("Version", true, false)
		for l: Label in [title, tagline, hint, version]:
			lines.remove_child(l)
			l.owner = null
			menu.add_child(l)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			l.custom_minimum_size = Vector2.ZERO
		title.add_theme_font_size_override("font_size", 48)
		title.add_theme_constant_override("shadow_offset_y", 3)
		title.text = "Spell\nmerge"
		title.add_theme_constant_override("line_spacing", -6)
		title.position = Vector2(22, 13)
		tagline.position = Vector2(24, 114)
		hint.position = Vector2(24, 316)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size = Vector2(214, 0)
		version.position = Vector2(24, 4)
		version.modulate.a = 0.7
		var center: Control = menu.get_node("Center")
		center.set_anchors_preset(Control.PRESET_TOP_LEFT)
		center.position = Vector2(24, 137)
		lines.add_theme_constant_override("separation", 3)
		lines.custom_minimum_size = Vector2(190, 0)
		center.size = Vector2(190, 170)
		await settle(20)
		hint.size = Vector2(200, 34)
		await settle(3)
		print(letter, " title ", title.get_rect(), " lines ", lines.get_rect(), " hint ", hint.get_rect())
		await shot("menu_%s" % letter)
		menu.queue_free()
		await settle(5)
