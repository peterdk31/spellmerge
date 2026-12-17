extends "res://tests/support/suite.gd"
## The action row (hud/widgets/action_row.gd) and the pad line's glyphs (hud/widgets/pad_line.gd)
## follow the player's device: a row laid out for one device is laid out again when it changes (Space
## and A are not one width), its width easing to the new one (Smooth); the pad line says how to go on
## in glyphs, never a button's name in its words.

const InputManagerScript := preload("res://core/input/input_manager.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const PadLineScript := preload("res://hud/widgets/pad_line.gd")
const GlyphsScript := preload("res://core/input/input_glyphs.gd")

var _input: InputManagerScript


func before_each() -> void:
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.joy_name_provider = func(_device: int) -> String: return "Xbox Controller"


## Regression (the pad routing pass, 2026-12-16): a row kept the width of the device it was shown for,
## so a change of device drew its words over the new chip or far from it.
func test_a_row_is_laid_out_again_when_its_player_s_device_changes() -> void:
	_input.join(InputManagerScript.KEYBOARD)
	var row: ActionRowScript = own(ActionRowScript.new()) as ActionRowScript
	root.add_child(row)
	row.bind(_input)
	row.show_entries(0, [ActionRowScript.entry(&"staff_1", "Cast")] as Array[Dictionary], false)
	var keyboard: float = row.width_now()
	# The seat's device becomes a pad (as a pad taking the keyboard's seat: `core/input`), told as ever.
	var devices: Array[int] = _input.get(&"_devices")
	var kinds: Array[int] = _input.get(&"_pad_kind")
	devices[0] = 0
	kinds[0] = GlyphsScript.Kind.XBOX
	_input.glyph_kind_changed.emit(0)
	check(row.is_moving(), "the device changed: it eases to its new width")
	for i in ActionRowScript.FADE_FRAMES:
		row.step()
	var pad: float = row.width_now()
	check(pad != keyboard, "laid out again for the pad's glyph (Space to RB): %f to %f" % [keyboard, pad])
	var fresh: ActionRowScript = own(ActionRowScript.new()) as ActionRowScript
	root.add_child(fresh)
	fresh.bind(_input)
	fresh.show_entries(0, [ActionRowScript.entry(&"staff_1", "Cast")] as Array[Dictionary], false)
	check_equal(pad, fresh.width_now(), "as wide as a row shown for it from the start")
	_input.glyph_kind_changed.emit(1)
	check(not row.is_moving(), "another player's device changes nothing")


## Regression (2026-12-16): the pad line wrote "press A on another controller (Enter for P1)" in its
## words, whatever pad the player held; it shows the `join` glyphs of a pad and of the keyboard.
func test_the_pad_line_says_how_to_go_on_in_glyphs() -> void:
	_input.join(InputManagerScript.KEYBOARD)
	_input.join(0)
	var line: PadLineScript = own(PadLineScript.new()) as PadLineScript
	root.add_child(line)
	line.bind(null, _input)
	line.show_seats(0b10)
	check(line.visible and line.text.contains("P2:"), "the waiting seat is named: %s" % line.text)
	check(not line.text.contains(" A ") and not line.text.contains("Enter"), "no button named in its words: %s" % line.text)
	var how: ActionRowScript = line.how_row()
	check(how.visible, "the row of how to go on shows")
	check_equal(String(how.glyph_of(&"join").call(&"current_glyph")["label"]), "A", "the waiting pad's join glyph")
	var keys: ActionRowScript = line.get_node(^"KeysRow") as ActionRowScript
	check_equal(String(keys.glyph_of(&"join").call(&"current_glyph")["label"]), "Enter", "and the keyboard's")
	line.show_seats(0)
	check(not line.visible, "nobody waits: no line")
