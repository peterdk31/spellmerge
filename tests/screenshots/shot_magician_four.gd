extends "res://tests/support/screenshot.gd"
## Four players at the Magician's three hats (docs/milestones/magician.md): each round picked, revealed and
## the end; two share the right hat in the first round, all four in the second, none in the third.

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
	for seat in 4:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	flow.set("run_id_to_play", &"magician_trial")
	if not flow.call("start_run", 0) or not await wait_for(func() -> bool: return flow.call("get_wizard", 3) != null and _tricks().tricks() == 1, 600):
		fail("the Magician's trial did not start")
		return
	await settle(150)
	_put(0, Vector2(0.0, 74.0))
	await _until(TrickLook.Phase.ROLL, 1.0)
	# By round and seat: how far from the star's hat each stands.
	for off: Array in [[0, 0, 1, 2], [0, 0, 0, 0], [1, 1, 2, 2]]:
		await _until(TrickLook.Phase.PICK, 0.2)
		var number: int = _tricks().hats.rounds[0] + 1
		var beside: Dictionary = {}
		for seat in 4:
			var place: int = (_tricks().hats.star_place(0) + int(off[seat])) % TrickLook.HATS
			var count: int = off.count(off[seat])
			var index: int = beside.get(place, 0)
			beside[place] = index + 1
			_put(seat, TrickLook.pick_spot(place) + Vector2((index - (count - 1) * 0.5) * 14.0, 0.0))
		await settle(30)
		save(await grab(), "four_pick_%d" % number)
		await _until(TrickLook.Phase.REVEAL, 0.7)
		save(await grab(), "four_jump_%d" % number)
		await _until(TrickLook.Phase.REVEAL, 1.4)
		save(await grab(), "four_reveal_%d" % number)
		if number < 3:
			await _until(TrickLook.Phase.HIDE, 0.1)
