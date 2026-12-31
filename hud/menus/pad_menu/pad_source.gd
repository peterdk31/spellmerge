extends "res://core/input/input_manager.gd"
## What a menu's stepper reads before any seat has joined (the main menu and the save picker: nobody
## has pressed Join, so `PlayerInput` knows no device): Godot's own `ui_*` actions, from every
## device at once. It is an input manager only as far as `MenuStepper.poll` and the button glyphs
## ask (the steer, the tap counts, the glyph kind); it is never added to the tree, so it joins
## nothing and listens to no event bus. `MenuPad` feeds it the events.
##
## Real time, drawing-side UI only (a menu is outside the simulation).


## The `ui_*` action of each direction, and the stepper's tap action that counts it.
const WAYS: Array[Array] = [
	[&"ui_up", &"quick_up"], [&"ui_down", &"quick_down"], [&"ui_left", &"quick_left"], [&"ui_right", &"quick_right"],
]

var _taps: Dictionary[StringName, int] = {}
var _kind: int = GlyphsScript.Kind.KEYBOARD


## Whether `event` presses Back: Escape, or a gamepad's B, which Godot's own `ui_cancel` does not have.
static func is_back(event: InputEvent) -> bool:
	var button := event as InputEventJoypadButton
	return event.is_action_pressed(&"ui_cancel") or (button != null and button.pressed and button.button_index == JOY_BUTTON_B)


## The stick, the d-pad and the arrow keys together; the stepper's own thresholds decide (the raw
## strengths, so Godot's dead zone does not shrink a push twice).
func menu_steer(_player: int) -> Vector2:
	return Vector2(
		Input.get_action_raw_strength(&"ui_right") - Input.get_action_raw_strength(&"ui_left"),
		Input.get_action_raw_strength(&"ui_down") - Input.get_action_raw_strength(&"ui_up")).clampf(-1.0, 1.0)


func menu_tap_actions(_player: int) -> Array[StringName]:
	return MENU_TAPS_PAD


func get_press_count(_player: int, action: StringName) -> int:
	return _taps.get(action, 0)


## The kind of device used last: a gamepad's own (Xbox, PlayStation, Switch), or the keyboard.
func glyph_kind(_player: int) -> int:
	return _kind


## The device used last is `kind`: for a source made after the press that asked for it.
func start_as(kind: int) -> void:
	if kind != _kind:
		_kind = kind
		glyph_kind_changed.emit(0)


## Counts a direction's key or button press (a tap that comes and goes between two polls still
## steps) and follows which device is in use.
func feed(event: InputEvent) -> void:
	var kind: int = _kind
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) >= 0.5):
		kind = GlyphsScript.kind_of_pad(Input.get_joy_name(event.device))
	elif event is InputEventKey or event is InputEventMouseButton:
		kind = GlyphsScript.Kind.KEYBOARD
	if kind != _kind:
		_kind = kind
		glyph_kind_changed.emit(0)
	if event.is_echo() or not (event is InputEventKey or event is InputEventJoypadButton):
		return
	for way: Array in WAYS:
		if event.is_action_pressed(way[0]):
			_taps[way[1]] = _taps.get(way[1], 0) + 1
