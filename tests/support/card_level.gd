extends RefCounted
## The card level the tests that play every card play them at (run loop RL6a, docs/milestones/
## run-loop.md, "Tests": `test_card_rules.gd` and `test_content_determinism.gd` at each level). The level
## is the environment's `CARD_LEVEL` (1 to 3; unset or anything else: 1, every card as it drops), so the
## same test runs at each level without a list of its own:
##
##     CARD_LEVEL=2 godot --headless --path . --script res://tests/support/run.gd -- res://tests/core/test_card_rules.gd
##
## `begin` sets `StaffCompiler.test_level` (every card read at that level, whatever its slot's) and
## starts the Caster's caches over, so no staff compiled at another level is found; `end` puts both back.

## The environment variable the level is read from.
const VARIABLE: String = "CARD_LEVEL"


## The level asked for: CARD_LEVEL when it is a level (1 to 3), else 1.
static func asked() -> int:
	var text: String = OS.get_environment(VARIABLE)
	if not text.is_valid_int():
		return CardLevels.FIRST
	var level: int = text.to_int()
	return level if level >= CardLevels.FIRST and level <= CardLevels.TOP else CardLevels.FIRST


## Play every card at the level asked for, from now on (a test's `before_each`).
static func begin() -> void:
	var level: int = asked()
	StaffCompiler.test_level = level if level > CardLevels.FIRST else 0
	Caster._cache.clear()
	Caster._trials.clear()


## Every card at its slot's level again (a test's `after_each`).
static func end() -> void:
	StaffCompiler.test_level = 0
	Caster._cache.clear()
	Caster._trials.clear()
