extends "res://tests/bots/test_bot_growth.gd"
## Bots keep up, over another run (tests/bots/test_bot_growth.gd, split again on 2026-12-22 so each file stays
## well under the unit runner's 900 s a file): four bots play the crypt run of seed 1 to its boss's room (about
## 363 game seconds), and their builds have grown by then. Nobody merges in this run, and nobody did while it
## shared a file with 0x2468_ace0, whose merges stood for both; the other two files hold that each on its own.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy


func _run_seeds() -> Array[int]:
	return [1] as Array[int]


func _merges() -> bool:
	return false
