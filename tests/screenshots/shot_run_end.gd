extends "res://tests/support/screenshot.gd"
## Screenshots of the run's end (run loop RL9, docs/milestones/run-loop.md, "The run's end"): back in
## the hub, each player's end panel over their own view, with the run's stats and the party's best.
##
## Shots: one player back after a won run (`run_end_victory`) and after a lost one (`run_end_defeat`),
## and after a lost chamber run, named by its line (`run_end_chambers`; docs/milestones/chamber-runs.md, CH4);
## two players back after a lost run, two panels, each its own quarter (`run_end_two`). The runs are
## played from the hub's stone; what the tally would have counted in a longer run is put in its
## counters, then the run ends the game's own way (the portal home taken, everyone down). The won run
## downed the Old Broom (put in Progression's facts, meta progression MP5) and took its pile and the
## Bound Three's (15 and 8, told as Rewards tells a pile taken, `dust_taken`, MP5b), so its panel has
## the meta line: the Runedust taken and the deed done; a lost run took one elite's pile (5), kept.

var _input: Node = null
var _flow: Node = null
var _hud: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Run"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_hud = root.get_node("Hud")
	_events = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	if not await _round([0], true, "run_end_victory"):
		return
	if not await _round([0], false, "run_end_defeat"):
		return
	var usual: StringName = _flow.get("run_id_to_play")
	_flow.set("run_id_to_play", &"chambers")
	if not await _round([0], false, "run_end_chambers"):
		return
	_flow.set("run_id_to_play", usual)
	_input.call("add_virtual_device", 1)
	await settle(10)
	if not await _round([0, 1], false, "run_end_two"):
		return
	_flow.call("stop_run")
	await settle(3)


## From the hub: a run from the stone for `seats`, its tally fed, its end (won or lost), back in the
## hub with the panels up: the shot `name`.
func _round(seats: Array, victory: bool, name: String) -> bool:
	_events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _wizards_there(seats), 900):
		fail("the hub did not start for %s" % name)
		return false
	await settle(10)
	_hud.call("close_ends")
	await settle(10)
	var stone: Rect2 = HubRules.area_of((root.get_node("Registry").call("get_resource", &"rooms", &"hub") as RoomBase).places(), HubRules.ROLE_RUN_START)
	for seat: int in seats:
		Actor.set_place_of(_flow.call("get_wizard", seat) as Node2D, stone.get_center() + Vector2(-8.0 + 16.0 * seat, 0.0))
	await settle(4)
	_events.emit_signal("run_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"run" and _flow.get("state") == 1 and _wizards_there(seats), 900):
		fail("the run did not start for %s" % name)
		return false
	await settle(20)
	_feed(seats)
	if victory:
		(root.get_node("Progression").get("facts") as RunFacts).boss_down(&"old_broom")
		_events.dust_taken.emit(0, 15)
		_events.dust_taken.emit(0, 8)
		_flow.call("_take_portal_home")
	else:
		_events.dust_taken.emit(seats.back(), 5)
		for seat: int in seats:
			var wizard := _flow.call("get_wizard", seat) as Actor
			wizard.health.take(wizard.health.max_health)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.get("state") == 1 and _wizards_there(seats), 900):
		fail("the party did not come back to the hub for %s" % name)
		return false
	if not await wait_for(func() -> bool: return bool(_hud.call("get_end_panel", 0).call("is_open")) and not bool(_hud.call("get_end_panel", 0).call("is_moving")), 300):
		fail("no end panel for %s" % name)
		return false
	await settle(20)
	await shot(name)
	return true


func _wizards_there(seats: Array) -> bool:
	for seat: int in seats:
		if _flow.call("get_wizard", seat) == null:
			return false
	return true


## What a run played would have counted (the tally's numbers, put straight in: the events that
## count them are heard by other areas too): by seat, foes downed, damage dealt and taken, coins
## gathered and spent, cards picked up, merges, rooms cleared, times downed.
func _feed(seats: Array) -> void:
	var numbers: Array = [[14, 1460, 210, 38, 25, 6, 1], [9, 1830, 96, 31, 40, 4, 2]]
	var tally: RunTally = root.get_node("Run").get("tally") as RunTally
	for seat: int in seats:
		var own: Array = numbers[seat % numbers.size()]
		for stat in 7:
			tally.add(seat, stat, float(own[stat]))
		tally.add(seat, RunTally.Stat.ROOMS, 7.0)
