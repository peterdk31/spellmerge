extends "res://tests/support/suite.gd"
## The lane of a body that strikes with itself (`StaffBase.lands_itself`; gameplay/feel/lanes.gd): it is gone as the body
## comes down on it, before its cast leaves, and in no jump; any other's stays until its cast leaves.

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const LanesScript := preload("res://gameplay/feel/lanes.gd")
const STEP: float = 1.0 / 60.0
const WIND: float = 0.95
## How long before its cast leaves a blow that lands is down, at least (s).
const DOWN: float = 0.045

var _arena: ArenaScript


func before_each() -> void:
	_arena = ArenaScript.new(root)
	_arena.place_caster(0, Vector2(60.0, -40.0))


func after_each() -> void:
	_arena.free_all()


## How long before its cast left the lane of a hammer was gone (s; 0: it was there to the last).
func _gone_before(lands_itself: bool) -> float:
	var staff: StaffBase = ArenaScript.plain_staff(1)
	staff.wind_up = WIND
	staff.lands_itself = lands_itself
	_arena.spells.install_staff(0, 0, _arena.spells.compile_staff([&"hammer"] as Array[StringName], staff, 1.0, -1, PackedInt32Array(), [] as Array[RelicBase], true))
	_arena.spells.set_aim(0, Vector2(74.0, -40.0), Vector2.RIGHT, Vector2(60.0, -40.0))
	check(_arena.cast(0, 0, Vector2.RIGHT), "it winds up")
	var lanes := own(LanesScript.new()) as LanesScript
	root.add_child(lanes)
	lanes.spells = _arena.spells
	lanes.play(0, _arena.spells.current_tag(0, 0), WIND, Color.WHITE, 1.0, Vector3.INF, -1.0, TelegraphLanes.Kind.BOSS)
	var gone: float = -1.0
	var closes: int = 0
	var left: float = 0.0
	while _arena.spells.is_winding(0, 0):
		lanes.step(STEP)
		left += STEP
		closes += 1 if lanes.closing_lane_of(0) != Vector2.ZERO else 0
		if lanes.count == 0 and gone < 0.0:
			gone = left
		_arena.run(STEP)
	check(not lands_itself or closes >= LanesScript.END_FRAMES - 1, "it ends in %d frames, not one" % closes)
	return left - gone if gone >= 0.0 else 0.0


func test_the_lane_of_a_body_that_lands_is_gone_before_it() -> void:
	var early: float = _gone_before(true)
	check(early >= DOWN, "gone %.2f s before its cast leaves" % early)
	check(early <= LanesScript.LANDS_EARLY, "and not long before")


func test_any_other_stays_until_its_cast_leaves() -> void:
	check_equal(_gone_before(false), 0.0, "there to the last")
