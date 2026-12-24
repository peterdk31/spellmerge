extends "res://tests/support/suite.gd"
## When a playtest tells that no bot gets anywhere (tests/bots/standstill.gd): after a minute, again each
## minute, with bots in a fight or pacing to and fro; never while one of them gets somewhere.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const StandstillScript := preload("res://tests/bots/standstill.gd")

var _world: Fixture


func before_each() -> void:
	super.before_each()
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()
	super.after_each()


## The ticks at which it told of two wizards over `ticks` ticks, the first moved each tick by `move`
## (its place from the tick's number); with `down` the second is downed and crawls away, and with
## `all_down` the first is downed too.
func _told(ticks: int, move: Callable, down: bool = false, all_down: bool = false) -> Array[int]:
	var wizards: Array[Actor] = [_world.actor(Vector2.ZERO, [&"health"]), _world.actor(Vector2(500.0, 0.0), [&"health"])]
	wizards[1].set_down(down)
	wizards[0].set_down(all_down)
	var watch := StandstillScript.new()
	var out: Array[int] = []
	for tick in ticks:
		wizards[0].set_local_place(move.call(tick))
		if down:
			wizards[1].set_local_place(Vector2(500.0 + tick, 0.0))
		var lines: PackedStringArray = watch.lines(wizards, func(seat: int) -> String: return "wants %d" % seat, tick)
		if not lines.is_empty():
			out.append(tick)
			check_equal(lines.size(), 3, "the run's line and each bot's")
			check(lines[1].contains("P1") and lines[1].contains("wants 0") and lines[2].contains("wants 1"), "each says what it wants: %s" % [lines])
	return out


func test_bots_standing_still_are_told_each_minute() -> void:
	check_equal(_told(8000, func(_tick: int) -> Vector2: return Vector2.ZERO), [3600, 7200] as Array[int], "told at one minute and at two")


func test_a_bot_pacing_to_and_fro_gets_nowhere() -> void:
	check_equal(_told(4000, func(tick: int) -> Vector2: return Vector2(tick % 70, 0.0)), [3600] as Array[int], "told")


func test_a_bot_getting_somewhere_is_no_standstill() -> void:
	check_equal(_told(8000, func(tick: int) -> Vector2: return Vector2(tick, 0.0)), [] as Array[int], "not told")


func test_a_downed_teammate_is_part_of_a_standstill() -> void:
	check_equal(_told(4000, func(_tick: int) -> Vector2: return Vector2.ZERO, true), [3600] as Array[int], "told")


func test_a_party_all_down_is_no_standstill() -> void:
	check_equal(_told(4000, func(_tick: int) -> Vector2: return Vector2.ZERO, true, true), [] as Array[int], "not told")
