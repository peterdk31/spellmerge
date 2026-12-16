extends "res://tests/support/suite.gd"
## `core/save` (`SaveFile`): flags and stats are written at once, and two saves on the same path do
## not wipe out each other's writes (Flow and Run each hold one).
const SAVE_PATH: String = "user://test_save_file.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


func after_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


func test_a_flag_is_kept() -> void:
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check(save.is_new(), "a new save")
	check(save.set_flag(&"intro_seen"), "the flag is written")
	check(not save.is_new(), "a flag makes it old")
	check(SaveFile.new(SAVE_PATH).has_flag(&"intro_seen"), "the flag is read back")


func test_two_saves_on_one_path_keep_each_others_writes() -> void:
	var first: SaveFile = SaveFile.new(SAVE_PATH)
	var second: SaveFile = SaveFile.new(SAVE_PATH)
	second.record_run("The Crypt", 3, false)
	first.set_flag(&"intro_seen")
	var third: SaveFile = SaveFile.new(SAVE_PATH)
	check(third.has_flag(&"intro_seen"), "the flag survives the other save's run")
	check_equal(third.runs(), 1, "the run survives the flag")
	second.record_run("The Crypt", 1, true)
	check(SaveFile.new(SAVE_PATH).has_flag(&"intro_seen"), "a later run keeps the flag")


func test_runs_count_and_the_best_is_kept() -> void:
	var save: SaveFile = SaveFile.new(SAVE_PATH)
	check_equal([save.runs(), save.wins(), save.best_rooms(), save.best_place(), save.played_at()], [0, 0, 0, "", 0], "nothing before a run")
	save.record_run("The Crypt", 4, false)
	save.record_run("The Crypt", 2, true)
	var again: SaveFile = SaveFile.new(SAVE_PATH)
	check_equal(again.runs(), 2, "two runs")
	check_equal(again.wins(), 1, "one won")
	check_equal(again.best_rooms(), 4, "the best is the most rooms")
	check_equal(again.best_place(), "The Crypt", "with its place")
	check(again.played_at() > 0, "played")


func test_a_path_outside_user_is_refused() -> void:
	var save: SaveFile = SaveFile.new("res://not_here.cfg")
	check_equal(save.path, "", "kept in memory only")
	check(not save.set_flag(&"intro_seen"), "and its writes fail")


func test_the_meta_and_the_rest_keep_each_others_writes() -> void:
	var keeper: SaveFile = SaveFile.new(SAVE_PATH)
	var run: SaveFile = SaveFile.new(SAVE_PATH)
	check(keeper.add_runedust(12), "dust written")
	check(run.set_flag(&"world_lower_vaults"), "a flag written")
	check(keeper.add_meta_id(SaveMeta.ISLETS, &"scribe_islet"), "an islet written")
	run.record_run("The Crypt", 2, false)
	var again: SaveFile = SaveFile.new(SAVE_PATH)
	check(again.has_flag(&"world_lower_vaults"), "the flag survives the meta")
	check_equal(again.runs(), 1, "the run survives the meta")
	check_equal(again.meta().runedust, 12, "the dust survives the flag and the run")
	check(again.meta().has(SaveMeta.ISLETS, &"scribe_islet"), "the islet survives the run")
