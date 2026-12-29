extends "res://tests/support/suite.gd"
## Bodies that fight beside each other (`Actor.partners`; gameplay/ai/README.md, "Partners"): their big
## attacks (`AttackPlan.takes_turn`) never overlap nor run into the other's opening and come in turn, a
## covering one (`covers`) comes only in a partner's opening, one `within` a reach waits for it, and they
## part their targets (`AIProfile.parts_targets`).

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = Fixture.STEP
const HERE := Vector2(200.0, 200.0)
const THERE := Vector2(320.0, 200.0)

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 2)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	fx.players[0].set_local_place(Vector2(260.0, 120.0))


func after_each() -> void:
	fx.free_all()


func _plan(staff: int, seconds: float, pause: float, turn: bool = false, covers: bool = false, within: float = 0.0) -> AttackPlan:
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array([staff])
	plan.seconds = seconds
	plan.pause = pause
	plan.takes_turn = turn
	plan.covers = covers
	plan.within = within
	return plan


func _enemy(at: Vector2, plans: Array[AttackPlan], parts: bool = false) -> Actor:
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.reaction = 0.05
	profile.rest_scale = 0.0
	profile.parts_targets = parts
	plans[0].opens = true
	profile.attack_plans = plans
	var data: EnemyBase = Fixture.staffed([])
	for n in plans.size():
		var entry: StaffCards = Fixture.staff_entry([&"bolt"], 1000.0, 1000.0, 0.1, 0.2)
		entry.staff.pours = true
		data.staffs.append(entry)
	data.contact_damage = 0
	data.move_speed = 0.0
	data.profile = profile
	check_equal(data.problems(), PackedStringArray(), "sound data")
	var body: Actor = fx.imp(at, data)
	Fixture.ai(body).brain.profile = profile
	AIAttackPlans.restart(Fixture.ai(body).brain)
	return body


func _pair(first: Actor, second: Actor) -> void:
	first.partners.append(second)
	second.partners.append(first)


func _tick(bodies: Array[Actor]) -> void:
	for wizard: Actor in fx.players:
		wizard.health.heal(1000.0)
	for body in bodies:
		body.tick_step(STEP)
	fx.combat.step(STEP)
	fx.projectiles.step(STEP)
	fx.spells.step(STEP)


func _attacks(body: Actor) -> bool:
	return Fixture.ai(body).brain.state == AIBrain.State.ATTACK


func test_big_attacks_come_in_turn_each_after_the_others_opening() -> void:
	var first: Actor = _enemy(HERE, [_plan(0, 1.0, 1.0, true)] as Array[AttackPlan])
	var second: Actor = _enemy(THERE, [_plan(0, 0.5, 1.0, true)] as Array[AttackPlan])
	_pair(first, second)
	var bodies: Array[Actor] = [first, second]
	var was: Array[bool] = [false, false]
	var ended: Array[int] = [-1000, -1000]
	var order: Array[int] = []
	for tick in roundi(16.0 / STEP):
		_tick(bodies)
		check(not (_attacks(first) and _attacks(second)), "never both at tick %d" % tick) if _attacks(first) and _attacks(second) else null
		for n in 2:
			var now: bool = _attacks(bodies[n])
			if now and not was[n]:
				order.append(n)
				check((tick - ended[1 - n]) * STEP >= 0.9, "%d waits out the other's opening: %.2f s" % [n, (tick - ended[1 - n]) * STEP])
			if was[n] and not now:
				ended[n] = tick
			was[n] = now
	check(order.size() >= 6, "%d attacks" % order.size())
	for n in range(1, order.size()):
		check(order[n] != order[n - 1], "in turn: %s" % [order])


func test_one_whose_partner_cannot_does_not_wait_for_good() -> void:
	var first: Actor = _enemy(HERE, [_plan(0, 0.5, 0.5, true)] as Array[AttackPlan])
	var second: Actor = _enemy(THERE, [_plan(0, 0.5, 0.5, true)] as Array[AttackPlan])
	_pair(first, second)
	var begun: int = 0
	var was: bool = false
	for tick in roundi((Fixture.exact().turn_patience + 4.0) / STEP):
		_tick([first] as Array[Actor])
		begun += 1 if _attacks(first) and not was else 0
		was = _attacks(first)
	check_equal(begun, 2, "its own, then another once its patience is gone")


## A big attack that ends without its finish (a daze) is no way to go twice running.
func test_an_interrupted_attack_was_still_its_turn() -> void:
	var heavy: Actor = _enemy(HERE, [_plan(0, 1.0, 0.5, true)] as Array[AttackPlan])
	var quick: Actor = _enemy(THERE, [_plan(0, 1.0, 0.5, true)] as Array[AttackPlan])
	_pair(heavy, quick)
	for tick in roundi(3.0 / STEP):
		_tick([heavy, quick] as Array[Actor])
		if _attacks(heavy) or _attacks(quick):
			break
	var mind: AIBrain = Fixture.ai(heavy if _attacks(heavy) else quick).brain
	check(mind.went_last and mind.turn_since > mind.clock, "its partner's time to answer counts from this attack")
	check(not AIAttackPlans.has_turn(mind), "it has no turn at once again")


func test_alone_it_takes_every_turn() -> void:
	var first: Actor = _enemy(HERE, [_plan(0, 0.5, 0.5, true)] as Array[AttackPlan])
	var begun: int = 0
	var was: bool = false
	for tick in roundi(6.0 / STEP):
		_tick([first] as Array[Actor])
		begun += 1 if _attacks(first) and not was else 0
		was = _attacks(first)
	check(begun >= 4, "%d attacks" % begun)


func test_a_cover_comes_only_in_a_partners_opening() -> void:
	var heavy: Actor = _enemy(HERE, [_plan(0, 1.0, 1.5, true)] as Array[AttackPlan])
	var quick: Actor = _enemy(THERE, [_plan(0, 0.5, 0.5, false, true)] as Array[AttackPlan])
	_pair(heavy, quick)
	var covers: int = 0
	var was: bool = false
	for tick in roundi(20.0 / STEP):
		_tick([heavy, quick] as Array[Actor])
		if _attacks(quick) and not was:
			covers += 1
			var mind: AIBrain = Fixture.ai(heavy).brain
			check(not _attacks(heavy) and mind.clock + 0.5 <= mind.opening_until + STEP * 2.0, "in the opening, and over before it is")
		was = _attacks(quick)
	check(covers >= 2, "%d covers" % covers)


func test_one_within_a_reach_waits_for_it() -> void:
	var body: Actor = _enemy(HERE, [_plan(0, 0.5, 0.5, false, false, 60.0)] as Array[AttackPlan])
	for i in roundi(3.0 / STEP):
		_tick([body] as Array[Actor])
		check(not _attacks(body), "out of its reach") if _attacks(body) else null
	fx.players[0].set_local_place(HERE + Vector2(0.0, -40.0))
	var made: bool = false
	for i in roundi(2.0 / STEP):
		_tick([body] as Array[Actor])
		made = made or _attacks(body)
	check(made, "within it")


## Regression: a body kept at the range of its small shots, farther than any of its big attacks
## reached, and made none for a minute and a half while its partner waited for its turn.
func test_it_keeps_no_farther_off_than_its_attacks_reach() -> void:
	var body: Actor = _enemy(HERE, [_plan(0, 0.5, 0.5, false, false, 120.0)] as Array[AttackPlan])
	var data: EnemyBase = body.data
	data.staffs.append(Fixture.staff_entry([&"bolt"], 1000.0, 1000.0, 0.1, 0.2))
	fx.enemies.erase(body)
	body.free()
	data.move_speed = 90.0
	body = fx.imp(Vector2(60.0, 240.0), data)
	Fixture.ai(body).brain.profile = data.profile
	AIAttackPlans.restart(Fixture.ai(body).brain)
	fx.players[0].set_local_place(Vector2(460.0, 240.0))
	fx.players[1].set_local_place(Vector2(9000.0, 9000.0))
	var made: bool = false
	for i in roundi(12.0 / STEP):
		_tick([body] as Array[Actor])
		made = made or _attacks(body)
	check(Fixture.ai(body).brain.band_max > 0.0 and Fixture.ai(body).brain.band_max <= 120.0, "its band: %s" % Fixture.ai(body).brain.band_max)
	check(made, "it came near enough to attack")


## Regression: a body whose next attack was not to be made yet stood where its planned staffs reached,
## as if waiting for them, and never came close for its own small blow.
func test_it_does_not_stand_waiting_for_a_planned_staff() -> void:
	var heavy: Actor = _enemy(HERE, [_plan(0, 0.5, 60.0, true)] as Array[AttackPlan])
	var data: EnemyBase = heavy.data
	data.staffs.append(Fixture.staff_entry([&"claws"], 1000.0, 1000.0, 0.1, 0.2))
	fx.enemies.erase(heavy)
	heavy.free()
	data.move_speed = 60.0
	heavy = fx.imp(HERE, data)
	Fixture.ai(heavy).brain.profile = data.profile
	AIAttackPlans.restart(Fixture.ai(heavy).brain)
	fx.players[0].set_local_place(HERE + Vector2(150.0, 0.0))
	fx.players[1].set_local_place(Vector2(9000.0, 9000.0))
	for i in roundi(6.0 / STEP):
		_tick([heavy] as Array[Actor])
	var apart: float = heavy.place().distance_to(fx.players[0].place())
	check(apart < 80.0, "it came for its small blow: %.0f px" % apart)


func test_they_part_their_targets_while_there_are_two() -> void:
	fx.players[1].set_local_place(Vector2(260.0, 300.0))
	var first: Actor = _enemy(HERE, [_plan(0, 0.5, 0.5)] as Array[AttackPlan], true)
	var second: Actor = _enemy(HERE + Vector2(20.0, 0.0), [_plan(0, 0.5, 0.5)] as Array[AttackPlan], true)
	_pair(first, second)
	for i in roundi(1.0 / STEP):
		_tick([first, second] as Array[Actor])
	check(Fixture.ai(first).brain.target != null and Fixture.ai(second).brain.target != null, "both have one")
	check(Fixture.ai(first).brain.target != Fixture.ai(second).brain.target, "each its own")


func test_with_one_player_both_go_for_them() -> void:
	fx.free_all()
	fx = Fixture.new(root, 1)
	fx.players[0].set_local_place(Vector2(260.0, 120.0))
	var first: Actor = _enemy(HERE, [_plan(0, 0.5, 0.5)] as Array[AttackPlan], true)
	var second: Actor = _enemy(THERE, [_plan(0, 0.5, 0.5)] as Array[AttackPlan], true)
	_pair(first, second)
	for i in roundi(1.0 / STEP):
		_tick([first, second] as Array[Actor])
	check_equal(Fixture.ai(first).brain.target, fx.players[0], "the first")
	check_equal(Fixture.ai(second).brain.target, fx.players[0], "and the second")


func test_a_plan_names_what_is_wrong() -> void:
	var plan: AttackPlan = _plan(0, 1.0, 1.0, true, true)
	check(not plan.problems(1, true).is_empty(), "it takes a turn or covers one, not both")
	check(_plan(0, 1.0, 1.0, true).problems(1, true).is_empty(), "a turn is sound")
