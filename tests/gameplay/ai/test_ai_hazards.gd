extends "res://tests/support/suite.gd"
## The AI and lasting spell hazards (gameplay/ai/README.md, "Hazards"; the owner, 2026-12-12, "Yes,
## avoid hazards"): a still shot that lasts on the floor and hurts what stands in it (a rune, a pool, a
## wall) is marked as it lands (`SpellLaunches._mark_hazards`, `ProjectileManager.mark_hazard`), the
## AI reads the ones that would hurt its body (`hazards_hurting`), never a carrier, and it walks out of
## one it stands in and round one in its way (`AIBrain._steer_off_keep_outs`), its own as anyone's.
## Real cards, the imp's body, stepped by hand.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const Manager := preload("res://core/projectiles/projectile_manager.gd")

## A hazard's radius, as a pool's.
const RADIUS: float = 18.0

var fx: Fixture
var found: PackedInt32Array = PackedInt32Array()


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(-640.0, -360.0, 1280.0, 720.0))


func after_each() -> void:
	fx.free_all()


func _run(body: Actor, count: int) -> void:
	for i in count:
		body.tick_step(Fixture.STEP)
		fx.combat.step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)
		fx.spells.call("step", Fixture.STEP)
		fx.board.step(Fixture.STEP)


## A still shot of `caster` at `at` that lasts and hits every body, marked a hazard as a spell's is.
func _hazard(caster: int, at: Vector2) -> int:
	var slot: int = fx.projectiles.spawn(caster, at, Vector2.ZERO, 60.0, RADIUS, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
	check(slot >= 0, "the hazard's shot is made")
	fx.projectiles.mark_hazard(slot)
	return slot


func test_the_manager_lists_the_hazards_that_would_hurt_a_body() -> void:
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(imp, 1)
	var mgr: Manager = fx.projectiles
	check_equal(mgr.hazard_count(), 0, "none to begin with")
	var slot: int = _hazard(imp.id, Vector2(100.0, 0.0))
	mgr.mark_hazard(slot)
	check_equal(mgr.hazard_count(), 1, "marked once, however often it is told")
	check_equal(mgr.hazards_hurting(imp, found), 1, "its own hazard hurts it")
	check_equal(found[0], slot, "by its slot")
	check_equal(mgr.hazard_position(slot), Vector2(100.0, 0.0), "where it lies")
	# One whose spell passes every body of the wizards' side (a soul's) hurts no wizard, but an enemy.
	mgr.set_pass_allies(imp.id, true)
	_hazard(imp.id, Vector2(200.0, 0.0))
	mgr.set_pass_allies(imp.id, false)
	check_equal(mgr.hazards_hurting(fx.players[0], found), 1, "a wizard minds only the one that hits it")
	check_equal(mgr.hazards_hurting(imp, found), 2, "the enemy both")
	var flyer: int = mgr.spawn(imp.id, Vector2(0.0, 50.0), Vector2(100.0, 0.0), 5.0, 4.0)
	mgr.mark_hazard(flyer)
	check_equal(mgr.hazard_count(), 2, "a flying shot is no hazard")
	mgr.end_life(slot)
	mgr.step(Fixture.STEP)
	check_equal(mgr.hazard_count(), 1, "an ended one leaves the list at the step's end")
	check_equal(mgr.hazards_hurting(imp, found), 1, "and hurts nobody")


func test_a_cast_pool_is_a_hazard_and_a_mend_spring_is_not() -> void:
	fx.players[0].set_local_place(Vector2(90.0, 0.0))
	var imp: Actor = fx.staffed_enemy([["fire", "pool"]], Vector2.ZERO)
	for i in 60:
		_run(imp, 1)
		if fx.projectiles.hazard_count() > 0:
			break
	check(fx.projectiles.hazard_count() > 0, "the imp's fire pool is a hazard")
	check(fx.projectiles.hazards_hurting(imp, found) > 0, "that would hurt the imp too")
	fx.free_all()
	fx = Fixture.new(root, 1)
	fx.players[0].set_local_place(Vector2(90.0, 0.0))
	var healer: Actor = fx.staffed_enemy([["mend", "pool"]], Vector2.ZERO)
	var casts: Array[int] = [0]
	healer.caster.cast_done.connect(func(_s: int, _o: Vector2, _d: Vector2) -> void: casts[0] += 1)
	# A healer casts its spring at a hurt teammate, or not at all: cast it by hand.
	var most: int = 0
	var listed: int = 0
	for i in 40:
		_run(healer, 1)
		most = maxi(most, fx.projectiles.get_count_for(healer.id))
		listed = maxi(listed, fx.projectiles.hazard_count())
	if casts[0] == 0:
		healer.caster.cast(0)
		# Past its wind-up, and the pool's landing.
		for i in 24:
			_run(healer, 1)
			most = maxi(most, fx.projectiles.get_count_for(healer.id))
			listed = maxi(listed, fx.projectiles.hazard_count())
	check(most > 0, "its spring lay on the floor (%d casts)" % casts[0])
	check_equal(listed, 0, "a mend spring only heals: no hazard")


func test_aisight_keeps_out_of_a_hazard_and_a_wall_row() -> void:
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(imp, 1)
	var mgr: Manager = fx.projectiles
	var slot: int = _hazard(imp.id, Vector2(100.0, 0.0))
	var count: int = mgr.hazards_hurting(imp, found)
	var keep: float = AISight.hazard_keep(mgr, slot)
	check_equal(AISight.in_hazard(mgr, found, count, Vector2(100.0 + keep + 5.0, 0.0), 6.0), slot, "a body whose rim is in it is in it")
	check_equal(AISight.in_hazard(mgr, found, count, Vector2(100.0 + keep + 10.0, 0.0), 6.0), -1, "one past it is not")
	check(AISight.hazard_along(mgr, found, count, Vector2(0.0, 0.0), Vector2(200.0, 0.0), 6.0), "a walk through it comes into it")
	check(not AISight.hazard_along(mgr, found, count, Vector2(0.0, 60.0), Vector2(200.0, 60.0), 6.0), "a walk past it does not")
	check(not AISight.hazard_along(mgr, found, count, Vector2(100.0, 10.0), Vector2(100.0, 80.0), 6.0), "nor a walk out of it")
	# A wall: its row of stones across the way, 3 stones 1.5 radii apart, up and down.
	mgr.end_life(slot)
	mgr.step(Fixture.STEP)
	var wall: int = _hazard(imp.id, Vector2(100.0, 0.0))
	check(mgr.set_solid(wall, Vector2(0.0, 1.0), 3, 1.5), "the wall stands")
	count = mgr.hazards_hurting(imp, found)
	check(mgr.hazard_half(wall) != Vector2.ZERO, "a wall's row has a length")
	var end: Vector2 = mgr.hazard_position(wall) + mgr.hazard_half(wall)
	check(AISight.hazard_along(mgr, found, count, end + Vector2(-60.0, 4.0), end + Vector2(60.0, 4.0), 6.0), "a walk across its end stone comes into it")
	check(AISight.in_hazard(mgr, found, count, end + Vector2(0.0, 2.0), 6.0) == wall, "a body at its end stone is in it")
	check(AISight.hazard_along(mgr, found, count, Vector2(40.0, 0.0), Vector2(160.0, 0.0), 6.0), "a walk across its middle comes into it")
	var past: float = mgr.hazard_half(wall).length() + AISight.hazard_keep(mgr, wall) + 10.0
	check(not AISight.hazard_along(mgr, found, count, Vector2(40.0, past), Vector2(160.0, past), 6.0), "one past its end does not")
	check(is_equal_approx(AISight.hazard_core(mgr, wall, Vector2(100.0, 900.0)).y, end.y), "its nearest point past its end is its end stone")


func test_a_hole_ended_or_reused_slot_is_no_hazard() -> void:
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(imp, 1)
	var mgr: Manager = fx.projectiles
	var hole: int = _hazard(imp.id, Vector2(100.0, 0.0))
	mgr.set_hole(hole)
	check_equal(mgr.hazards_hurting(imp, found), 0, "a black hole's shot is a well, no hazard")
	mgr.step(Fixture.STEP)
	check_equal(mgr.hazard_count(), 0, "and leaves the list")
	var slot: int = _hazard(imp.id, Vector2(100.0, 0.0))
	mgr.end_life(slot)
	mgr.step(Fixture.STEP)
	# A new still shot that is no hazard may take the slot: the old birth does not match it.
	var other: int = mgr.spawn(imp.id, Vector2(100.0, 0.0), Vector2.ZERO, 60.0, RADIUS, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
	check(other >= 0, "another still shot is made")
	check_equal(mgr.hazards_hurting(imp, found), 0, "an unmarked shot in a reused slot is no hazard")
	_hazard(imp.id, Vector2(0.0, 0.0))
	mgr.clear()
	check_equal(mgr.hazard_count(), 0, "cleared, none are left")


func test_an_enemy_walks_round_its_own_pool_rather_than_through_it() -> void:
	# The wizard beyond the imp's own pool, a melee imp closing in: it walks round the pool.
	var middle := Vector2(120.0, 0.0)
	fx.players[0].set_local_place(Vector2(260.0, 0.0))
	var imp: Actor = fx.staffed_enemy([["fire", "katana"]], Vector2(0.0, 0.0))
	_run(imp, 1)
	var slot: int = _hazard(imp.id, middle)
	var keep: float = AISight.hazard_keep(fx.projectiles, slot) + imp.wall_radius()
	var nearest: float = INF
	var start: float = imp.place().distance_to(fx.players[0].place())
	for i in 200:
		_run(imp, 1)
		nearest = minf(nearest, (imp.place() + imp.body_offset).distance_to(middle))
	var end: float = imp.place().distance_to(fx.players[0].place())
	check(end < start - 120.0, "it gets on toward the wizard: %.1f from %.1f" % [end, start])
	check(nearest > keep, "it never walks into its pool: %.1f (keep %.1f)" % [nearest, keep])


func test_an_enemy_walks_out_of_its_own_rune() -> void:
	# The wizard in its bolt's range: it would stand where it is and shoot.
	var middle := Vector2(0.0, 0.0)
	fx.players[0].set_local_place(Vector2(110.0, 0.0))
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(4.0, 4.0))
	_run(imp, 1)
	var slot: int = _hazard(imp.id, middle)
	var keep: float = AISight.hazard_keep(fx.projectiles, slot) + imp.wall_radius()
	var out: int = -1
	for i in 120:
		_run(imp, 1)
		if out < 0 and (imp.place() + imp.body_offset).distance_to(middle) > keep:
			out = i
	check(out >= 0, "it walks out of the rune: %.1f from its middle (keep %.1f)" % [(imp.place() + imp.body_offset).distance_to(middle), keep])
	check((imp.place() + imp.body_offset).distance_to(middle) > keep - 1.0, "and stays out")


## A sense of a move of its own `reach` long: a dash runs its way on the floor, a jump does not.
func _move(reach: float, along: bool) -> CastSense:
	var sense: CastSense = CastSense.new()
	sense.moves_caster = true
	sense.moves_along = along
	sense.lands = not along
	sense.move_reach = reach
	sense.land_reach = reach
	return sense


func test_a_dash_minds_its_way_and_a_jump_its_landing() -> void:
	# The owner, 2026-12-12: an enemy's dashes and leaps avoid the hazards that would hurt it.
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(0.0, 0.0))
	fx.players[0].set_local_place(Vector2(0.0, 300.0))
	var brain: AIBrain = Fixture.ai(imp).brain
	var dash: CastSense = _move(200.0, true)
	var leap: CastSense = _move(200.0, false)
	_run(imp, 1)
	var from: Vector2 = imp.place()
	check(brain.move_clear(dash, from, from + Vector2(200.0, 0.0)), "with no hazard any move is clear")
	_hazard(imp.id, from + Vector2(100.0, 0.0))
	_run(imp, 1)
	from = imp.place()
	check(not brain.move_clear(dash, from, from + Vector2(200.0, 0.0)), "a dash through a hazard is not")
	check(brain.move_clear(leap, from, from + Vector2(200.0, 0.0)), "a jump over it is: it is out of reach in the air")
	check(not brain.move_clear(leap, from, from + Vector2(100.0, 0.0)), "a jump that lands in it is not")
	check(not brain.move_clear(dash, from, from + Vector2(100.0, 0.0)), "nor a dash that ends in it")
	check(brain.move_clear(dash, from, from + Vector2(0.0, -150.0)), "a dash away from it is clear")
	# Standing in it, a dash out of it is how it gets out.
	var inside: Vector2 = from + Vector2(100.0, 0.0)
	check(brain.move_clear(dash, inside, inside + Vector2(0.0, -150.0)), "a dash out of one it stands in is clear")


## Plays `body` `steps` steps; how many of them it spent moving its own move with its middle in the
## keep-out of the hazard at `middle` (radius `keep`), and how many it moved its own move at all.
func _moves_into(body: Actor, steps: int, middle: Vector2, keep: float) -> Vector2i:
	var inside: int = 0
	var moving: int = 0
	for i in steps:
		_run(body, 1)
		var moves: bool = body.mover.is_moving() or body.is_airborne()
		if moves:
			moving += 1
		# A body in the air is out of reach: where it comes down counts.
		if not body.is_airborne() and (body.place() + body.body_offset).distance_to(middle) < keep:
			inside += 1
	return Vector2i(inside, moving)


func test_an_enemy_does_not_dash_through_a_hazard_at_its_target() -> void:
	# A dash-closing imp far from the wizard, a pool on the line between: first with no pool, so the
	# test sees it dash at all; then with the pool, through which it never dashes nor walks.
	for pooled: bool in [false, true]:
		fx.free_all()
		before_each()
		fx.players[0].set_local_place(Vector2(320.0, 0.0))
		var imp: Actor = fx.staffed_enemy([["fire", "bolt"], ["dash"]], Vector2(-120.0, 0.0), load("res://content/enemies/profiles/rusher.tres") as AIProfile)
		_run(imp, 1)
		var middle := Vector2(100.0, 0.0)
		var keep: float = 0.0
		if pooled:
			var slot: int = _hazard(imp.id, middle)
			# Its middle never as near as the brain keeps it (its keep-out and its body), less a pixel.
			keep = AISight.hazard_keep(fx.projectiles, slot) + imp.wall_radius() - 1.0
		var played: Vector2i = _moves_into(imp, 160, middle, keep)
		if not pooled:
			check(played.y > 0, "with no pool it dashes at the wizard: %d steps" % played.y)
		else:
			check_equal(played.x, 0, "with the pool between, it never dashes or walks into it (%d steps dashing)" % played.y)
			check(imp.place().distance_to(fx.players[0].place()) < 300.0, "and still gets on toward the wizard: %.1f" % imp.place().distance_to(fx.players[0].place()))


func test_a_leaper_does_not_land_in_a_hazard() -> void:
	# A body that gets about only by its leaps, a pool on the wizard's side of it where a straight hop
	# would land: it never comes down in the pool.
	var data: EnemyBase = Fixture.staffed([["leap"]])
	data.move_speed = 0.0
	var body: Actor = Fixture.ImpData.scene.instantiate() as Actor
	Fixture.ai(body).profile = Fixture.exact()
	body.data = data
	fx.wire(body)
	root.add_child(body)
	body.ticking = false
	fx.enemies.append(body)
	fx.players[0].set_local_place(Vector2(300.0, 0.0))
	# The pool lies there before it first thinks: a leap pressed is judged as it winds up.
	var middle := Vector2(96.0, 0.0)
	var slot: int = _hazard(body.id, middle)
	var landings: int = 0
	var bad: int = 0
	var was_up: bool = false
	var keep: float = AISight.hazard_keep(fx.projectiles, slot) + body.wall_radius() - 1.0
	var start: float = body.place().distance_to(fx.players[0].place())
	for i in 480:
		_run(body, 1)
		var up: bool = body.is_airborne()
		if was_up and not up:
			landings += 1
			if (body.place() + body.body_offset).distance_to(middle) < keep:
				bad += 1
		was_up = up
	check(landings > 0, "it hops about: %d landings" % landings)
	check_equal(bad, 0, "and never lands in the pool")
	check(body.place().distance_to(fx.players[0].place()) < start - 40.0, "and gets on toward the wizard round it")
