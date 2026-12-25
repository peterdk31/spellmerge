extends "res://tests/support/suite.gd"
## A Spellmerger's looks (docs/milestones/run-loop.md, RL6b; gameplay/feel/special_room_looks.gd): its
## stone comes in by the stages as its room opens and goes with its world, kept through a restore that
## says it again; a merge plays its stepped stages (the two copies drawn into one, the ring, the hold,
## the sink, at least 3 frames each change) and goes; four merges at once each play their own.

const EventsScript := preload("res://core/events/events.gd")
const LooksScript := preload("res://gameplay/feel/special_room_looks.gd")

var _bus: EventsScript
var _looks: LooksScript


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = LooksScript.new()
	root.add_child(_looks)
	own(_looks)
	_looks.bind(_bus)


func test_the_stone_comes_in_and_goes_with_its_world() -> void:
	_bus.merger_shown.emit(3, Vector2(100, 80), true)
	check_equal(_looks.stones(), 1, "its stone drawn")
	_looks._process(1.0 / 60.0)
	_bus.merger_shown.emit(-1, Vector2.ZERO, false)
	_bus.merger_shown.emit(3, Vector2(100, 80), true)
	_looks._process(1.0 / 60.0)
	check_equal(_looks.stones(), 1, "forgotten and said again (a restore): kept")
	_bus.merger_shown.emit(-1, Vector2.ZERO, false)
	_looks._process(1.0 / 60.0)
	check_equal(_looks.stones(), 0, "forgotten and not said again: gone")


func test_a_merge_plays_its_stages_and_goes() -> void:
	_bus.card_merged.emit(0, &"bolt", 2, 15, Vector2(100, 80))
	check_equal(_looks.merges(), 1, "the merge plays")
	var stages: Array[int] = []
	var frames: int = 0
	while _looks.merges() > 0 and frames < 200:
		var stage: int = _looks.merge_stage(0)
		if stages.is_empty() or stages.back() != stage:
			stages.append(stage)
		_looks._process(1.0 / 60.0)
		frames += 1
	var whole: int = LooksScript.merge_stages()
	check_equal(stages.size(), whole, "every stage shown, one after another")
	check(LooksScript.MERGE_OFFSETS.size() >= 3, "the copies drawn together over 3 stages at least")
	check(LooksScript.MERGE_FRAMES >= 1.0 and frames >= whole * int(LooksScript.MERGE_FRAMES), "each stage held its frames (%d)" % frames)
	for at in range(1, LooksScript.MERGE_OFFSETS.size()):
		check(LooksScript.MERGE_OFFSETS[at] < LooksScript.MERGE_OFFSETS[at - 1], "each stage nearer")
	check_equal(_looks.merges(), 0, "then it goes")


func test_four_merges_at_once_each_play() -> void:
	for seat in 4:
		_bus.card_merged.emit(seat, &"bolt", 2, 15, Vector2(100, 80))
	check_equal(_looks.merges(), 4, "four merges playing")
	_looks.play_merges(LooksScript.MERGE_FRAMES * 2.0)
	for at in 4:
		check_equal(_looks.merge_stage(at), 2, "merge %d on its own stage" % at)
