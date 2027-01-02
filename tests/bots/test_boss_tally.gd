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
	flow.run_id_to_play = RunKinds.WORLD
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
	tally._on_lost(wizard, 50.0, wizard, false)
	tally._on_lost(wizard, 6.0, null, false)
	boss.phases.current = 0
	for tick in 60:
		tally.step()
	tally._on_lost(wizard, 9.0, null, false)
	var lines: PackedStringArray = tally.phase_lines()
	check_equal(lines.size(), 2, "a line a phase")
	check(lines[0].begins_with("boss phase 1: 2 s") and lines[0].contains("6 to the rest (180 a minute)"), "the first, the wizard's own spell left out: %s" % lines[0])
	check(lines[1].begins_with("boss phase 2: 1 s") and lines[1].contains("9 to the rest (540 a minute)"), "the second: %s" % lines[1])
	tally.enter(none)
	check(tally.phase_lines().is_empty(), "the next boss's fight begins with none")
	boss.phases.free()
	boss.free()


func test_a_half_is_the_boss_and_its_phase_goes_on() -> void:
	var tally := BossTallyScript.new()
	var whole := Actor.new()
	whole.phases = Phases.new()
	whole.phases.current = 0
	var half := Actor.new()
	half.half_of = whole
	var data := EnemyBase.new()
	data.stagger = &"boss"
	whole.data = data
	half.data = data
	# The half stands last, called as an add, as the Shears cut in two stand it.
	half.is_add = true
	tally._on_enemy_standing(whole)
	tally._on_enemy_standing(half)
	var none: Array[Actor] = []
	tally.enter(none)
	for tick in 60:
		tally.step()
	tally._on_lost(null, 4.0, whole, false)
	tally._on_lost(null, 3.0, half, true)
	check(tally.phase_lines()[1].contains("lost 7 to it (420 a minute), 0 to the rest"), "both halves are the boss, a burn of its too, in the whole's phase: %s" % tally.phase_lines()[1])
	half.free()
	whole.phases.current = 1
	for tick in 60:
		tally.step()
	tally._on_lost(null, 8.0, whole, false)
	check(tally.phase_lines().size() == 3 and tally.phase_lines()[2].begins_with("boss phase 3: 1 s, the wizards lost 8 to it"), "the half gone, the fight goes on with the boss: %s" % tally.phase_lines()[-1])
	whole.phases.free()
	whole.free()
	tally._on_lost(null, 5.0, null, false)
	check(tally.phase_lines()[2].contains("5 to the rest"), "what is lost once it is gone counts in its last phase: %s" % tally.phase_lines()[2])
	check(tally.phase_lines()[0].contains("0 to the rest"), "and not in its first")
