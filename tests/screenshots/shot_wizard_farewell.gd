extends "res://tests/support/screenshot.gd"
## The end of a run the wizard falls in, from the real game (docs/milestones/wizard-boss.md, "Afterwards"): his trial with
## four players, a picture of each moment of the farewell: the party goes down the hole, the credits, the bottom.
## AT=<seconds,...> (from the farewell's start) takes others, PLAYERS=<n> fewer.

const EndingShow := preload("res://gameplay/feel/ending/ending_show.gd")
const AT: PackedFloat32Array = [0.3, 0.7, 1.0, 1.4, 1.8, 2.2, 3.1, 3.7, 5.2, 9.0, 13.0, 20.0, 26.2, 26.8, 27.3, 29.0]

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
	EventBus.of(root).apply_command(&"dev_run_requested", [0, &"wizard_trial"])
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"run" and _boss() != null and _flow.call("get_wizard", players - 1) != null, 1500):
		fail("no run")
		return
	for seat in players:
		(_flow.call("get_wizard", seat) as Actor).health.invincible = true
	EventBus.of(root).crumble_requested.emit(_boss().id)
	var foe: LastFoe = _flow.get("last_foe") as LastFoe
	if not await wait_for(func() -> bool: return foe.stage == LastFoe.Stage.FIGHTS and not (foe.body as Actor).is_spawning(), 2400):
		fail("he did not come")
		return
	EventBus.of(root).crumble_requested.emit((foe.body as Actor).id)
	var places: Array[Vector2] = [Vector2(300, 330), Vector2(330, 235), Vector2(560, 380), Vector2(420, 420)]
	for seat in players:
		(_flow.call("get_wizard", seat) as Actor).set_place(places[seat])
	if not await wait_for(func() -> bool: return (_flow.get("ending") as EndingHold).opened, 2400):
		fail("no farewell")
		return
	var show: EndingShow = root.get_node("Feel/Ending") as EndingShow
	var times: PackedFloat32Array = AT
	if OS.has_environment("AT"):
		times = PackedFloat32Array(Array(OS.get_environment("AT").split(",")).map(func(one: String) -> float: return one.to_float()))
	for at in times:
		if not await wait_for(func() -> bool: return show.clock.since(EndingBeats.FAREWELL) >= at or not show.clock.open, 3000):
			fail("stuck before %.1f" % at)
			return
		await shot("farewell_%04.1f" % at)


func _boss() -> Actor:
	for body: Node in _flow.get(&"_enemies") as Array:
		if is_instance_valid(body) and body is Actor and (body as Actor).data != null and (body as Actor).data.boss and not (body as Actor).is_spawning():
			return body as Actor
	return null
