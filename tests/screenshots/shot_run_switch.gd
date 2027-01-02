extends "res://tests/support/screenshot.gd"
## The hub's run switch (chamber runs CH1c, gameplay/flow/run_switch.gd) beside the great rune circle, both showing which
## run comes next. Each shot a close crop of the two and the whole screen: `run_switch_chambers` (the chamber run, a new
## save's), `run_switch_turning_1` to `_3` (struck: the rune, the words and the portal crossing over), `run_switch_world`.

const InputManagerScript := preload("res://core/input/input_manager.gd")

var _flow: Node = null
var _at: Vector2 = Vector2.ZERO


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Combat"]):
		return
	_flow = root.get_node("Flow")
	# The screenshots' own base pins a room's run.
	_flow.set("run_id_to_play", RunKinds.DEFAULT)
	root.get_node("PlayerInput").call("join", InputManagerScript.KEYBOARD)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var found: Array[Node2D] = (_flow.get("contents") as RoomContents).with_role(RunSwitch.ROLE)
	if found.is_empty():
		fail("no run switch in the hub")
		return
	var stone := found[0] as Actor
	_at = Actor.place_of(stone)
	Actor.set_place_of(_flow.call("get_wizard", 0) as Node2D, _at + Vector2(34.0, 6.0))
	var circle := (_flow.get("contents") as RoomContents).with_role(HubRules.ROLE_RUN_START)[0] as Actor
	EventBus.of(root).prop_state_requested.emit(circle.id, HubRules.UNLIT)
	await settle(150)
	await _both("run_switch_chambers")
	root.get_node("Combat").call("hit", -1, stone, 1.0)
	for i in 3:
		await settle(8)
		await _both("run_switch_turning_%d" % (i + 1), false)
	await settle(90)
	await _both("run_switch_world")


func _both(shot_name: String, whole: bool = true) -> void:
	var image: Image = await grab()
	save_crop(image, on_screen(_at + Vector2(64.0, -62.0)), shot_name, Vector2i(128, 84), 4)
	if whole:
		save(image, shot_name + "_screen")
