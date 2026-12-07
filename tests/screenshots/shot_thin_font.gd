extends "res://tests/support/screenshot.gd"
## The HUD's thin face (core/display/thin_font.gd, HUD redesign H1; the owner's choice of
## 2026-12-07): each text role (`UiText`: label, body, number, sub-title, title) as a Label of its
## theme variation at "Text size: Normal" (left) and Large (right), today's face (`PixelFont`) at
## the HUD's sizes under them, on the HUD's dark ink: `thin_font`; and a 4x crop of the body and
## number rows, where each one-pixel stroke and half-layout-pixel advance shows: `thin_font_4x`;
## and body text with the theme's outline (2) and the panels' (3, with its shadow) on a light
## ground, where the outline must sit on the fill's pixels: `thin_font_outline_4x`.
## The text size is put back to Normal after.

const INK := Color(0.078, 0.071, 0.122)
const TEXT := Color("#f4f1ea")
const MUTED := Color("#a39fb8")
const SAMPLE: String = "Staff of Embers  Damage 18  +0.1s slower"
const NAMES: Array[String] = ["Label", "Body", "Number", "Sub-title", "Title"]


func take() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var page := Control.new()
	page.size = SCREEN
	layer.add_child(page)
	PictureGrid.fit_layer(layer, page)
	var back := ColorRect.new()
	back.color = INK
	back.size = SCREEN
	page.add_child(back)
	var normal := _column(page, Vector2(8, 8), "Text size: Normal")
	var large := _column(page, Vector2(328, 8), "Text size: Large")
	# Today's face (PixelFont) at the HUD's sizes, under the thin roles.
	var y: float = 236.0
	_old(page, Vector2(8, y - 14), "Today's face (PixelFont)", 8, MUTED)
	for size: int in [8, 10, 12, 14, 16]:
		_old(page, Vector2(8, y), "%d px  %s" % [size, SAMPLE], size, TEXT)
		y += float(size) + 6.0
	var light := ColorRect.new()
	light.color = Color("#d4d0e0")
	light.position = Vector2(328, 236)
	light.size = Vector2(300, 40)
	page.add_child(light)
	for at: int in 2:
		var outlined := Label.new()
		outlined.theme_type_variation = UiText.variation_of(UiText.Role.BODY)
		outlined.position = Vector2(334, 242 + at * 14)
		outlined.text = "Outline %d: %s" % [2 + at, SAMPLE]
		outlined.add_theme_constant_override(&"outline_size", 2 + at)
		outlined.add_theme_color_override(&"font_color", TEXT)
		page.add_child(outlined)
	UiText.apply(TextSize.NORMAL)
	await settle()
	var image: Image = await grab()
	# The Large column: the roles of the project theme at Large (both columns follow the setting, so
	# the left is copied before it changes).
	UiText.apply(TextSize.LARGE)
	await settle()
	var large_image: Image = await grab()
	var by: int = sheet_scale()
	var half := Rect2i(Vector2i(320 * by, 0), Vector2i(320 * by, 230 * by))
	image.blit_rect(large_image, half, half.position)
	save(image, "thin_font")
	save_crop(image, on_screen(Vector2(80, 44)), "thin_font_4x", Vector2i(80, 30))
	save_crop(image, on_screen(Vector2(410, 256) * by), "thin_font_outline_4x", Vector2i(60, 14))
	UiText.apply(TextSize.NORMAL)
	normal.queue_free()
	large.queue_free()
	layer.queue_free()


## A column of the five roles, each a Label of its variation, its name and size above it.
func _column(page: Control, at: Vector2, heading: String) -> Control:
	var box := VBoxContainer.new()
	box.position = at
	box.add_theme_constant_override(&"separation", 2)
	page.add_child(box)
	var head := Label.new()
	head.text = heading
	head.add_theme_font_size_override(&"font_size", 8)
	head.add_theme_color_override(&"font_color", MUTED)
	box.add_child(head)
	for role: int in NAMES.size():
		var note := Label.new()
		note.theme_type_variation = UiText.variation_of(UiText.Role.LABEL)
		note.add_theme_color_override(&"font_color", MUTED)
		note.text = "%s (%s)" % [NAMES[role], UiText.variation_of(role as UiText.Role)]
		note.text = note.text.to_upper()
		box.add_child(note)
		var line := Label.new()
		line.theme_type_variation = UiText.variation_of(role as UiText.Role)
		line.add_theme_color_override(&"font_color", TEXT)
		line.text = SAMPLE.to_upper() if role == UiText.Role.LABEL else SAMPLE
		box.add_child(line)
	return box


func _old(page: Control, at: Vector2, words: String, size: int, color: Color) -> void:
	var label := Label.new()
	label.position = at
	label.text = words
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	page.add_child(label)
