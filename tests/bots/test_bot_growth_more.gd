extends "res://tests/bots/test_bot_growth.gd"
## Bots keep up, over another run (tests/bots/test_bot_growth.gd, split in two on 2026-12-11 so each
## file stays well under the unit runner's 900 s a file): four bots play the crypt run of seed 3 to its
## boss's room (about 539 game seconds), and their builds have grown and a bot has merged by then.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy


func _run_seeds() -> Array[int]:
	return [3] as Array[int]
