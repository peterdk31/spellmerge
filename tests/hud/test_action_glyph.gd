extends "res://tests/support/suite.gd"
## Tests for the glyph widget (hud/widgets/action_glyph.gd): the button of an
## action is drawn for the controller the player holds, and it changes live when that changes.
const InputManagerScript := preload("res://core/input/input_manager.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

var _pad_names: Dictionary = {0: "Xbox One Controller", 1: "PS5 Controller"}
var _input: InputManagerScript


func before_each() -> void:
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.joy_name_provider = func(device: int) -> String: return String(_pad_names.get(device, ""))


func _glyph(player: int, action: StringName) -> ActionGlyphScript:
	var glyph: ActionGlyphScript = own(ActionGlyphScript.new()) as ActionGlyphScript
	glyph.bind(_input)
	root.add_child(glyph)
	glyph.show_action(player, action)
	return glyph


func _label(glyph: ActionGlyphScript) -> String:
	return glyph.current_glyph()["label"]


func test_it_shows_the_button_of_the_pad_in_the_players_hands() -> void:
	_input.join(0)
	_input.join(1)
	check_equal(_label(_glyph(0, &"alternate")), "X", "player 1 on an Xbox pad")
	check_equal(_label(_glyph(1, &"alternate")), "square", "player 2 on a PlayStation pad")


func test_it_changes_when_the_player_changes_controller() -> void:
	_input.join(0)
	var glyph: ActionGlyphScript = _glyph(0, &"accept")
	check_equal(_label(glyph), "A", "the Xbox pad")
	_input.leave(0)
	_input.join(InputManagerScript.KEYBOARD)
	check_equal(_label(glyph), "Enter", "the keyboard, without anyone asking the widget to look again")
	_input.leave(0)
	_input.join(1)
	check_equal(_label(glyph), "cross", "the PlayStation pad")


func test_cast_turns_into_the_mouse_and_back() -> void:
	_input.join(InputManagerScript.KEYBOARD)
	var glyph: ActionGlyphScript = _glyph(0, &"staff_2")
	check_equal(_label(glyph), "J", "keys first")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_input.handle_event(click)
	check_equal(int(glyph.current_glyph()["shape"]), int(GlyphsScript.Shape.MOUSE), "a click shows the mouse")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	key.pressed = true
	_input.handle_event(key)
	check_equal(_label(glyph), "J", "the cast key shows the key again")


func test_a_change_for_one_player_leaves_the_other_glyphs_alone() -> void:
	_input.join(0)
	_input.join(1)
	var first: ActionGlyphScript = _glyph(0, &"staff_2")
	var second: ActionGlyphScript = _glyph(1, &"staff_2")
	_input.leave(0)
	_input.join(InputManagerScript.KEYBOARD)
	check_equal(_label(first), "J", "player 1's slot now holds the keyboard")
	check_equal(_label(second), "R2", "player 2 is still on the PlayStation pad")


func test_a_glyph_is_wide_enough_for_its_key() -> void:
	_input.join(InputManagerScript.KEYBOARD)
	var space: ActionGlyphScript = _glyph(0, &"staff_1")
	var letter: ActionGlyphScript = _glyph(0, &"staff_2")
	check(space.custom_minimum_size.x > letter.custom_minimum_size.x, "the Space key is wider than J")


## ART4 part 3: every glyph is pixel art at the art's detail, its body as big as the glyph (in art
## pixels, half a layout pixel), its Outline round it with the corners cut, on whole art pixels.
func test_every_glyph_is_drawn_at_the_arts_detail_in_its_outline() -> void:
	_input.join(0)
	_input.join(1)
	var actions: Array[StringName] = [&"accept", &"back", &"alternate", &"staff_1", &"staff_2", &"staff_3", &"staff_4", &"pause", &"inventory", &"quick_up", &"quick_left"]
	var shapes: Dictionary = {}
	for player in 2:
		for action in actions:
			var glyph: ActionGlyphScript = _glyph(player, action)
			var body: PixelShape = glyph.body()
			var name: String = "%s for player %d" % [action, player + 1]
			check(body != null, "%s has a body" % name)
			if body == null:
				continue
			shapes[int(glyph.current_glyph()["shape"])] = true
			check_equal([body.width, body.height], [roundi(glyph.custom_minimum_size.x * 2.0), roundi(ActionGlyphScript.GLYPH_HEIGHT * 2.0)], "%s fills its glyph in art pixels" % name)
			check_equal(body.tone_at(0, 0), -1, "%s has its corner cut" % name)
			check_equal(body.tone_at(body.width / 2, 0), PixelShape.OUTLINE, "%s has its Outline along its top" % name)
	check(shapes.size() >= 4, "round buttons, symbols, shoulders and triggers among them (%d shapes)" % shapes.size())


func test_a_cap_is_cut_by_steps_at_its_corners() -> void:
	var rows: PackedStringArray = ActionGlyphScript.cap_rows(10, 8, 3, 1)
	check_equal(rows[0], "...####...", "the top row cut three in")
	check_equal(rows[2], ".########.", "a step a row")
	check_equal(rows[3], "##########", "then whole")
	check_equal(rows[7], ".########.", "the bottom cut one in")


## Notes the art pixels a drawing sets (two a layout pixel).
class GlyphPixels extends RefCounted:
	var lit: Dictionary = {}

	func draw_rect(rect: Rect2, _color: Color) -> void:
		var art := Rect2i(Vector2i((rect.position * 2.0).round()), Vector2i((rect.size * 2.0).round()))
		for y in range(art.position.y, art.end.y):
			for x in range(art.position.x, art.end.x):
				lit[Vector2i(x, y)] = true


func _arrow(label: String, side: int) -> Dictionary:
	var pixels := GlyphPixels.new()
	ActionGlyphScript.draw_dpad_arrows(pixels, label, side)
	return pixels.lit


## The d-pad's arrows: each arm's is the up arm's turned about the cross's middle, inside its arm.
func test_each_dpad_arm_lights_the_up_arms_arrow_turned() -> void:
	var side: int = roundi(ActionGlyphScript.GLYPH_HEIGHT * 2.0) - 2
	var up: Dictionary = _arrow("up", side)
	check(up.size() >= 6, "the up arrow is drawn (%d art pixels)" % up.size())
	var from: int = (side - ActionGlyphScript.DPAD_ARM) / 2
	for pixel: Vector2i in up:
		check(pixel.x - 1 >= from and pixel.x - 1 < from + ActionGlyphScript.DPAD_ARM and pixel.y - 1 < from, "up's arrow inside the up arm (%s)" % pixel)
	# Turning a pixel of the cross (inside its Outline) a quarter clockwise about its middle.
	var turned: Dictionary = up
	for label: String in ["right", "down", "left"]:
		var next: Dictionary = {}
		for pixel: Vector2i in turned:
			var x: int = pixel.x - 1
			var y: int = pixel.y - 1
			next[Vector2i(side - 1 - y + 1, x + 1)] = true
		turned = next
		var drawn: Dictionary = _arrow(label, side)
		check_equal(drawn.keys().size(), turned.keys().size(), "%s: as many pixels as up's" % label)
		var same: bool = true
		for pixel: Vector2i in turned:
			same = same and drawn.has(pixel)
		check(same, "%s's arrow is up's turned" % label)
	check_equal(_arrow("all", side).size(), up.size() * 4, "all four for the whole d-pad")


## Regression (#972): a glyph's body is baked once for its shape and size and shared by every glyph
## alike (it is never changed once baked), so the HUD's start, which makes some hundred glyphs, bakes
## none twice; a glyph of another shape, or the same glyph after its kind changes, has its own.
func test_glyphs_alike_share_one_baked_body() -> void:
	_input.join(0)
	var first: ActionGlyphScript = _glyph(0, &"accept")
	var second: ActionGlyphScript = _glyph(0, &"accept")
	check(first.body() != null and first.body() == second.body(), "two A buttons share one body")
	var key: ActionGlyphScript = _glyph(1, &"accept")
	check(key.body() != null and key.body() != first.body(), "a key cap has its own")
	_input.leave(0)
	check(first.body() == key.body(), "the glyph whose pad went shows the key cap's body")


## Notes the colour of every art pixel a drawing sets (two a layout pixel).
class ColorPixels extends RefCounted:
	var colors: Dictionary = {}

	func draw_rect(rect: Rect2, color: Color) -> void:
		var art := Rect2i(Vector2i((rect.position * 2.0).round()), Vector2i((rect.size * 2.0).round()))
		for y in range(art.position.y, art.end.y):
			for x in range(art.position.x, art.end.x):
				colors[Vector2i(x, y)] = color


## Flat chips (the owner's choice of 2026-12-07): a face button a flat disc in its colour, a
## PlayStation button a flat disc in the chip's fill, and every other one (keys, bumpers, triggers,
## the d-pad) the chip's flat fill with its inner top edge lit (`HudArt.chip`'s colours), its foot
## no darker than its middle.
func test_every_glyph_is_a_flat_chip() -> void:
	_input.join(0)
	_input.join(1)
	_input.join(InputManagerScript.KEYBOARD)
	var actions: Array[StringName] = [&"accept", &"back", &"staff_1", &"staff_2", &"staff_4", &"page_prev", &"pause", &"quick_up", &"dpad"]
	for player in 3:
		for action in actions:
			var glyph: ActionGlyphScript = _glyph(player, action)
			var body: PixelShape = glyph.body()
			var name: String = "%s for player %d" % [action, player + 1]
			var pen := ColorPixels.new()
			body.draw_at(pen, Vector2.ZERO, glyph._tones)
			var middle: Color = pen.colors.get(Vector2i(body.width / 2, body.height / 2), Color.TRANSPARENT)
			var foot: Color = pen.colors.get(Vector2i(body.width / 2, body.height - 2), Color.TRANSPARENT)
			check_equal(foot.to_rgba32(), middle.to_rgba32(), "%s: its foot as its middle, flat" % name)
			if int(glyph.current_glyph()["shape"]) == GlyphsScript.Shape.FACE:
				check_equal(middle.to_rgba32(), (glyph.current_glyph()["color"] as Color).to_rgba32(), "%s: a disc in its colour" % name)
				continue
			check_equal(middle.to_rgba32(), HudArt.CHIP_FILL.to_rgba32(), "%s: the chip's fill" % name)
			if int(glyph.current_glyph()["shape"]) == GlyphsScript.Shape.SYMBOL:
				for at: Vector2i in pen.colors:
					check(pen.colors[at] != HudArt.CHIP_EDGE, "%s: a flat disc, no lit edge" % name)
				continue
			if int(glyph.current_glyph()["shape"]) == GlyphsScript.Shape.DPAD:
				continue
			var top: Color = pen.colors.get(Vector2i(body.width / 2, 1), Color.TRANSPARENT)
			check_equal(top.to_rgba32(), HudArt.CHIP_EDGE.to_rgba32(), "%s: its inner top edge lit, one art pixel" % name)
			var under: Color = pen.colors.get(Vector2i(body.width / 2, 2), Color.TRANSPARENT)
			check_equal(under.to_rgba32(), HudArt.CHIP_FILL.to_rgba32(), "%s: and no deeper" % name)



## The slim chip (HUD redesign H4a, the owner's "chips slimmer to match the thin text"): one widget,
## its size a parameter: SLIM_HEIGHT high, its body baked at that height, its word in the thin face's
## label role, wider at the Large text size.
func test_a_slim_chip_is_lower_and_follows_the_text_size() -> void:
	_input.join(0)
	var glyph: ActionGlyphScript = _glyph(0, &"page_next")
	var regular: Vector2 = glyph.custom_minimum_size
	glyph.set_chip_size(ActionGlyphScript.Size.SLIM)
	check_equal(glyph.chip_size(), ActionGlyphScript.Size.SLIM, "slim")
	check_equal(glyph.custom_minimum_size.y, ActionGlyphScript.SLIM_HEIGHT, "as high as a slim chip")
	check(ActionGlyphScript.SLIM_HEIGHT < regular.y, "lower than the regular chip")
	check_equal(glyph.body().height * PixelShape.ART_PIXEL, ActionGlyphScript.SLIM_HEIGHT, "its body baked at that height")
	var normal: float = glyph.custom_minimum_size.x
	UiText.apply(TextSize.LARGE)
	glyph.notification(Control.NOTIFICATION_THEME_CHANGED)
	var large: float = glyph.custom_minimum_size.x
	UiText.apply(TextSize.NORMAL)
	glyph.notification(Control.NOTIFICATION_THEME_CHANGED)
	check(large > normal, "its word wider at Large: %s to %s" % [normal, large])
	var line: float = UiText.font().get_height(UiText.size_for(UiText.Role.LABEL, TextSize.LARGE))
	UiText.apply(TextSize.LARGE)
	var tall_large: float = ActionGlyphScript.slim_height()
	UiText.apply(TextSize.NORMAL)
	check(line <= tall_large - 4.0 * PixelShape.ART_PIXEL, "its word fits inside its Outline at Large: %s in %s" % [line, tall_large])
	glyph.set_chip_size(ActionGlyphScript.Size.REGULAR)
	check_equal(glyph.custom_minimum_size, regular, "back to the regular chip")


## Notes the colour of each rect a drawing sets, in order.
class DrawPen extends RefCounted:
	var colors: Array[Color] = []

	func draw_rect(_rect: Rect2, color: Color) -> void:
		colors.append(color)


## The sticks (the owner, 2026-12-16): a flat disc in the chip's fill, its cap's rim a ring inside in
## the chip's lit edge, its letter; the same size as a face button, told apart from it by its fill and
## rim (a face button is its colour edge to edge), at both chip sizes. The keyboard's right stick is the
## mouse with no button lit.
func test_a_stick_is_a_flat_disc_with_its_caps_rim() -> void:
	_input.join(0)
	_input.join(InputManagerScript.KEYBOARD)
	for size: int in [ActionGlyphScript.Size.REGULAR, ActionGlyphScript.Size.SLIM]:
		for action: StringName in [GlyphsScript.LEFT_STICK, GlyphsScript.RIGHT_STICK]:
			var glyph: ActionGlyphScript = _glyph(0, action)
			glyph.set_chip_size(size)
			var name: String = "%s at size %d" % [action, size]
			check_equal(int(glyph.current_glyph()["shape"]), GlyphsScript.Shape.STICK, "%s is a stick" % name)
			var face: ActionGlyphScript = _glyph(0, &"accept")
			face.set_chip_size(size)
			check_equal(glyph.custom_minimum_size, face.custom_minimum_size, "%s: as big as a face button" % name)
			var body: PixelShape = glyph.body()
			check_equal(body.height * PixelShape.ART_PIXEL, glyph.glyph_height(), "%s: its body as high as the chip" % name)
			var pen := ColorPixels.new()
			body.draw_at(pen, Vector2.ZERO, glyph._tones)
			check_equal((pen.colors.get(Vector2i(body.width / 2, body.height / 2), Color.TRANSPARENT) as Color).to_rgba32(), HudArt.CHIP_FILL.to_rgba32(), "%s: the chip's fill" % name)
			var cap: PixelShape = glyph._symbol
			check(cap != null, "%s has its cap's rim" % name)
			if cap == null:
				continue
			check_equal(cap.width, body.height - 2 - 2 * ActionGlyphScript.STICK_RIM, "%s: its rim inside the body" % name)
			var rim := ColorPixels.new()
			cap.draw_at(rim, Vector2.ZERO, glyph._symbol_tones)
			check(rim.colors.size() > 0, "%s: its rim is drawn" % name)
			var all_edge: bool = true
			for at: Vector2i in rim.colors:
				all_edge = all_edge and (rim.colors[at] as Color).to_rgba32() == HudArt.CHIP_EDGE.to_rgba32()
			check(all_edge, "%s: its rim in the lit edge's colour" % name)
			check(not rim.colors.has(Vector2i(cap.width / 2, cap.height / 2)), "%s: a ring, its middle open for the letter" % name)
	check_equal(_label(_glyph(0, GlyphsScript.LEFT_STICK)), "L", "the left stick's letter")
	check_equal(_label(_glyph(0, GlyphsScript.RIGHT_STICK)), "R", "the right stick's letter")
	var mouse: ActionGlyphScript = _glyph(1, GlyphsScript.RIGHT_STICK)
	check_equal(int(mouse.current_glyph()["shape"]), GlyphsScript.Shape.MOUSE, "the keyboard's right stick is the mouse")
	check_equal(_gold_marks("aim"), 0, "the aiming mouse lights no button")
	check(_gold_marks("LMB") > 0 and _gold_marks("RMB") > 0, "a click lights its button")


## How many of the mouse's marks for `label` are its lit gold.
func _gold_marks(label: String) -> int:
	var pen := DrawPen.new()
	ActionGlyphScript.draw_mouse_marks(pen, label, roundi(ActionGlyphScript.MOUSE_WIDTH * 2.0) - 2, roundi(ActionGlyphScript.GLYPH_HEIGHT * 2.0) - 2)
	return pen.colors.count(ActionGlyphScript.MOUSE_LIT)
