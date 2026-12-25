extends "res://tests/support/suite.gd"
## Whose turn it is among the souls sharing one staff (`SoulTurns`, gameplay/actor/soul_turns.gd; the
## owner, 2026-12-04): the soul that cast longest ago or never goes first, each later one SOUL_GRACE
## seconds of a ready staff behind it, hand by hand.

const GRACE: float = SoulTurns.SOUL_GRACE


func test_the_soul_that_cast_longest_ago_or_never_goes_first() -> void:
	var turns := SoulTurns.new()
	for soul in [11, 12, 13, 14]:
		turns.took(0, soul, 0)
	check_equal(turns.wait(0, 11), 0.0, "the oldest caster at once")
	check(is_equal_approx(turns.wait(0, 12), GRACE), "the next one grace behind")
	check(is_equal_approx(turns.wait(0, 14), 3.0 * GRACE), "the last caster last")
	check_equal(turns.wait(0, 99), 0.0, "a soul that never cast at once")
	turns.step(0, true, GRACE * 2.0)
	check(is_equal_approx(turns.wait(0, 14), GRACE), "the staff stood ready: the wait shrinks")
	turns.step(0, false, 0.5)
	check(is_equal_approx(turns.wait(0, 14), 3.0 * GRACE), "a busy staff counts no ready time")


func test_a_cast_puts_the_soul_last_and_the_oldest_falls_off() -> void:
	var turns := SoulTurns.new()
	for soul in [11, 12, 13, 14]:
		turns.took(0, soul, 0)
	turns.took(0, 11, 0)
	check_equal(turns.wait(0, 12), 0.0, "12 is the oldest now")
	check(is_equal_approx(turns.wait(0, 11), 3.0 * GRACE), "11 last")
	check_equal(turns.last_caster(0), 11, "11 cast last")
	turns.took(0, 20, 0)
	check_equal(turns.wait(0, 12), 0.0, "12 fell off the list: as one that never cast")
	check(is_equal_approx(turns.wait(0, 20), 3.0 * GRACE), "the new one last")


func test_hands_keep_their_own_turns_and_clear() -> void:
	var turns := SoulTurns.new()
	turns.took(0, 11, 0)
	turns.took(0, 12, 0)
	check_equal(turns.wait(1, 12), 0.0, "another hand's turns are its own")
	turns.clear(0)
	check_equal(turns.wait(0, 12), 0.0, "cleared: everyone first")
	check_equal(turns.last_caster(0), -1, "and nobody cast last")
