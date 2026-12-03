extends "res://tests/support/screenshot.gd"
## The Runekeeper's speech in the hub (hub awakening HA-N, docs/milestones/hub-awakening.md, "The
## Runekeeper"): the speech box turned on (it is off under automation), the hub lit as it is until the
## dark comes (HA5).
##
## Shots, each a close look at the landing: `hub_speech_asleep` (nothing said before the first hit);
## `hub_speech_hit_1` and `hub_speech_hit_2` (each pulse's stir line to the seat in reach);
## `hub_speech_hit_3` (the third pulse, the stirs gone); `hub_speech_one` (awake, the intro to one
## seat, the Runekeeper talking); `hub_speech_two` (a second seat comes near and is told the intro
## too, its own box stacked over the first's, each in its seat's colour; the first seat pressed A, so
## its box is a line on).

## Frames after each hit before its shot (a stir line written out; the third's ring going out), and
## after the shot before the next hit (past the cooldowns: 0.7 s, 1.0 s).
const RING_OUT: Array[int] = [56, 56, 14]
const BETWEEN: Array[int] = [8, 16]
const AT: Vector2 = Vector2(800.0, 400.0)
const HALF: Vector2i = Vector2i(160, 90)

var _flow: Node = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Combat"]):
		return
	var input: Node = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	var events: EventBus = EventBus.of(root)
	(root.get_node("Hud").call(&"get_speech_box") as Object).set(&"enabled", true)
	input.call("add_virtual_device", 0)
	events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	await settle()
	var keeper: Actor = _keeper()
	if keeper == null:
		fail("no Runekeeper in the hub")
		return
	_place(0, Actor.place_of(keeper) + Vector2(-20.0, 26.0))
	await settle(30)
	await snap(AT, "hub_speech_asleep", HALF, 2)
	var combat: Node = root.get_node("Combat")
	for hit in 3:
		combat.call("hit", -1, keeper, 1.0)
		await settle(RING_OUT[hit])
		await snap(AT, "hub_speech_hit_%d" % (hit + 1), HALF, 2)
		if hit < 2:
			await settle(BETWEEN[hit])
	# Awake: the intro to the seat in reach, its words written out.
	await settle(150)
	await snap(AT, "hub_speech_one", HALF, 2)
	# Seat 0's A: its own next line (the second seat's box starts at the first).
	tap(0, &"accept")
	input.call("add_virtual_device", 1)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", 1) != null):
		fail("the second player did not join")
		return
	_place(1, Actor.place_of(keeper) + Vector2(22.0, 22.0))
	await settle(60)
	await snap(AT + Vector2(0.0, -34.0), "hub_speech_two", HALF, 2)
	_flow.call("stop_run")
	await settle(3)


func _keeper() -> Actor:
	for node: Node in _flow.call("room_props"):
		var prop := node as Actor
		if prop != null and prop.prop != null and prop.prop.id == &"runekeeper":
			return prop
	return null


func _place(seat: int, at: Vector2) -> void:
	Actor.set_place_of(_flow.call("get_wizard", seat) as Node2D, at)
