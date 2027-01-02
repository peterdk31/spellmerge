extends "res://tests/support/suite.gd"
## Tests for what a playtest's wizards really lose (tests/bots/wounds.gd): a hit's loss to who dealt it, a
## burn's quiet ticks to who lit it, and nothing for a heal, a hit that took nothing or a health measured anew.

const WoundsScript := preload("res://tests/bots/wounds.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")


func after_each() -> void:
	(root.get_node("Flow") as FlowScript).stop_run()
	root.get_node("PlayerInput").call("leave", 0)
	await commands_applied()


func test_hits_and_quiet_burns() -> void:
	var flow := root.get_node("Flow") as FlowScript
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	flow.run_id_to_play = RunKinds.WORLD
	check(flow.start_run(0), "a run starts")
	var wizard := flow.get_wizard(0) as Actor
	var wizards: Array[Actor] = [wizard]
	var events: EventBus = EventBus.of(root)
	var combat: Node = root.get_node("Combat")
	var wounds := WoundsScript.new()
	wounds.hear(events, root.get_node("Actors") as WoundsScript.ActorsScript)
	var told: Array = []
	wounds.lost.connect(func(_who: Actor, amount: float, by: Actor, burnt: bool) -> void: told.append([amount, by, burnt]))
	wounds.step(wizards)
	wizard.health.take(7.0)
	events.hit_landed.emit(-1, wizard, 9.0, Vector2.ZERO, &"shot", 0, &"bolt")
	wounds.step(wizards)
	check_equal(told, [[7.0, null, false]], "a hit takes what the health lost, not what it was worth")
	told.clear()
	wizard.health.heal(7.0)
	events.hit_landed.emit(-1, wizard, 5.0, Vector2.ZERO, &"shot", 0, &"bolt")
	wizard.health.rescale(50.0)
	wizard.health.rescale(100.0)
	wounds.step(wizards)
	check(told.is_empty(), "no loss in a heal, a hit that took nothing, a health measured anew: %s" % [told])
	# A burn of its own, by the game's own rules: Combat tells nobody of its ticks.
	var before: float = wizard.health.health
	check(combat.call("apply_status", wizard.id, wizard, &"burn", 3.0, 10.0), "it burns")
	for tick in 90:
		await process_frame
		wounds.step(wizards)
	var burnt: float = 0.0
	for loss: Array in told:
		check(loss[1] == wizard and loss[2], "each tick by who lit it: %s" % [loss])
		burnt += loss[0]
	check(burnt > 0.0, "the burn's ticks are told")
	check(absf(burnt - (before - wizard.health.health)) < 0.01, "all of them: %s" % burnt)


func test_a_wizard_gone_is_watched_no_more() -> void:
	var wounds := WoundsScript.new()
	var body := Actor.new()
	body.health = Health.new()
	var bodies: Array[Actor] = [body]
	wounds.step(bodies)
	check_equal(wounds._watched.size(), 1, "watched")
	body.health.free()
	body.free()
	var none: Array[Actor] = []
	wounds.step(none)
	check(wounds._watched.is_empty(), "freed as a run ends: let go of, with no error")
