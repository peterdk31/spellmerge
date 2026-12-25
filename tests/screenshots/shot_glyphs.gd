extends "res://tests/support/screenshot.gd"
## The button glyphs, flat chips (`glyphs_sheet`; the owner's choice of 2026-12-07), one row per kind
## of controller (keyboard, keyboard with the mouse, Xbox, PlayStation, Switch and a plain gamepad)
## and one column per action (the four staffs, accept, back, alternate, extra, pause, inventory, the
## pages, the d-pad's arms, the whole d-pad, the d-pad as arrows for moving and the two sticks), at 2x.

const InputManagerScript := preload("res://core/input/input_manager.gd")
const ActionGlyphScript := preload("res://hud/widgets/action_glyph.gd")

const ACTIONS: Array[StringName] = [&"staff_1", &"staff_2", &"staff_3", &"staff_4", &"accept", &"back", &"alternate", &"extra", &"pause", &"inventory", &"page_prev", &"page_next", &"quick_up", &"quick_left", &"dpad", &"dpad_move", &"left_stick", &"right_stick"]
const PAD_NAMES: Dictionary = {0: "Xbox One Controller", 1: "PS5 Controller", 2: "Nintendo Switch Pro Controller", 3: "Generic Pad"}
const ROW_HEIGHT: float = 44.0


func take() -> void:
	settle_frames = 10
	var background := ColorRect.new()
	background.color = Color(0.1, 0.11, 0.16)
	background.size = SCREEN
	root.add_child(background)
	var pads := InputManagerScript.new()
	pads.joy_name_provider = func(device: int) -> String: return String(PAD_NAMES.get(device, ""))
	var keys := InputManagerScript.new()
	for device in 4:
		pads.join(device)
	keys.join(InputManagerScript.KEYBOARD)
	var mouse := InputManagerScript.new()
	mouse.join(InputManagerScript.KEYBOARD)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	mouse.handle_event(click)
	var rows: Array = [[keys, 0], [mouse, 0], [pads, 0], [pads, 1], [pads, 2], [pads, 3]]
	for row in rows.size():
		var manager: InputManagerScript = rows[row][0]
		var player: int = rows[row][1]
		var line := Control.new()
		line.position = Vector2(12.0, 8.0 + ROW_HEIGHT * row)
		line.scale = Vector2(2.0, 2.0)
		root.add_child(line)
		var x: float = 0.0
		for action in ACTIONS:
			var glyph: ActionGlyphScript = ActionGlyphScript.new()
			glyph.bind(manager)
			line.add_child(glyph)
			glyph.show_action(player, action)
			glyph.position = Vector2(x, 0.0)
			x += glyph.custom_minimum_size.x + 4.0
	await settle()
	var image: Image = await grab()
	for manager: Node in [pads, keys, mouse]:
		manager.free()
	save(image, "glyphs_sheet")
