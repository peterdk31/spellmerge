extends "res://tests/screenshots/shot_flyers.gd"
## Scratch: the Crutch and the Cane in the castle's hall: at rest, winding up, mid-fight, one fallen.
const Told := preload("res://tests/support/told_controller.gd")
const TWO: Array[StringName] = [&"crutch", &"cane"]
var _told: Array[Told] = []

func take() -> void:
	_flow = root.get_node("Flow")
	SessionRules.machine().boss_intros = 0
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not await _start(load("res://content/rooms/crypt/arena_01.tres")):
		return
	if args.has("mourner"):
		var ghost: Actor = _foe(load("res://content/bosses/last_mourner/last_mourner.tres"), _wizard.place() + Vector2(90.0, 20.0))
		ghost.drive(Told.new())
		await settle(400)
		await shot("pair_mourner")
		return
	var brief: bool = args.has("brief")
	var home: Vector2 = _wizard.place()
	var two: Array[Actor] = await _stand()
	await settle(330)
	_place(home, two)
	await settle(70)
	await shot("pair_rest")
	for one in 2:
		for at in two[one].staff_entries().size():
			if at != (1 if one == 0 else 0):
				continue
			two[one].inventory.take_up(two[one].staff_entries()[at], 0)
			await settle(2)
			_told[one].press(two[one], 0, (home - two[one].place()).normalized())
	await wait_for(func() -> bool: return _told[0].telegraph_progress() > 0.55, 200)
	await shot("pair_windup")
	for i in 5:
		await settle(9)
		await shot("pair_fight_%d" % i)
	await settle(200)
	if brief:
		return
	for left in 2:
		if left == 1:
			root.get_node("Combat").call("hit", -1, two[0], 100000.0)
			await settle(200)
			two = await _stand()
			await settle(160)
		_place(home, two)
		await settle(40)
		root.get_node("Combat").call("hit", -1, two[1 - left], 100000.0)
		await settle(50)
		await shot("pair_%s_lies" % TWO[left])
		await settle(240)
		two[left].set_place(home + Vector2(80.0, 25.0))
		await settle(40)
		await shot("pair_%s_holds" % TWO[left])

func _place(home: Vector2, two: Array[Actor]) -> void:
	_wizard.set_place(home)
	two[0].set_place(home + Vector2(75.0, 25.0))
	two[1].set_place(home + Vector2(135.0, 30.0))

func _stand() -> Array[Actor]:
	EventBus.of(root).dev_spawn_requested.emit(0, TWO[0])
	await settle(3)
	var two: Array[Actor] = []
	_told.clear()
	for id in TWO:
		for enemy: Variant in _flow.get("_enemies"):
			var body: Actor = enemy as Actor if is_instance_valid(enemy) else null
			if body != null and body.data.id == id and not body.is_dying():
				var told := Told.new()
				root.add_child(told)
				body.drive(told)
				_told.append(told)
				two.append(body)
	return two
