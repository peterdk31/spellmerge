extends "res://tests/support/screenshot.gd"
## The castle's roof (docs/milestones/boss-lightning-rod.md, LR1), entered as the owner enters it: the hub, then
## the developer menu's trial run. The Lightning Rod fights by itself; only the wizards and the rods are placed.
##
## - `roof_enter`: the roof as the party comes in; `roof_fork`: an attack winding up;
## - `roof_call`: the storm is called, every rod standing, its ring round the boss; `roof_strike`: it strikes it;
## - `roof_fallen`: a rod lies, the ring is there; `roof_dazed`: the strike took the rod;
## - `roof_fence_warned`, `roof_fence`: lightning from one small rod to another;
## - `roof_players_4`, `roof_fences_last_phase`: four players in the last phase.

## Frames between the pictures of one strike.
const AFTER: Array[int] = [3, 3, 6, 14]
const TRIAL: StringName = &"roof_trial"
const PLACES: PackedVector2Array = [Vector2(290.0, 200.0), Vector2(250.0, 300.0), Vector2(590.0, 300.0), Vector2(470.0, 400.0)]

var _flow: Node = null


func _init() -> void:
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Hud"]):
		return
	_flow = root.get_node("Flow")
	await _at_players(1)
	await _at_players(4)


func _at_players(players: int) -> void:
	_flow.call("stop_run")
	for seat in players:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	EventBus.of(root).hub_requested.emit(0)
	if not await wait_for(func() -> bool: return _flow.call("get_wizard", players - 1) != null, 300):
		fail("the hub did not start for %d" % players)
		return
	await settle(30)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, TRIAL])
	if not await wait_for(func() -> bool: return _in_trial() and _boss() != null, 900):
		fail("the roof did not start from the hub, or no boss stands on it")
		return
	for seat in players:
		_wizard(seat).health.invincible = true
	await settle(40)
	if players > 1:
		var fences: RodFences = _boss().rod_fences
		for seat in players:
			_wizard(seat).set_place(PLACES[seat])
		_boss().health.health = _boss().health.max_health * 0.25
		_boss().phases.step(0.0)
		if await wait_for(func() -> bool: return _boss().phases.current >= 1 and _winding(&"rod_fork") > 0.2, 1500):
			await shot("roof_players_%d" % players)
		else:
			fail("no fork in the last phase")
		if await wait_for(func() -> bool: return fences.from.size() >= 3, 2400):
			await settle(50)
			await shot("roof_fences_last_phase")
		else:
			fail("never three fences in the last phase")
		return
	await shot("roof_enter")
	_wizard(0).set_place(PLACES[0])
	if await wait_for(func() -> bool: return _winding(&"rod_fork") > 0.35, 1200):
		await shot("roof_fork")
	var fences: RodFences = _boss().rod_fences
	if await wait_for(func() -> bool: return not fences.from.is_empty(), 1500):
		await settle(35)
		await shot("roof_fence_warned")
		await settle(40)
		await shot("roof_fence")
	await _call_to("roof_call", "roof_strike", 0)
	await _call_to("roof_fallen", "roof_dazed", 1)


## The next call: `during` in the middle of it, `after` as the strike lands, with `lying` rods knocked over.
func _call_to(during: String, after: String, lying: int) -> void:
	if not await wait_for(func() -> bool: return _winding(&"rod_call") > 0.0, 2400):
		fail("it never called the storm")
		return
	var rods: Array[Actor] = _rods()
	for at in lying:
		rods[3 - at].state_triggers.enter(&"fallen")
	await wait_for(func() -> bool: return _winding(&"rod_call") > 0.6, 300)
	await shot(during)
	await wait_for(func() -> bool: return _winding(&"rod_call") < 0.0, 300)
	# The moment it is held, and three as it goes.
	for at in AFTER.size():
		await settle(AFTER[at])
		save(await grab(), after if at == 0 else "%s_%d" % [after, at + 1])


## How far through its wind-up of `cue` the boss is, -1 while it is not in one.
func _winding(cue: StringName) -> float:
	var boss: Actor = _boss()
	if boss == null:
		return -1.0
	for at in boss.caster.staff_count:
		var staff: StaffBase = boss.caster.staff_of(at)
		if boss.caster.is_winding(at) and staff != null and staff.wind_cue == cue:
			return 1.0 - boss.caster.wind_left(at) / staff.wind_up
	return -1.0


func _in_trial() -> bool:
	var biome: Variant = _flow.get("biome")
	return _flow.get("mode") == &"run" and biome != null and biome.map != null and biome.map.room_templates[0] == &"castle_roof" and _flow.call("get_wizard", 0) != null


func _wizard(seat: int) -> Actor:
	return _flow.call("get_wizard", seat) as Actor


func _boss() -> Actor:
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).sky_call != null:
			return body as Actor
	return null


func _rods() -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).prop != null and (body as Actor).prop.id == &"copper_rod":
			found.append(body as Actor)
	return found
