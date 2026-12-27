extends "res://tests/support/suite.gd"
## Tests for what a playtest says a boss's phases cost the wizards (tests/bots/boss_tally.gd): the boss's
## blows and the rest's apart, by the phase they fell in, and never a wizard's own.

const BossTallyScript := preload("res://tests/bots/boss_tally.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")


func after_each() -> void:
	(root.get_node("Flow") as FlowScript).stop_run()
	root.get_node("PlayerInput").call("leave", 0)
	await commands_applied()


func test_each_phase_keeps_its_own() -> void:
	var flow := root.get_node("Flow") as FlowScript
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	check(flow.start_run(0), "a run starts")
	var wizard := flow.get_wizard(0) as Actor
	var tally := BossTallyScript.new()
	tally._actors = root.get_node("Actors") as BossTallyScript.ActorsScript
	var boss := Actor.new()
	boss.phases = Phases.new()
	tally._boss = boss
	var none: Array[Actor] = []
	tally.enter(none)
	for tick in 120:
		tally.step()
	tally._on_damage_dealt(wizard.id, wizard, 50.0, Vector2.ZERO)
	tally._on_damage_dealt(-1, wizard, 6.0, Vector2.ZERO)
	boss.phases.current = 0
	for tick in 60:
		tally.step()
	tally._on_damage_dealt(-1, wizard, 9.0, Vector2.ZERO)
	var lines: PackedStringArray = tally.phase_lines()
	check_equal(lines.size(), 2, "a line a phase")
	check(lines[0].begins_with("boss phase 1: 2 s") and lines[0].contains("6 to the rest (180 a minute)"), "the first, the wizard's own spell left out: %s" % lines[0])
	check(lines[1].begins_with("boss phase 2: 1 s") and lines[1].contains("9 to the rest (540 a minute)"), "the second: %s" % lines[1])
	tally.enter(none)
	check(tally.phase_lines().is_empty(), "the next boss's fight begins with none")
	boss.phases.free()
	boss.free()
