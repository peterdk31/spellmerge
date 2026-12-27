extends "res://tests/support/suite.gd"
## The benchmark's rows at the wizard himself (bench/play_frames_runner.gd): he stands from the start, in the phase the
## row is named for, and stays: his trial's own bosses fall by themselves.

const RunnerScript := preload("res://bench/play_frames_runner.gd")
const WIZARD: EnemyBase = preload("res://content/bosses/wizard/wizard.tres")
const TRIAL: RunDefinition = preload("res://content/runs/wizard_trial.tres")


func test_each_row_is_at_the_phase_it_is_named_for() -> void:
	var phases: Dictionary[String, String] = {"4p wizard night web": "the wizard: the night", "4p wizard everyone web": "the wizard: Everyone"}
	var found: int = 0
	for row: Dictionary in RunnerScript.play_rows():
		if not phases.has(row["label"]):
			continue
		found += 1
		check_equal(row["run"], TRIAL.id, "his trial")
		check_equal(row["first_foe"], WIZARD.id, "he stands first")
		check_equal(WIZARD.phases[row["boss_phase"]].profile.name, phases[row["label"]], row["label"])
	check_equal(found, phases.size(), "both rows are there")


func test_he_stands_alone_and_does_not_fall_by_himself() -> void:
	var run := TRIAL.duplicate(true) as RunDefinition
	check(run.bosses_fall and run.last_foe == WIZARD.id, "the trial itself: its bosses fall, and he comes last")
	RunnerScript.put_first(run, WIZARD.id)
	check_equal(run.biomes[0].kinds[0].foes, [WIZARD.id] as Array[StringName], "he is the room's boss")
	check_equal(run.last_foe, &"", "nobody after him")
	check(not run.bosses_fall, "and he does not fall by himself")
