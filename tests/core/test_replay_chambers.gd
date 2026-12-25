extends "res://tests/support/suite.gd"
## A chamber run (docs/milestones/chamber-runs.md, CH1d) through a replay: two bots vote at the start
## room's doors and go on to the next room, recorded, and the replay gives the same state hash in every
## area at every tick, votes, count and move included (tests/core/test_replay_game.gd has the game's own run).
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const ReplayRun := preload("res://tests/support/replay_run.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
## Ticks recorded and played: the walk to a door, the count, the move and the next room's start.
const TICKS: int = 600


func test_a_chamber_run_of_bots_replays_tick_for_tick_through_a_vote() -> void:
	var run := ReplayRun.new(tree)
	run.ticks = TICKS
	run.run_id = ChamberMaps.RUN
	var recorded := Desync.new()
	var replay: Replay = await run.record(&"play_requested", 2, 0, recorded)
	var doors: ChamberDoors = root.get_node("Flow").get(&"chamber_doors") as ChamberDoors
	check(doors.is_on() and doors.room > 0, "the bots voted and went on to the next room (room %d)" % doors.room)
	var played := Desync.new()
	if replay != null:
		await run.play(replay, 2, played)
	for problem: String in run.problems:
		check(false, problem)
	check_equal(played.hashes.size(), TICKS, "the replay played every tick")
	check_equal(Desync.first_parting(recorded, played), -1, "the same at every tick")
	await run.fresh()
