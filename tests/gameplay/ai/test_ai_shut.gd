extends "res://tests/support/suite.gd"
## Two halves of one body shut on a wizard between them (`AttackPlan.shuts`, gameplay/ai/shut.gd): they go to two
## sides of it, wind up together aiming at each other, end their run where they meet, and are stuck for a while.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = Fixture.STEP
const WIZARD := Vector2(320.0, 240.0)

var fx: Fixture
var whole: Actor
var half: Actor


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	fx.players[0].set_local_place(WIZARD)
	whole = _enemy(Vector2(260.0, 200.0))
	half = _enemy(Vector2(300.0, 160.0))
	half.become_half(whole)


func after_each() -> void:
	fx.free_all()


func _enemy(at: Vector2) -> Actor:
	var shut := AttackPlan.new()
	shut.staffs = PackedInt32Array([0])
	shut.seconds = 1.6
	shut.pause = 3.0
	shut.follows = true
	shut.once = true
	shut.shuts = 90.0
	shut.stuck = 2.0
	shut.stuck_takes = 1.5
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.attack_plans = [shut] as Array[AttackPlan]
	var data: EnemyBase = Fixture.staffed([])
	var entry: StaffCards = Fixture.staff_entry([&"reach", &"dash"], 1000.0, 1000.0, 0.1, 0.5)
	data.staffs.append(entry)
	data.contact_damage = 0
	data.move_speed = 120.0
	data.max_health = 1000.0
	data.profile = profile
	check_equal(data.problems(), PackedStringArray(), "sound data")
	var body: Actor = fx.imp(at, data)
	Fixture.ai(body).brain.profile = profile
	AIAttackPlans.restart(Fixture.ai(body).brain)
	return body


func _tick() -> void:
	fx.players[0].health.heal(1000.0)
	whole.tick_step(STEP)
	half.tick_step(STEP)
	fx.combat.step(STEP)
	fx.projectiles.step(STEP)
	fx.spells.step(STEP)


func _attacks(body: Actor) -> bool:
	return Fixture.ai(body).brain.state == AIBrain.State.ATTACK


func test_they_shut_from_two_sides_and_are_stuck() -> void:
	var begun: Array[int] = [-1, -1]
	var from: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	var nearest: float = 1000.0
	var tick: int = 0
	while tick < roundi(10.0 / STEP) and fx.combat.dazed_left(whole) <= 0.0:
		_tick()
		for n in 2:
			var body: Actor = [whole, half][n]
			if begun[n] < 0 and _attacks(body):
				begun[n] = tick
				from[n] = body.place()
		if begun[0] >= 0:
			nearest = minf(nearest, whole.place().distance_to(half.place()))
		tick += 1
	check(begun[0] >= 0 and absi(begun[0] - begun[1]) <= 1, "they start together: %s" % [begun])
	check((from[0] - WIZARD).normalized().dot((from[1] - WIZARD).normalized()) < -0.9, "from two sides of the wizard: %s" % [from])
	check(nearest < 60.0, "and meet (%.0f px)" % nearest)
	_tick()
	check(fx.combat.dazed_left(whole) > 1.0 and fx.combat.dazed_left(half) > 1.0, "both stuck")


## The half cannot while the whole is not at it, and the whole not alone.
func test_neither_makes_it_alone() -> void:
	var plan: AttackPlan = whole.data.profile.attack_plans[0]
	Fixture.ai(whole).brain.attack_next = -1
	check(not AIAttackPlans.serves(Fixture.ai(half).brain, plan), "the half waits for the whole's call")
	check(AIAttackPlans.serves(Fixture.ai(whole).brain, plan), "the whole may")
	whole.partners.clear()
	check(not AIAttackPlans.serves(Fixture.ai(whole).brain, plan), "not with no half")


## Regression: a half that had drawn it by itself, in the pause after another attack, came to it that much later.
func test_a_half_in_its_pause_starts_with_the_whole() -> void:
	var beside: AIBrain = Fixture.ai(half).brain
	AIAttackPlans.take(beside, 0)
	beside.attack_due = beside.clock + 60.0
	for tick in roundi(10.0 / STEP):
		_tick()
		if _attacks(whole):
			break
	_tick()
	check(_attacks(whole) and _attacks(half), "both at once")


func test_the_whole_waits_for_a_dazed_half() -> void:
	fx.combat.daze(half, 6.0, 1.0)
	for tick in roundi(5.0 / STEP):
		_tick()
		if _attacks(whole):
			return check(false, "it shut alone, %.1f s in" % (tick * STEP))
	check(true, "it waited")


func test_a_half_reads_the_whole_s_health() -> void:
	whole.health.health = whole.health.max_health * 0.25
	check_equal(half.seen.health, whole.health.health, "drawn as hurt as the whole")
	check_equal(AIBrain.health_of(half), 0.25, "and as hurried")
	fx.combat._heal(half.id, fx.combat._row_of(half), 100.0)
	check(whole.health.health > whole.health.max_health * 0.3, "a heal on it heals the whole")
