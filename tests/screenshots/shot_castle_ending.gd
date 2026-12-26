extends "res://tests/support/screenshot.gd"
## The run's ending from the real game (docs/milestones/wizards-castle.md, "The ending"): the trial run "The ending" with
## four players, a picture of each of its moments. AT=<seconds,...> takes others, PLAYERS=<n>
## fewer, APART=1 sets them so far from each other that the picture is split as it opens.

const EndingShow := preload("res://gameplay/feel/ending/ending_show.gd")
const AT: PackedFloat32Array = [2.0, 5.0, 7.6, 9.6, 11.3, 13.8, 16.6, 18.8, 20.2, 22.2, 24.6, 26.4, 29.6, 31.2, 36.0, 44.0, 54.9, 58.2]

var _flow: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	SessionRules.machine().boss_intros = 0
	_flow = root.get_node("Flow")
	var players: int = maxi(OS.get_environment("PLAYERS").to_int(), 1) if OS.has_environment("PLAYERS") else 4
	for seat in players:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	EventBus.of(root).hub_requested.emit(0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", players - 1) != null, 600):
		fail("no hub")
		return
	await settle(30)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, &"ending_trial"])
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"run" and _flow.get("biome") != null and _flow.call("get_wizard", players - 1) != null, 900):
		fail("no run")
		return
	for seat in players:
		var wizard: Actor = _flow.call("get_wizard", seat) as Actor
		wizard.health.invincible = true
	var places: Array[Vector2] = [Vector2(330, 320), Vector2(296, 250), Vector2(560, 400), Vector2(350, 380)]
	if OS.has_environment("APART"):
		places = [Vector2(70, 470), Vector2(800, 120), Vector2(90, 160), Vector2(790, 480)]
	for seat in players:
		(_flow.call("get_wizard", seat) as Actor).set_place(places[seat])
	if not await wait_for(func() -> bool: return (_flow.get("ending") as EndingHold).opened, 2400):
		fail("no ending")
		return
	var show: EndingShow = root.get_node("Feel/Ending") as EndingShow
	var times: PackedFloat32Array = AT
	if OS.has_environment("AT"):
		times = PackedFloat32Array(Array(OS.get_environment("AT").split(",")).map(func(one: String) -> float: return one.to_float()))
	for at in times:
		if not await wait_for(func() -> bool: return show.clock.seconds >= at or not show.clock.open, 3000):
			fail("stuck before %.1f" % at)
			return
		await shot("ending_%04.1f" % at)
