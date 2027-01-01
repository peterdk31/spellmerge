extends "res://tests/support/screenshot.gd"
## Screenshots of the Sendoff (kept staffs KS2, docs/milestones/kept-staffs.md): the slingshot in the graveyard's clearing,
## with one player at it (sendoff_room), and with four round it, one behind it (sendoff_party).

const TRIAL: StringName = &"sendoff_trial"
const ROUND: Array[Vector2] = [Vector2(-40, 30), Vector2(28, 38), Vector2(64, 4), Vector2(-6, -26)]

var _flow: Node


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel", "Hud"]):
		return
	_flow = root.get_node("Flow")
	for players: int in [1, 4]:
		if not await _enter(players):
			return
		var middle: Vector2 = (_flow.get("biome") as Object).call("room_rect", 0).get_center()
		for seat in players:
			(_flow.call("get_wizard", seat) as Actor).set_place(middle + ROUND[seat])
		await settle(90)
		await shot("sendoff_room" if players == 1 else "sendoff_party")


func _enter(players: int) -> bool:
	_flow.call("stop_run")
	for seat in players:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	EventBus.of(root).hub_requested.emit(0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", players - 1) != null, 300):
		fail("the hub did not start")
		return false
	await settle(30)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, TRIAL])
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"run" and _flow.call("get_wizard", players - 1) != null, 900):
		fail("the Sendoff did not start")
		return false
	await settle(120)
	return true
