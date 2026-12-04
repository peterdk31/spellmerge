extends SceneTree
## Balance probe for checkpoint C1: fighter bots play the run's first fight (the first fight
## room of the crypt's biome, which they travel to from the start room) with 1, 2, 3 and
## 4 players, one run after the other, and print a `BALANCE:` line per run (game
## seconds from the run's start to the fight's clear, health lost, wizards downed, casts). The fight is sized for four
## players (docs/milestones/M1-core-loop.md), so this is how "alone" and "with four"
## are compared from data.
##
## Gates, deliberately loose (the numbers are for people to read, not to pass):
##  - every run measures something: at least one game second and one cast (a run that clears at once
##    played nothing: the start room holds no fight and is cleared as it is entered, since the
##    biome run of 2026-11-19, CB8; only a fight room's clear counts, as in the 4-bot test),
##  - every run clears the room within TIME_LIMIT game seconds, or a wizard is
##    downed (a lost room restarts by itself, which is not a clear).
## Who gets downed is only reported: the bots play in real (scaled) time when the game is not run
## at fixed frames (`--fixed-fps`, as the unit test runner does), so the health lost varies from
## run to run and a gate on it could break the daily build. The time is the game's (each frame's
## delta), so a busy machine takes longer, not fewer game seconds.
## Reproducible: each run is recorded (`Frames.record`) under SEED, which deals its map and every roll;
## at `--fixed-fps 60` a run is the same tick by tick. Run it by hand, it is a `SceneTree` runner:
## `godot --headless --fixed-fps 60 --path . --script res://tests/bots/test_room_balance.gd`.
## The numbers are in docs/LOG.md. The runs are room_balance_runner.gd's, loaded once the tree stands,
## never preloaded: a main script's preloads compile before the autoloads, and the bot's scripts
## compiled then are never freed (tests/README.md, "A runner of its own").
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy


func _initialize() -> void:
	# The root joins the scene tree only after _initialize returns: wait one frame.
	await process_frame
	root.add_child((load("res://tests/bots/room_balance_runner.gd") as Script).new() as Node)
