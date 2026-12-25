extends "res://tests/support/screenshot.gd"
## The Magician's endless scarf, from the drum roll to the rabbit (docs/milestones/magician.md): two
## players who shoot every knot from the floor before them, one picture a moment.

const TrickRoomsScript := preload("res://gameplay/flow/trick_rooms.gd")


func _init() -> void:
	pin_room = false


func _tricks() -> TrickRoomsScript:
	return root.get_node("Flow").get("tricks") as TrickRoomsScript


func _until(phase: int, seconds: float) -> bool:
	return await wait_for(func() -> bool: return _tricks().phases[0] == phase and _tricks().seconds[0] >= seconds, 2400)


func _put(seat: int, at: Vector2) -> void:
	Actor.set_place_of(root.get_node("Flow").call("get_wizard", seat) as Actor, _tricks().middle_of(0) + at)


## Seat `seat` aims (and so shoots) at the first knot tied, from below it; no knot: nothing.
func _shoot(seat: int) -> void:
	var scarf: ScarfPlay = _tricks().scarf
	var aim := Vector2.ZERO
	var skip: int = seat
	for at in scarf.totals[0]:
		if scarf.bodies[at] >= 0:
			if skip == 0:
				_put(seat, scarf.places[at] - _tricks().middle_of(0) + Vector2(-14.0 + seat * 28.0, 46.0))
				aim = (scarf.places[at] - (root.get_node("Flow").call("get_wizard", seat) as Actor).place()).normalized()
				break
			skip -= 1
	root.get_node("PlayerInput").call("send_virtual_aim", seat, aim)
	root.get_node("PlayerInput").call("send_virtual", seat, &"staff_1", 0.0 if aim == Vector2.ZERO else 1.0)


func take() -> void:
	var flow: Node = root.get_node("Flow")
	for seat in 2:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	flow.set("run_id_to_play", &"scarf_trial")
	if not flow.call("start_run", 0) or not await wait_for(func() -> bool: return flow.call("get_wizard", 1) != null and _tricks().tricks() == 1, 600):
		fail("the scarf's trial did not start")
		return
	_put(0, Vector2(0.0, 74.0))
	_put(1, Vector2(70.0, 110.0))
	await _until(TrickLook.Phase.ROLL, 1.5)
	save(await grab(), "scarf_1_roll")
	_put(0, Vector2(-60.0, 126.0))
	var frames: int = 0
	await _until(TrickLook.Phase.SCARF, 0.0)
	for moment: Array in [[14, "comes"], [30, "out"], [60, "tied"]]:
		await settle(int(moment[0]) - frames)
		frames = int(moment[0])
		save(await grab(), "scarf_2_%s" % moment[1])
	var shots: int = 0
	for step in 160:
		if _tricks().phases[0] != TrickLook.Phase.SCARF:
			break
		for seat in 2:
			_shoot(seat)
		await settle(12)
		if step % 4 == 2 and shots < 6:
			shots += 1
			save(await grab(), "scarf_3_play_%d" % shots)
	for seat in 2:
		root.get_node("PlayerInput").call("send_virtual_aim", seat, Vector2.ZERO)
		root.get_node("PlayerInput").call("send_virtual", seat, &"staff_1", 0.0)
	frames = 0
	for moment: Array in [[22, "rabbit"], [55, "back"], [118, "cannons"], [260, "bow"]]:
		await settle(int(moment[0]) - frames)
		frames = int(moment[0])
		save(await grab(), "scarf_4_%s" % moment[1])
