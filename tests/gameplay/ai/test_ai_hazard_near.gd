extends "res://tests/support/suite.gd"
## The hazards near a question (the owner, 2026-12-17: an enemy checks only the hazards near it): the
## manager's hazards by cell (`HazardGrid`, `ProjectileManager.hazards_hurting_in`) and the brain's
## questions of a spot, a walk and a way search through them (`AISight.in_hazard_near`,
## `hazard_along_near`, `AIWays.hazard_area`) answer exactly what the full list answers
## (`hazards_hurting`), over random hazards (pools, walls, some past the room's edge, marked before
## and after the grid is built, some ended, moved or grown) and random spots and walks.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const Manager := preload("res://core/projectiles/projectile_manager.gd")

const BOUNDS := Rect2(-640.0, -360.0, 1280.0, 720.0)

var fx: Fixture
var full: PackedInt32Array = PackedInt32Array()
var near: PackedInt32Array = PackedInt32Array()
var one: PackedInt32Array = PackedInt32Array([0])
var rng := RandomNumberGenerator.new()


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(BOUNDS)
	rng.seed = 20261217


func after_each() -> void:
	fx.free_all()


func _run(body: Actor, count: int) -> void:
	for i in count:
		body.tick_step(Fixture.STEP)
		fx.combat.step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)


## A random spot in the room or a little past its edge.
func _spot() -> Vector2:
	return Vector2(rng.randf_range(BOUNDS.position.x - 80.0, BOUNDS.end.x + 80.0), rng.randf_range(BOUNDS.position.y - 80.0, BOUNDS.end.y + 80.0))


## `count` random hazards of `caster`: pools of many sizes, every fifth a wall, every third sparing the
## wizards' side (a soul's), so the two bodies are hurt by different ones.
func _hazards(caster: int, count: int) -> void:
	var mgr: Manager = fx.projectiles
	for i in count:
		mgr.set_pass_allies(caster, i % 3 == 0)
		var slot: int = mgr.spawn(caster, _spot(), Vector2.ZERO, 60.0, rng.randf_range(4.0, 60.0), Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
		if slot < 0:
			continue
		if i % 5 == 0:
			mgr.set_solid(slot, Vector2.from_angle(rng.randf_range(0.0, TAU)), rng.randi_range(2, 5), 1.5)
		mgr.mark_hazard(slot)
	mgr.set_pass_allies(caster, false)


## Every question asked through the cells answers as the full list's for `body`, at `asks` random spots
## and walks; `what` names the round.
func _same_answers(body: Actor, asks: int, what: String) -> void:
	var mgr: Manager = fx.projectiles
	var count: int = mgr.hazards_hurting(body, full)
	check_equal(mgr.hazard_hurts_any(body), count > 0, "%s: any hurts as the list says" % what)
	var wrong: int = 0
	for n in asks:
		var at: Vector2 = _spot()
		var to: Vector2 = at + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, 400.0)
		var radius: float = rng.randf_range(2.0, 30.0)
		if AISight.in_hazard_near(mgr, body, near, at, radius) != AISight.in_hazard(mgr, full, count, at, radius):
			wrong += 1
		if AISight.hazard_along_near(mgr, body, near, at, to, radius) != AISight.hazard_along(mgr, full, count, at, to, radius):
			wrong += 1
		# What the cells hand over is the full list's, in its order, less only ones out of reach.
		var area := Rect2(at, Vector2.ZERO).expand(to).grow(radius + AISight.HAZARD_MARGIN)
		var got: int = mgr.hazards_hurting_in(body, near, area)
		var k: int = 0
		for i in count:
			if k < got and near[k] == full[i]:
				k += 1
				continue
			one[0] = full[i]
			if AISight.in_hazard(mgr, one, 1, at, radius) >= 0 or AISight.in_hazard(mgr, one, 1, to, radius) >= 0 or AISight.hazard_along(mgr, one, 1, at, to, radius):
				wrong += 1
		if k != got:
			wrong += 1
	check_equal(wrong, 0, "%s: every answer through the cells is the full list's" % what)


func test_the_cells_answer_as_the_full_list() -> void:
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(imp, 1)
	var mgr: Manager = fx.projectiles
	_hazards(imp.id, 120)
	check(mgr.hazard_count() > 100, "the hazards are listed: %d" % mgr.hazard_count())
	_same_answers(imp, 400, "the enemy")
	_same_answers(fx.players[0], 400, "a wizard")
	# Marked after the grid was built (the tail), then a step (built again).
	_hazards(imp.id, 40)
	_same_answers(imp, 300, "marked since")
	_run(imp, 1)
	_same_answers(imp, 300, "a step after")
	# Some ended (dropped at the step's end), some grown, moved or walled outside a step.
	for i in 30:
		var slot: int = full[rng.randi_range(0, mgr.hazards_hurting(imp, full) - 1)]
		match i % 4:
			0:
				mgr.end_life(slot)
			1:
				mgr.set_radius(slot, rng.randf_range(20.0, 160.0))
			2:
				mgr.move_shot(slot, Vector2(rng.randf_range(-300.0, 300.0), rng.randf_range(-200.0, 200.0)), 0.0)
			3:
				mgr.set_solid(slot, Vector2.RIGHT, 4, 1.5)
	_same_answers(imp, 400, "changed in the step")
	_run(imp, 1)
	_same_answers(imp, 400, "changed, a step after")


func test_a_way_search_with_the_near_hazards_is_the_way_with_all() -> void:
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(imp, 1)
	var mgr: Manager = fx.projectiles
	_hazards(imp.id, 60)
	var count: int = mgr.hazards_hurting(imp, full)
	var differ: int = 0
	var found_ways: int = 0
	for n in 60:
		var from: Vector2 = Vector2(rng.randf_range(-600.0, 600.0), rng.randf_range(-320.0, 320.0))
		var goal: Vector2 = Vector2(rng.randf_range(-600.0, 600.0), rng.randf_range(-320.0, 320.0))
		var offset := Vector2(0.0, -8.0)
		var got: int = mgr.hazards_hurting_in(imp, near, AIWays.hazard_area(mgr, from, goal, 7.0, 12.0, offset))
		var with_all: Vector2 = AIWays.toward(mgr, from, goal, 7.0, full, count, 12.0, offset)
		var looked_all: int = AIWays.looked
		var with_near: Vector2 = AIWays.toward(mgr, from, goal, 7.0, near, got, 12.0, offset)
		if with_all != with_near or looked_all != AIWays.looked:
			differ += 1
		if with_all != Vector2.INF:
			found_ways += 1
	check_equal(differ, 0, "every way is the same, cell for cell")
	check(found_ways > 0, "some ways were found: %d" % found_ways)


func test_a_mark_is_one_look() -> void:
	var imp: Actor = fx.staffed_enemy([["fire", "bolt"]], Vector2(-300.0, 0.0))
	_run(imp, 1)
	var mgr: Manager = fx.projectiles
	_hazards(imp.id, 20)
	var listed: int = mgr.hazard_count()
	var count: int = mgr.hazards_hurting(imp, full)
	for i in count:
		mgr.mark_hazard(full[i])
	check_equal(mgr.hazard_count(), listed, "marked again: no new rows")
	# A shot in a reused slot is a new hazard.
	var slot: int = full[0]
	mgr.end_life(slot)
	mgr.step(Fixture.STEP)
	var again: int = mgr.spawn(imp.id, Vector2.ZERO, Vector2.ZERO, 60.0, 18.0, Manager.ACTOR_LAYERS, 1 << 30, 0, Manager.MOTION_STILL)
	var before: int = mgr.hazard_count()
	mgr.mark_hazard(again)
	mgr.mark_hazard(again)
	check_equal(mgr.hazard_count(), before + 1, "a new shot is marked once")
