extends "res://tests/screenshots/shot_players_2x.gd"
## The Favourite as a player's staff (a sketch): beside the ordinary heads, and at rest.
func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	for index in 4:
		input.call("add_virtual_device", index)
	flow.call("start_run", 0)
	await settle(60)
	var wizards: Array[Actor] = []
	for seat in 4:
		wizards.append(flow.call("get_wizard", seat) as Actor)
	for body in root.find_children("*", "Actor", true, false):
		if body is Actor and not body in wizards:
			(body as Actor).visible = false
	var middle: Vector2 = wizards[0].global_position
	var king: StaffBase = load("res://content/wizard/staffs/favourite_staff/favourite_staff.tres")
	var rest: StaffBase = load("res://tests/screenshots/king_rest.tres")
	await _show(wizards, [king, HEADS[0], HEADS[1], HEADS[3]] as Array[StaffBase], middle, 2)
	await _shoot(middle, "king_staff")
	await _show(wizards, [king, king, king, king] as Array[StaffBase], middle, 3)
	await _shoot(middle, "king_four")
	await _show(wizards, [rest, HEADS[0], HEADS[1], HEADS[3]] as Array[StaffBase], middle, 2)
	input.call("send_virtual_aim", 0, Vector2(1, 0.5).normalized())
	await settle(20)
	await _shoot(middle, "king_rest")
