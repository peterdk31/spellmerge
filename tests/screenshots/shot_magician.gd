extends "res://tests/support/screenshot.gd"
## The Magician's room and his three hats, from the curtain opening to its fall (docs/milestones/
## magician.md): two players, the first always at the right hat, the second at a wrong one; one picture
## a moment.

const TrickRoomsScript := preload("res://gameplay/flow/trick_rooms.gd")


func _init() -> void:
	pin_room = false


func _tricks() -> TrickRoomsScript:
	return root.get_node("Flow").get("tricks") as TrickRoomsScript


func _wizard(seat: int) -> Actor:
	return root.get_node("Flow").call("get_wizard", seat) as Actor


func _until(phase: int, seconds: float) -> bool:
	return await wait_for(func() -> bool: return _tricks().phases[0] == phase and _tricks().seconds[0] >= seconds, 1200)


func _put(seat: int, at: Vector2) -> void:
	Actor.set_place_of(_wizard(seat), _tricks().middle_of(0) + at)


func take() -> void:
	var flow: Node = root.get_node("Flow")
	for seat in 2:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	flow.set("run_id_to_play", &"magician_trial")
	if not flow.call("start_run", 0) or not await wait_for(func() -> bool: return flow.call("get_wizard", 1) != null and _tricks().tricks() == 1, 600):
		fail("the Magician's trial did not start")
		return
	_put(0, Vector2(-70.0, 92.0))
	_put(1, Vector2(70.0, 96.0))
	await settle(20)
	save(await grab(), "magician_1_curtain")
	await settle(130)
	save(await grab(), "magician_2_hello")
	_put(0, Vector2(0.0, 74.0))
	await _until(TrickLook.Phase.ROLL, 1.1)
	_put(0, Vector2(-20.0, 98.0))
	save(await grab(), "magician_3_roll")
	await _until(TrickLook.Phase.HIDE, 1.2)
	save(await grab(), "magician_4_star")
	for number in 3:
		await _until(TrickLook.Phase.SHUFFLE, 0.9)
		save(await grab(), "magician_5_shuffle_%d" % (number + 1))
		await _until(TrickLook.Phase.PICK, 0.3)
		var star: int = _tricks().star_place(0)
		_put(0, TrickLook.PLACES[star] + Vector2(0.0, 14.0))
		_put(1, TrickLook.PLACES[(star + 1) % TrickLook.HATS] + Vector2(0.0, 16.0))
		await settle(20)
		save(await grab(), "magician_6_pick_%d" % (number + 1))
		await _until(TrickLook.Phase.REVEAL, 1.3)
		save(await grab(), "magician_7_reveal_%d" % (number + 1))
		if number < 2:
			await _until(TrickLook.Phase.HIDE, 0.1)
	await _until(TrickLook.Phase.FINALE, 0.0)
	var frames: int = 0
	for moment: Array in [[60, "back"], [100, "cannons"], [150, "confetti"], [285, "bow"], [410, "curtain"]]:
		await settle(int(moment[0]) - frames)
		frames = int(moment[0])
		save(await grab(), "magician_8_%s" % moment[1])
