extends "res://tests/support/suite.gd"
## The most one cast of a body and the shots it turned back take from another (`HarmCaps`, `ActorStats.cast_at_most`,
## `returned_at_most`; docs/milestones/wizard-boss.md: "One cast never costs one player more than 35").

const BOSS: int = 7
const PLAYER: int = 0

var _caps: HarmCaps
var _stats: Stats


func before_each() -> void:
	_caps = HarmCaps.new()
	_stats = own(Stats.new()) as Stats
	_stats.cast_at_most = 35.0
	_stats.returned_at_most = 20.0


func _hit(tag: int, amount: float, victim: int = PLAYER) -> float:
	return _caps.left_of(_stats, BOSS, victim, tag, amount)


func test_one_cast_takes_no_more_than_its_most() -> void:
	var tag: int = SpellTag.make(BOSS, 1, 3, 0)
	check_equal([_hit(tag, 15.0), _hit(tag, 15.0), _hit(tag, 15.0), _hit(tag, 15.0)], [15.0, 15.0, 5.0, 0.0], "35 in all")
	check_equal(_hit(SpellTag.make(BOSS, 2, 3, 0), 15.0), 15.0, "another staff's cast is its own")
	check_equal(_hit(tag, 15.0, 1), 15.0, "and so is another player")
	_caps.step(HarmCaps.CAST_SECONDS + 0.01)
	check_equal(_hit(tag, 15.0), 15.0, "the next cast counts anew")


func test_what_it_turned_back_has_a_most_of_its_own() -> void:
	var tag: int = SpellTag.make(PLAYER, 0, 3, 0)
	check_equal([_hit(tag, 500.0), _hit(tag, 9.0), _hit(0, 4.0)], [20.0, 0.0, 0.0], "20, what it set alight too")
	_caps.step(HarmCaps.RETURNED_SECONDS * 0.5)
	check_equal(_hit(tag, 9.0), 0.0, "for all of an answer")
	_caps.step(HarmCaps.RETURNED_SECONDS * 0.5 + 0.01)
	check_equal(_hit(tag, 9.0), 9.0, "then anew")


func test_no_limit_keeps_no_row_and_a_body_gone_takes_its_with_it() -> void:
	_stats.cast_at_most = 0.0
	check_equal(_hit(SpellTag.make(BOSS, 1, 3, 0), 500.0), 500.0, "no limit")
	check(_caps._by.is_empty(), "nothing kept")
	_hit(SpellTag.make(PLAYER, 0, 3, 0), 5.0)
	check_equal(_caps._by.size(), 1, "a row")
	_caps.forget(PLAYER)
	check(_caps._by.is_empty() and _caps._until.is_empty(), "gone with its body")
