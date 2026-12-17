extends "res://tests/support/suite.gd"
## What many black holes cost a step (the owner, 2026-12-16: "When firing many bhs at the same time
## using +3 (a lot) and on hit Penta bh etc.. they slow the game down to a halt"): four casters with
## three +3s on a black hole whose hits open a Penta of black holes, cast into a crowd until the most
## holes are open (SpellLimits.WELLS_MOST, and the ones still bursting), then the holes' step
## (`CarrierBlackHole.step`) timed against the GDScript reference (tests/support/wall_clock.gd). Its
## passes over pairs of holes (merging, H10; their pull on one another, H11) read each hole's shot once
## a step (`_read_rows`), so a pair is arithmetic, not calls: walking the pairs with a call each, as it
## did, was about 1.7 times this. Real time is read here, in a test, never in the game.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const WallClock := preload("res://tests/support/wall_clock.gd")

const STEP: float = 1.0 / 60.0
const STAFF: Array = [&"plus_three", &"plus_three", &"plus_three", &"on_hit", &"black_hole", &"penta", &"black_hole"]
const CASTERS: int = 4
const CROWD: int = 40
## Steps played before the step is timed (each caster casting every CAST_EVERY), and the step's runs.
const WARM: int = 150
const CAST_EVERY: int = 30
const REPEATS: int = 30
## In GDScript references (tests/support/wall_clock.gd). The step measured 0.097 to 0.110 of its
## reference with 16 holes (the pairs walked with a call each: 0.177), on a 4-core container beside
## other work, 2026-12-16; this is 0.10 times the usual slack of 1.5.
const HOLES_BUDGET_REFERENCES: float = 0.15

var _arena: ArenaScript = null


func after_each() -> void:
	if _arena != null:
		_arena.free_all()
		_arena = null


func test_the_holes_step_is_within_its_budget() -> void:
	_arena = ArenaScript.new(root)
	_arena.projectiles.set_cap(6000)
	for caster in CASTERS:
		_arena.place_caster(caster, Vector2(100.0, 80.0 + 60.0 * caster))
		_arena.install_cards(caster, 0, STAFF)
	for i in CROWD:
		_arena.add_imp(Vector2(140.0 + (i % 8) * 24.0, 60.0 + (i / 8) * 40.0), 1.0e9)
	var holes: CarrierBlackHole = CarrierBlackHole.of(_arena.spells)
	for step in WARM:
		if step % CAST_EVERY == 0:
			for caster in CASTERS:
				_arena.projectiles.set_anchor(caster, _arena._casters[caster])
				_arena.spells.press_staff(caster, 0, _arena._casters[caster], Vector2.RIGHT, 1.0e9)
		_arena.run(STEP)
	check(holes.hole_count() >= SpellLimits.WELLS_MOST, "the most holes are open (%d)" % holes.hole_count())
	# A step of no time: every pass runs (the pairs, each hole's pull and well), and nothing moves on.
	var cost: WallClock.Timed = WallClock.against(func() -> void: holes.step(0.0), WallClock.gdscript_reference, REPEATS)
	print("BUDGET: the holes' step, %d holes: %d us (%.3f GDScript references)" % [holes.hole_count(), cost.work_usec, cost.multiple])
	check(cost.multiple <= HOLES_BUDGET_REFERENCES, "the holes' step within %.2f GDScript references (%.3f)" % [HOLES_BUDGET_REFERENCES, cost.multiple])
