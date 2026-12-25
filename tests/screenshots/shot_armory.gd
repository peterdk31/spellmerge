extends "res://tests/support/screenshot.gd"
## Screenshots of the hub's Armory (run loop RL8, docs/milestones/run-loop.md, "The start: the Armory").
##
## Shots: the four stands in a row, each its build's staffs in its rack and its play word under it
## (`armory_stands`); player 1 at the Warden's stand, the armory hint up, before and after its A (the
## seat's pip on the stand, "Warden picked", the wizard wearing the Warden's staffs at once: `armory_hint`,
## `armory_picked`); the run's first room after
## the stone, player 1 holding the Warden's staffs (`armory_run`).

var _input: Node = null
var _flow: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_events = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	_events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle()
	var stands: Array = _stands()
	if stands.is_empty():
		fail("no Armory stands in the hub")
		return
	var middle: Vector2 = (stands[1] + stands[2]) * 0.5
	_place(0, middle + Vector2(0.0, 64.0))
	await settle(20)
	await shot("armory_stands")
	_place(0, stands[3] + Vector2(0.0, 12.0))
	await settle(10)
	await shot("armory_hint")
	_events.emit_signal("starter_pick_requested", 0, &"warden")
	await settle(20)
	await shot("armory_picked")
	var stone: Rect2 = HubRules.area_of((root.get_node("Registry").call("get_resource", &"rooms", &"hub") as RoomBase).places(), HubRules.ROLE_RUN_START)
	_place(0, stone.get_center())
	await settle(4)
	_events.emit_signal("run_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"run" and _flow.get("world") != null and _flow.call("get_wizard", 0) != null, 900):
		fail("the run did not start")
		return
	await settle(90)
	await shot("armory_run")
	_flow.call("stop_run")
	await settle(3)


## The stands' places as Flow's Armory tells them (left to right).
func _stands() -> Array:
	var out: Array = []
	var flow_armory: Armory = _flow.get("armory") as Armory
	var contents: RoomContents = _flow.get("contents") as RoomContents
	for body: Node2D in Armory._sorted_stands(contents):
		out.append(Actor.local_place_of(body))
	return out if flow_armory != null else []


func _place(seat: int, at: Vector2) -> void:
	Actor.set_local_place_of(_flow.call("get_wizard", seat) as Node2D, at)
