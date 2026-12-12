extends "res://tests/support/suite.gd"
## The AI and black holes (docs/milestones/black-hole-carrier.md, BH6): it reads the projectile
## manager's open wells, never a carrier. Its line of fire is not clear through a well's keep-out
## circle (`AISight.wells_clear`), it walks out of one it stands in and round one in its way
## (`AIBrain._steer_off_keep_outs`), and a fight casts a pulling cast (`CastSense.pulls`) into a crowd
## (`AIBrain.foes_round`, `fight.gd`'s `crowd_worth`). Real cards, the imp's body, stepped by hand.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FightScript := preload("res://gameplay/ai/behaviours/fight.gd")

## A well's numbers, as a full black hole's: its core and the edge of its pull.
const CORE: float = 10.0
const REACH: float = 72.0

var fx: Fixture
var casts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])


func before_each() -> void:
	fx = Fixture.new(root, 3)
	fx.projectiles.set_bounds(Rect2(-640.0, -360.0, 1280.0, 720.0))
	casts = PackedInt32Array([0, 0, 0, 0])


func after_each() -> void:
	fx.free_all()


func _well(at: Vector2) -> int:
	var well: int = fx.projectiles.open_well(at, CORE, REACH, 5.0, 5.0 / 6.0)
	check(well >= 0, "the well opens")
	return well


func _enemy(rows: Array, at: Vector2 = Vector2.ZERO) -> Actor:
	var body: Actor = fx.staffed_enemy(rows, at)
	if body.caster != null:
		body.caster.cast_done.connect(func(staff: int, _o: Vector2, _d: Vector2) -> void: casts[staff] += 1)
	return body


func _run(body: Actor, count: int) -> void:
	for i in count:
		body.tick_step(Fixture.STEP)
		fx.combat.step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)
		fx.spells.call("step", Fixture.STEP)
		fx.board.step(Fixture.STEP)


func test_a_well_is_no_line_of_fire_and_a_keep_out_circle() -> void:
	var mgr: Fixture.ProjectileManagerScript = fx.projectiles
	var from := Vector2(0.0, 0.0)
	var to := Vector2(240.0, 0.0)
	check(AISight.fire_clear(mgr, from, to), "no well: the line is clear")
	check_equal(AISight.in_well(mgr, Vector2(120.0, 0.0), 6.0), -1, "and nobody is in one")
	var well: int = _well(Vector2(120.0, 0.0))
	check_equal(mgr.well_core(well), CORE, "the manager tells its core")
	check_equal(mgr.well_reach(well), REACH, "and its reach")
	var keep: float = AISight.well_keep(mgr, well)
	check(is_equal_approx(keep, CORE + (REACH - CORE) * AISight.WELL_KEEP_SHARE), "its keep-out circle: %s" % keep)
	check(not AISight.fire_clear(mgr, from, to), "a shot through it would be bent in and eaten")
	check(not AISight.wells_clear(mgr, Vector2(0.0, keep - 2.0), Vector2(240.0, keep - 2.0)), "a line through its inner pull too")
	check(AISight.fire_clear(mgr, Vector2(0.0, keep + 20.0), Vector2(240.0, keep + 20.0)), "one past it is clear")
	check(not AISight.wells_clear(mgr, Vector2(0.0, keep + 4.0), Vector2(240.0, keep + 4.0), 8.0), "a wide shot's edge minds it")
	check_equal(AISight.in_well(mgr, Vector2(120.0 + keep, 0.0), 6.0), well, "a body whose rim is in it is in it")
	check_equal(AISight.in_well(mgr, Vector2(120.0 + keep + 10.0, 0.0), 6.0), -1, "one past it is not")
	check(AISight.well_along(mgr, Vector2(120.0 + keep + 20.0, 0.0), Vector2(120.0 + keep - 10.0, 0.0), 6.0), "a walk into it comes into it")
	check(not AISight.well_along(mgr, Vector2(120.0 + keep - 10.0, 0.0), Vector2(120.0 + keep + 30.0, 0.0), 6.0), "a walk out of it does not")
	mgr.close_well(well)
	check(AISight.fire_clear(mgr, from, to) and AISight.in_well(mgr, Vector2(120.0, 0.0), 6.0) == -1, "closed, it is gone")


func test_an_enemy_walks_out_of_a_well() -> void:
	# The wizards stand far off; the imp stands by a well's core.
	var middle := Vector2(0.0, 0.0)
	var well: int = _well(middle)
	var imp: Actor = _enemy([["fire", "bolt"]], Vector2(16.0, 4.0))
	var keep: float = AISight.well_keep(fx.projectiles, well)
	var out: int = -1
	for i in 120:
		_run(imp, 1)
		if out < 0 and imp.place().distance_to(middle) > keep:
			out = i
	check(out >= 0, "it walks out of the well: %s from its middle" % imp.place().distance_to(middle))
	check(imp.place().distance_to(middle) > keep - 1.0, "and stays out: %.1f (keep %.1f)" % [imp.place().distance_to(middle), keep])


func test_an_enemy_walks_round_a_well_and_never_shoots_into_it() -> void:
	# A wizard beyond a well; the imp's shots would be eaten, so it neither fires through the well
	# nor walks into it.
	var middle := Vector2(120.0, 0.0)
	var well: int = _well(middle)
	var keep: float = AISight.well_keep(fx.projectiles, well)
	fx.players[0].set_local_place(Vector2(240.0, 0.0))
	var imp: Actor = _enemy([["fire", "bolt"]], Vector2(0.0, 0.0))
	var nearest: float = INF
	var through: int = 0
	for i in 180:
		var blocked: bool = not AISight.wells_clear(fx.projectiles, imp.place() + imp.body_offset, fx.players[0].place() + fx.players[0].body_offset)
		var before: int = casts[0]
		_run(imp, 1)
		if casts[0] > before and blocked:
			through += 1
		nearest = minf(nearest, (imp.place() + imp.body_offset).distance_to(middle))
	check_equal(through, 0, "it never fires through the well (%d casts)" % casts[0])
	check(casts[0] > 0, "it finds a line round the well and fires: %d casts" % casts[0])
	check(nearest > keep * 0.75, "it never walks deep into the well: %.1f (keep %.1f)" % [nearest, keep])


func test_foes_round_counts_the_targetable_foes_in_reach() -> void:
	var imp: Actor = _enemy([["black_hole"]], Vector2(-200.0, 0.0))
	var brain: AIBrain = Fixture.ai(imp).brain
	fx.players[0].set_local_place(Vector2(0.0, 0.0))
	fx.players[1].set_local_place(Vector2(30.0, 0.0))
	fx.players[2].set_local_place(Vector2(300.0, 0.0))
	check_equal(brain.foes_round(Vector2.ZERO, REACH), 2, "two wizards stand within its pull, the third far off")
	check_equal(brain.foes_round(Vector2.ZERO, 300.0), 3, "all three within a wider one")
	check_equal(brain.foes_round(Vector2(-200.0, 0.0), 10.0), 0, "itself is no foe")


func test_a_pulling_cast_is_worth_more_into_a_crowd() -> void:
	var imp: Actor = _enemy([["black_hole"]], Vector2(-100.0, 0.0))
	var brain: AIBrain = Fixture.ai(imp).brain
	var sense: CastSense = imp.caster.next_cast_sense(0)
	check(sense != null and sense.pulls, "a black hole pulls")
	brain.target = fx.players[0]
	fx.players[0].set_local_place(Vector2(0.0, 0.0))
	fx.players[1].set_local_place(Vector2(0.0, 400.0))
	fx.players[2].set_local_place(Vector2(400.0, 0.0))
	var alone: float = FightScript.crowd_worth(brain, sense)
	check_equal(alone, FightScript.PULL_ALONE, "a lone foe: half")
	fx.players[1].set_local_place(Vector2(20.0, 10.0))
	var two: float = FightScript.crowd_worth(brain, sense)
	fx.players[2].set_local_place(Vector2(-10.0, 30.0))
	var three: float = FightScript.crowd_worth(brain, sense)
	check(alone < two and two < three, "more foes in its pull, more worth: %s %s %s" % [alone, two, three])


func test_an_enemy_casts_its_hole_into_a_crowd_before_its_bolt() -> void:
	# Staff 0 a bolt, staff 1 a black hole. At a lone wizard the bolt is its pick; with three
	# standing together the hole is.
	fx.players[0].set_local_place(Vector2(60.0, 0.0))
	fx.players[1].set_local_place(Vector2(1000.0, 1000.0))
	fx.players[2].set_local_place(Vector2(1000.0, -1000.0))
	var lone: Actor = _enemy([["bolt"], ["black_hole"]], Vector2(0.0, 0.0))
	var first: int = _first_cast(lone)
	check_equal(first, 0, "at a lone wizard it shoots its bolt first")
	lone.queue_free()
	fx.enemies.erase(lone)
	casts = PackedInt32Array([0, 0, 0, 0])
	fx.players[1].set_local_place(Vector2(66.0, 18.0))
	fx.players[2].set_local_place(Vector2(70.0, -18.0))
	var crowd: Actor = _enemy([["bolt"], ["black_hole"]], Vector2(0.0, 0.0))
	check_equal(_first_cast(crowd), 1, "into three wizards it casts its hole first")


## The staff `body` casts first within two seconds, -1 for none.
func _first_cast(body: Actor) -> int:
	for i in 120:
		_run(body, 1)
		for staff in 4:
			if casts[staff] > 0:
				return staff
	return -1


func test_cast_sense_reads_the_pull() -> void:
	var hole: Actor = _enemy([["black_hole"], ["bolt"]], Vector2(0.0, 0.0))
	var sense: CastSense = hole.caster.next_cast_sense(0)
	check(sense.pulls, "a black hole pulls")
	check(sense.pull_reach > 60.0, "as far as its pull reaches: %s" % sense.pull_reach)
	check(sense.area, "round a point")
	var bolt: CastSense = hole.caster.next_cast_sense(1)
	check(not bolt.pulls and bolt.pull_reach == 0.0, "a bolt pulls nothing")
