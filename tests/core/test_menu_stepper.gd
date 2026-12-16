extends "res://tests/support/suite.gd"
## Tests for core/ui_focus/menu_stepper.gd, one rule per test: a seat's stick and d-pad step a menu
## once on a push, repeat while held (after a delay, then faster), a diagonal is one step on the
## dominant axis, the stick arms at ARM and lets go below REARM (no chatter near the threshold), a
## tap within one frame still steps, a list's cross axis is ignored, and a direction held when
## primed does nothing until let go. Each test has its own input manager with a real gamepad
## (device 0) on seat 0, driven by joypad events, and a keyboard-like virtual seat 1.

const StepperScript := preload("res://core/ui_focus/menu_stepper.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const EventsScript := preload("res://core/events/events.gd")

const PAD: int = 0

var input: InputManagerScript
var stepper: StepperScript


func before_each() -> void:
	var bus: EventsScript = own(EventsScript.new()) as EventsScript
	input = own(InputManagerScript.new()) as InputManagerScript
	input.events = bus
	input.joy_name_provider = func(_device: int) -> String: return "Xbox Controller"
	input.join(PAD)
	input.add_virtual_device(1)
	stepper = StepperScript.new()
	stepper.prime(input, 0)


func _stick(x: float, y: float) -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var event := InputEventJoypadMotion.new()
		event.device = PAD
		event.axis = axis
		event.axis_value = x if axis == JOY_AXIS_LEFT_X else y
		input.handle_event(event)


func _dpad(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = PAD
	event.button_index = button
	event.pressed = pressed
	input.handle_event(event)


## Poll `times` times, `delta` seconds apart, and give every step.
func _steps(times: int, delta: float, player: int = 0, axes: Vector2 = StepperScript.BOTH) -> Array[Vector2i]:
	var steps: Array[Vector2i] = []
	for _i in times:
		var step: Vector2i = stepper.poll(input, player, delta, axes)
		if step != Vector2i.ZERO:
			steps.append(step)
	return steps


func test_a_push_steps_once_at_once() -> void:
	_stick(0.0, 1.0)
	check_equal(stepper.poll(input, 0, 0.0), Vector2i.DOWN, "a push steps at once")
	check(not stepper.is_repeat(), "the first step is not a repeat")
	check_equal(_steps(3, 0.1).size(), 0, "nothing more before the repeat delay")


func test_a_held_push_repeats_after_the_delay() -> void:
	_stick(1.0, 0.0)
	stepper.poll(input, 0, 0.0)
	# 0.35 s to the first repeat, then one every 0.09 s: 10 polls of 0.051 s reach 0.51 s.
	var steps: Array[Vector2i] = _steps(10, 0.051)
	check_equal(steps.size(), 2, "repeats at 0.35 s and 0.45 s, got %d" % steps.size())
	check_equal(steps[0], Vector2i.RIGHT, "the repeat keeps the direction")


func test_a_repeat_says_so() -> void:
	_stick(1.0, 0.0)
	stepper.poll(input, 0, 0.0)
	check_equal(stepper.poll(input, 0, StepperScript.REPEAT_DELAY + 0.001), Vector2i.RIGHT, "a repeat at the delay")
	check(stepper.is_repeat(), "it says it is a repeat")


func test_repeats_get_faster_after_a_second_held() -> void:
	_stick(0.0, -1.0)
	stepper.poll(input, 0, 0.0)
	var slow: int = _steps(100, 0.01).size()  # to 1.0 s
	var fast: int = _steps(100, 0.01).size()  # 1.0 s to 2.0 s
	check(fast > slow, "more repeats in the second second (%d) than the first (%d)" % [fast, slow])
	check(absi(fast - int(1.0 / StepperScript.FAST_EVERY)) <= 1, "about one every FAST_EVERY, got %d" % fast)


func test_a_diagonal_steps_once_on_the_stronger_axis() -> void:
	_stick(0.6, 0.8)
	var steps: Array[Vector2i] = _steps(5, 0.0)
	check_equal(steps, [Vector2i.DOWN] as Array[Vector2i], "a diagonal is one step down")


func test_a_perfect_diagonal_is_still_one_step() -> void:
	_stick(0.7, -0.7)
	check_equal(_steps(5, 0.0).size(), 1, "a perfect diagonal is one step")


func test_a_light_push_does_not_step() -> void:
	_stick(0.45, 0.0)
	check_equal(_steps(5, 0.1).size(), 0, "under ARM nothing steps, even past the stick's dead zone")


func test_a_stick_resting_near_the_threshold_does_not_chatter() -> void:
	_stick(0.55, 0.0)
	stepper.poll(input, 0, 0.0)
	var steps: int = 0
	for value: float in [0.45, 0.52, 0.35, 0.55, 0.32, 0.5]:
		_stick(value, 0.0)
		if stepper.poll(input, 0, 0.0) != Vector2i.ZERO:
			steps += 1
	check_equal(steps, 0, "wobbling between REARM and ARM is one push")


func test_a_stick_let_go_below_rearm_steps_again() -> void:
	_stick(0.6, 0.0)
	stepper.poll(input, 0, 0.0)
	_stick(0.2, 0.0)
	stepper.poll(input, 0, 0.0)
	_stick(0.6, 0.0)
	check_equal(stepper.poll(input, 0, 0.0), Vector2i.RIGHT, "let go and pushed again steps again")


func test_turning_the_stick_to_another_axis_steps_that_way() -> void:
	_stick(0.0, 1.0)
	stepper.poll(input, 0, 0.0)
	_stick(1.0, 0.1)
	check_equal(stepper.poll(input, 0, 0.0), Vector2i.RIGHT, "a turn to another axis steps that way at once")


func test_a_hitch_gives_one_repeat_not_two() -> void:
	_stick(0.0, 1.0)
	stepper.poll(input, 0, 0.0)
	stepper.poll(input, 0, StepperScript.REPEAT_DELAY + 0.01)
	check_equal(stepper.poll(input, 0, 0.5), Vector2i.DOWN, "a half-second hitch repeats once")
	check_equal(stepper.poll(input, 0, 0.016), Vector2i.ZERO, "and not again on the next frame")


func test_the_other_axis_takes_over_only_when_clearly_stronger() -> void:
	_stick(0.0, 0.6)
	stepper.poll(input, 0, 0.0)
	_stick(0.7, 0.6)
	check_equal(stepper.poll(input, 0, 0.0), Vector2i.ZERO, "a little stronger is not enough")
	_stick(0.8, 0.6)
	check_equal(stepper.poll(input, 0, 0.0), Vector2i.RIGHT, "more than SWITCH_MARGIN stronger takes over")


func test_a_key_held_when_primed_released_and_pressed_again_steps() -> void:
	input.send_virtual(1, &"move_down")
	stepper.prime(input, 1)
	check_equal(stepper.poll(input, 1, 0.0), Vector2i.ZERO, "held from before, no step")
	input.send_virtual(1, &"move_down", 0.0)
	input.send_virtual(1, &"move_down")
	check_equal(stepper.poll(input, 1, 0.0), Vector2i.DOWN, "let go and pressed again between polls steps")


func test_the_dpad_steps_and_repeats_too() -> void:
	_dpad(JOY_BUTTON_DPAD_DOWN, true)
	check_equal(stepper.poll(input, 0, 0.0), Vector2i.DOWN, "the d-pad steps")
	check_equal(stepper.poll(input, 0, StepperScript.REPEAT_DELAY + 0.001), Vector2i.DOWN, "and repeats while held")


func test_the_stick_and_dpad_together_are_one_step() -> void:
	_stick(0.0, 1.0)
	_dpad(JOY_BUTTON_DPAD_DOWN, true)
	check_equal(_steps(3, 0.0).size(), 1, "stick and d-pad pushed the same way are one step")


func test_a_dpad_tap_within_one_frame_still_steps() -> void:
	_dpad(JOY_BUTTON_DPAD_LEFT, true)
	_dpad(JOY_BUTTON_DPAD_LEFT, false)
	check_equal(stepper.poll(input, 0, 0.0), Vector2i.LEFT, "a tap released before the poll steps")


func test_a_key_tap_within_one_frame_still_steps() -> void:
	stepper.prime(input, 1)
	input.send_virtual(1, &"move_up")
	input.send_virtual(1, &"move_up", 0.0)
	check_equal(stepper.poll(input, 1, 0.0), Vector2i.UP, "a key tap released before the poll steps")


func test_a_key_pressed_again_between_polls_steps_again() -> void:
	stepper.prime(input, 1)
	input.send_virtual(1, &"move_down")
	stepper.poll(input, 1, 0.0)
	input.send_virtual(1, &"move_down", 0.0)
	input.send_virtual(1, &"move_down")
	check_equal(stepper.poll(input, 1, 0.0), Vector2i.DOWN, "released and pressed again between polls steps")
	check(not stepper.is_repeat(), "as a fresh push")


func test_a_list_ignores_its_cross_axis() -> void:
	_stick(1.0, 0.3)
	check_equal(_steps(3, 0.0, 0, StepperScript.VERTICAL).size(), 0, "a vertical list ignores right")
	_stick(0.9, 0.6)
	check_equal(_steps(3, 0.0, 0, StepperScript.VERTICAL), [Vector2i.DOWN] as Array[Vector2i], "and steps by its own axis")


func test_a_direction_held_when_primed_waits_for_a_release() -> void:
	_stick(0.0, 1.0)
	stepper.prime(input, 0)
	check_equal(_steps(20, 0.1).size(), 0, "a push held from before does not step or repeat")
	_stick(0.0, 0.0)
	stepper.poll(input, 0, 0.0)
	_stick(0.0, 1.0)
	check_equal(stepper.poll(input, 0, 0.0), Vector2i.DOWN, "once let go, a new push steps")


func test_the_steer_is_the_stick_plus_the_dpad() -> void:
	_stick(0.4, 0.0)
	_dpad(JOY_BUTTON_DPAD_UP, true)
	check(input.menu_steer(0).is_equal_approx(Vector2(0.4, -1.0)), "stick and d-pad add, got %s" % input.menu_steer(0))
	check_equal(input.menu_tap_actions(0), InputManagerScript.MENU_TAPS_PAD, "a pad's taps are the d-pad's")
	check_equal(input.menu_tap_actions(1), InputManagerScript.MENU_TAPS_KEYS, "elsewhere the move keys' too")
