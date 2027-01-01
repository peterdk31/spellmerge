extends "res://tests/support/screenshot.gd"
## Screenshots of the Sendoff (kept staffs KS2, docs/milestones/kept-staffs.md): the slingshot in the graveyard's clearing,
## with one player at it (sendoff_room), and with four round it, one behind it (sendoff_party); the menu (sendoff_menu), asking
## (sendoff_asks), a full rack (sendoff_rack); four staffs at once drawn down (sendoff_pull) and flying (sendoff_fly), and
## who is left with a walking stick (sendoff_stick).

const TRIAL: StringName = &"sendoff_trial"
const ROUND: Array[Vector2] = [Vector2(-28, 26), Vector2(24, 30), Vector2(46, 2), Vector2(-4, -26)]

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
		if players == 1:
			await _menu()
		else:
			await _send_all()


func _press(seat: int, action: StringName) -> void:
	var input: Node = root.get_node("PlayerInput")
	input.call("send_virtual", seat, action, 1.0)
	await settle(3)
	input.call("send_virtual", seat, action, 0.0)
	await settle(12)


func _menu() -> void:
	await _press(0, &"take")
	await shot("sendoff_menu")
	await _press(0, &"accept")
	await shot("sendoff_asks")
	await _press(0, &"back")
	# A full rack, as the Rewards area says one.
	var staffs: Array[Dictionary] = []
	var rack: Array[Dictionary] = []
	for peg in RunMeta.MOST_RACK:
		var id: StringName = [&"curl", &"star", &"moon", &"crystal"][peg % 4]
		var staff := root.get_node("Registry").call("get_resource", &"wizard", id) as StaffBase
		var view: Dictionary = {"peg": peg, "name": staff.shown_name(), "staff": staff, "numbers": StaffNumbers.of_base(staff)}
		rack.append(view)
		if peg < 2:
			staffs.append({"number": peg + 1, "name": staff.shown_name(), "staff": staff, "numbers": view["numbers"]})
	EventBus.of(root).sendoff_near_changed.emit(0, true, Vector2.ZERO, staffs, rack)
	await settle(6)
	await _press(0, &"accept")
	await shot("sendoff_rack")


func _send_all() -> void:
	for turn in 2:
		for seat in 4:
			var bag: Inventory = (_flow.call("get_wizard", seat) as Actor).inventory
			if turn == 0:
				# One staff each, so each is left with a stick.
				for number: int in bag.numbers().slice(1):
					bag.give_up(number)
			else:
				EventBus.of(root).apply_command(&"staff_send_requested", [seat, bag.numbers()[0], -1])
	await settle(50)
	save(await grab(), "sendoff_pull")
	await settle(24)
	save(await grab(), "sendoff_fly")
	await settle(120)
	await shot("sendoff_stick")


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
