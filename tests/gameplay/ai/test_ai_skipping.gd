extends "res://tests/support/suite.gd"
## A staff's next cast that does not serve from where its enemy stands is passed over for the next
## one (gameplay/ai/README.md, "Skipping"; the owner, 2026-12-12: "Skip ahead in its cycle"): a shot
## that carries a wall to its end, with the foe too near for the wall to rise short of it, waits a
## while (`AIBrain.SKIP_AFTER`), then the staff's next cast, a wall raised at hand, is cast instead.
## With the foe far enough the carried wall is cast and nothing is skipped. The skip itself
## (`Caster.skip_cast`) passes the cast as if cast: its delay runs, the cooldown too at the cycle's
## end, nothing leaves and nothing is paid. Real cards, the imp's body, stepped by hand.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

## A carried wall, then a wall at hand: the Rime Staff's wall staff, its casts the other way round.
const CARRIED_THEN_NEAR: Array = ["on_expire", "bolt", "frost", "wall", "frost", "wall"]
## How near the foe stands in a small room: the carried wall would rise past it.
const NEAR: float = 120.0
## A wall raised at hand rises this near its caster; a carried one, far off.
const AT_HAND: float = 80.0

var fx: Fixture
var found: PackedInt32Array = PackedInt32Array()


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(-640.0, -360.0, 1280.0, 720.0))


func after_each() -> void:
	fx.free_all()


func _middle(body: Actor) -> Vector2:
	return body.place() + body.body_offset


## Steps `imp` (the foe kept `off` px to its right each step, as a small room would hold it near, or
## held still at `off` when `follow` is false) until a wall of its own stands (at most `most` steps):
## how far from the imp's middle it rose, or -1.0 for none. `steps` gets the steps it took.
func _first_wall(imp: Actor, off: float, follow: bool, most: int, steps: Array[int] = []) -> float:
	for i in most:
		steps.clear()
		steps.append(i + 1)
		var from: Vector2 = _middle(imp)
		fx.players[0].set_local_place((imp.place() if follow else Vector2.ZERO) + Vector2(off, 0.0))
		fx.run(imp, 1)
		if fx.projectiles.hazards_hurting(imp, found) > 0:
			return fx.projectiles.hazard_position(found[0]).distance_to(from)
	return -1.0


func test_a_carried_wall_with_the_foe_near_is_passed_over_for_the_next_cast() -> void:
	var imp: Actor = fx.staffed_enemy([CARRIED_THEN_NEAR], Vector2.ZERO)
	var sense: CastSense = imp.caster.next_cast_sense(0)
	check(sense != null and sense.drops and sense.drop_walls, "its next cast carries a wall to its shot's end")
	check(AIBrain.lay_window(sense).x > NEAR, "which rises past a foe %d px off: from %s" % [int(NEAR), AIBrain.lay_window(sense)])
	var steps: Array[int] = []
	var at: float = _first_wall(imp, NEAR, true, 60 * 10, steps)
	check(at >= 0.0, "with the foe held near, a wall is raised within ten seconds")
	check(at >= 0.0 and at < AT_HAND, "the next cast's, at hand: %s px off" % at)
	check(float(steps[0]) * Fixture.STEP >= AIBrain.SKIP_AFTER, "only once stuck a while: %s s" % (float(steps[0]) * Fixture.STEP))


func test_with_the_foe_far_enough_the_carried_wall_is_cast() -> void:
	var imp: Actor = fx.staffed_enemy([CARRIED_THEN_NEAR], Vector2.ZERO)
	var sense: CastSense = imp.caster.next_cast_sense(0)
	var off: float = sense.drop_reach + 60.0
	var at: float = _first_wall(imp, off, false, 60 * 10)
	check(at > 200.0, "the carried wall rises far off, nothing skipped: %s px" % at)


func test_a_cast_that_serves_is_never_skipped() -> void:
	# A wall at hand first, then the carried one: the foe near, the first is cast at once.
	var imp: Actor = fx.staffed_enemy([["frost", "wall", "on_expire", "bolt", "frost", "wall"]], Vector2.ZERO)
	var at: float = _first_wall(imp, NEAR, true, 60 * 10)
	check(at >= 0.0 and at < AT_HAND, "the wall at hand: %s px off" % at)


func test_a_skip_passes_the_cast_as_if_cast_but_nothing_leaves_or_is_paid() -> void:
	var imp: Actor = fx.enemy(Fixture.ImpData.scene, Fixture.staffed([CARRIED_THEN_NEAR], 100.0, 0.0, 3.0))
	var number: int = imp.caster.number
	fx.run(imp, 1)
	for i in 60 * 4:
		if imp.caster.cast_ready(0.0, 0):
			break
		fx.spells.call("step", Fixture.STEP)
	check(imp.caster.cast_ready(0.0, 0), "the staff is ready")
	var first: CastSense = imp.caster.next_cast_sense(0)
	var after: CastSense = imp.caster.sense_after_next(0)
	check(first.drops and after != null and not after.drops, "the cast after the carried one is the wall at hand")
	var mana: float = imp.caster.mana_of(0)
	var shots: int = fx.projectiles.get_count()
	check(imp.caster.skip_cast(0), "the carried cast is passed over")
	check(not imp.caster.next_cast_sense(0).drops, "the staff is on its next cast, the wall at hand")
	check(is_equal_approx(imp.caster.mana_of(0), mana), "nothing paid: %s of %s" % [imp.caster.mana_of(0), mana])
	check(fx.projectiles.get_count() == shots, "nothing leaves")
	check(is_equal_approx(fx.spells.cooldown_left(number, 0), first.delay), "its delay runs: %s, %s" % [fx.spells.cooldown_left(number, 0), first.delay])
	check(not imp.caster.skip_cast(0), "a busy staff skips nothing")
	check(imp.caster.sense_after_next(0).drops, "after the last cast, the cycle's first")
	fx.spells.call("step", first.delay + 0.01)
	var last: CastSense = imp.caster.next_cast_sense(0)
	check(imp.caster.skip_cast(0), "the last cast is passed over")
	check(imp.caster.next_cast_sense(0).drops, "the cycle starts over")
	var left: float = fx.spells.cooldown_left(number, 0)
	check(is_equal_approx(left, last.delay - 3.0), "without the staff's 3 s cooldown, only the wind-down: %s of %s" % [left, last.delay])
	fx.spells.call("step", left + 0.01)
	check(imp.caster.cast_ready(0.0, 0), "the staff is ready again, the cycle started over")


func test_a_cycle_of_one_cast_has_none_after() -> void:
	var imp: Actor = fx.staffed_enemy([["on_expire", "bolt", "frost", "wall"]], Vector2.ZERO)
	check(imp.caster.sense_after_next(0) == null, "nothing to skip to")
