extends "res://tests/support/suite.gd"
## The "Simulation thread" setting's choice at a start (core/settings/sim_thread_setting.gd): on by
## default for players (the owner, 2026-12-14), one thread under a test script unless asked, and the
## argument always wins.


func test_on_by_default() -> void:
	check(SimThreadSetting.DEFAULT, "on by default (the owner, 2026-12-14)")
	check(SimThreadSetting.start_choice(PackedStringArray(), false, SimThreadSetting.DEFAULT), "a player's game with nothing saved runs it")


func test_the_saved_choice_is_a_players() -> void:
	check(not SimThreadSetting.start_choice(PackedStringArray(), false, false), "saved off: one thread")
	check(SimThreadSetting.start_choice(PackedStringArray(), false, true), "saved on: threaded")


func test_one_thread_under_a_test_script_unless_asked() -> void:
	check(not SimThreadSetting.start_choice(PackedStringArray(), true, true), "a script's game ignores the default and the save")
	check(SimThreadSetting.start_choice(PackedStringArray(["--sim-thread"]), true, false), "asked: threaded")
	check(SimThreadSetting.start_choice(PackedStringArray(["--sim-thread=on"]), true, false), "asked with =on: threaded")


func test_the_argument_wins() -> void:
	check(not SimThreadSetting.start_choice(PackedStringArray(["--sim-thread=off"]), false, true), "off asked over a saved on")
	check(not SimThreadSetting.start_choice(PackedStringArray(["--sim-thread", "--sim-thread=off"]), false, true), "the last argument wins")
