extends "res://tests/support/suite.gd"
## The line that says what a benchmark ran on (bench/ran_on.gd).

const RanOnScript := preload("res://bench/ran_on.gd")


func test_the_line_names_the_hardware() -> void:
	check_equal(RanOnScript.describe(" Some CPU 3000 ", 4, 17179869184), "ran on: processor Some CPU 3000, 4 cores, memory 16.0 GB", "all known")


func test_what_is_not_told_is_unknown() -> void:
	check_equal(RanOnScript.describe("", 8, -1), "ran on: processor unknown, 8 cores, memory unknown", "neither name nor memory")


func test_this_machine_has_a_line() -> void:
	check(RanOnScript.line().contains(" %d cores" % OS.get_processor_count()), "this machine's cores are in its line")
