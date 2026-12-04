extends "res://tests/support/screenshot.gd"
## Screenshots of the run starter's prompts (hud/panels/stone_prompts.gd; the owner's playtest of
## 2026-12-04), each a close crop of the lit rune circle and the whole screen:
##
## - `stone_prompt_keyboard`: one wizard, on the keyboard, in the lit circle: "F to begin" over it;
## - `stone_prompt_two`: a pad seat joined in too: its "A to begin" stacked over the keyboard's;
## - `stone_prompt_fading`: the pad seat stepped out, the circle out, both prompts fading.

const InputManagerScript := preload("res://core/input/input_manager.gd")

var _flow: Node = null
var _input: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	_input.call("join", InputManagerScript.KEYBOARD)
	_events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var circle: Actor = _circle()
	if circle == null:
		fail("the hub stands no rune circle")
		return
	var middle: Vector2 = circle.global_position
	_place(0, middle + Vector2(-16.0, 10.0))
	if not await wait_for(func() -> bool: return bool(_flow.call("is_stone_lit"))):
		fail("the circle did not light with the wizard in it")
		return
	await settle(60)
	await _both(middle, "stone_prompt_keyboard")
	_input.call("add_virtual_device", 1)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 1) != null):
		fail("the pad seat did not join")
		return
	_place(1, middle + Vector2(16.0, 10.0))
	if not await wait_for(func() -> bool: return bool(_flow.call("is_stone_lit"))):
		fail("the circle did not light with both in it")
		return
	await settle(60)
	await _both(middle, "stone_prompt_two")
	_place(1, middle + Vector2(0.0, 140.0))
	if not await wait_for(func() -> bool: return not bool(_flow.call("is_stone_lit"))):
		fail("the circle stayed lit with the pad seat out of it")
		return
	# A few frames into the fade (StonePrompts.FADE_SECONDS, 12 frames), grabbed at once.
	await settle(4)
	var image: Image = await grab()
	save_crop(image, on_screen(middle + Vector2(0.0, -30.0)), "stone_prompt_fading", Vector2i(120, 84), 3)
	save(image, "stone_prompt_fading_screen")


func _both(middle: Vector2, shot_name: String) -> void:
	await settle()
	var image: Image = await grab()
	save_crop(image, on_screen(middle + Vector2(0.0, -30.0)), shot_name, Vector2i(120, 84), 3)
	save(image, shot_name + "_screen")


func _circle() -> Actor:
	var found: Array[Node2D] = (_flow.get("contents") as RoomContents).with_role(HubRules.ROLE_RUN_START)
	return found[0] as Actor if not found.is_empty() else null


func _place(seat: int, at: Vector2) -> void:
	Actor.set_place_of(_flow.call("get_wizard", seat) as Node2D, at)
