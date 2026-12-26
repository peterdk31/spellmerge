extends "res://tests/support/suite.gd"
## The platform runner's runs (tests/platforms/replay_hashes_runner.gd): told of the tick's thread
## where the game steps on one, so a tick is hashed between ticks. Not told, each hash was read while
## the thread stepped the next tick: a replay parted from its own recording, or the build crashed.

const Runner := preload("res://tests/platforms/replay_hashes_runner.gd")

var _was: bool = false


func before_each() -> void:
	_was = SimThreadSetting.at_start()


func after_each() -> void:
	SimThreadSetting.take(_was)


func test_its_runs_step_as_the_game_does() -> void:
	for on: bool in [true, false]:
		SimThreadSetting.take(on)
		check_equal(Runner.made_run(tree, 1, true).threaded, on and SimThreadSetting.shown(), "the run is threaded as the game is (%s)" % on)
