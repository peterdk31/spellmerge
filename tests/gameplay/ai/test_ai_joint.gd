extends "res://tests/support/suite.gd"
## Two partners who make one attack together (`AIJoint`; `AttackPlan.calls`, `called`, `meets`): both begin at once, each at
## its part, the caller waiting for the other's own to end; the one called walks up to it first; two who call each other
## never wait for good; a part is never drawn by itself; and a partner's stray hit starts no grudge.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = Fixture.STEP
const HERE := Vector2(140.0, 240.0)
const THERE := Vector2(440.0, 240.0)

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	fx.players[0].set_local_place(Vector2(290.0, 120.0))


func after_each() -> void:
	fx.free_all()


func _plan(staff: int, seconds: float, pause: float) -> AttackPlan:
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array([staff])
	plan.seconds = seconds
	plan.pause = pause
	return plan


func _caller(staff: int, calls: int, meets: float = 0.0) -> AttackPlan:
	var plan: AttackPlan = _plan(staff, 0.6, 0.6)
	plan.calls = calls
	plan.meets = meets
	return plan


func _part(staff: int) -> AttackPlan:
	var plan: AttackPlan = _plan(staff, 0.6, 0.6)
	plan.called = true
	return plan


func _enemy(at: Vector2, plans: Array[AttackPlan], speed: float = 0.0) -> Actor:
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.reaction = 0.05
	profile.rest_scale = 0.0
	profile.attack_plans = plans
	var data: EnemyBase = Fixture.staffed([])
	for n in plans.size():
		var entry: StaffCards = Fixture.staff_entry([&"bolt"], 1000.0, 1000.0, 0.1, 0.2)
		entry.staff.pours = true
		data.staffs.append(entry)
	data.contact_damage = 0
	data.move_speed = speed
	data.profile = profile
	check_equal(data.problems(), PackedStringArray(), "sound data")
	var body: Actor = fx.imp(at, data)
	_brain(body).profile = profile
	AIAttackPlans.restart(_brain(body))
	return body


func _brain(body: Actor) -> AIBrain:
	return Fixture.ai(body).brain


func _pair(first: Actor, second: Actor) -> void:
	first.partners.append(second)
	second.partners.append(first)


func _tick(bodies: Array[Actor]) -> void:
	fx.players[0].health.heal(1000.0)
	for body in bodies:
		body.tick_step(STEP)
	fx.combat.step(STEP)
	fx.projectiles.step(STEP)
	fx.spells.step(STEP)


## The attacks `bodies` begin in `seconds`, each [tick, whose, which plan].
func _begun(bodies: Array[Actor], seconds: float) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var was: Array[bool] = [false, false]
	for tick in roundi(seconds / STEP):
		_tick(bodies)
		for n in bodies.size():
			var now: bool = _brain(bodies[n]).state == AIBrain.State.ATTACK
			if now and not was[n]:
				out.append(Vector3i(tick, n, _brain(bodies[n]).attack_next))
			was[n] = now
	return out


func test_both_begin_at_once_each_at_its_part() -> void:
	var first: Actor = _enemy(HERE, [_caller(0, 1)] as Array[AttackPlan])
	var second: Actor = _enemy(THERE, [_plan(0, 1.5, 0.2), _part(1)] as Array[AttackPlan])
	_pair(first, second)
	var made: Array[Vector3i] = _begun([first, second] as Array[Actor], 14.0)
	var calls: Array[Vector3i] = made.filter(func(one: Vector3i) -> bool: return one.y == 0)
	var parts: Array[Vector3i] = made.filter(func(one: Vector3i) -> bool: return one.y == 1 and one.z == 1)
	check(calls.size() >= 3, "%d joint attacks" % calls.size())
	check_equal(parts.size(), calls.size(), "one part to each")
	for n in mini(calls.size(), parts.size()):
		check(absi(calls[n].x - parts[n].x) * STEP <= 0.1, "at once: %.2f s apart" % (absi(calls[n].x - parts[n].x) * STEP))


func test_a_part_is_never_drawn_and_nobody_calls_one_who_is_gone() -> void:
	var first: Actor = _enemy(HERE, [_plan(0, 0.5, 0.3)] as Array[AttackPlan])
	var second: Actor = _enemy(THERE, [_plan(0, 0.5, 0.3), _part(1)] as Array[AttackPlan])
	_pair(first, second)
	var own: Array[Vector3i] = _begun([first, second] as Array[Actor], 8.0).filter(func(one: Vector3i) -> bool: return one.y == 1)
	check(own.size() >= 4 and own.all(func(one: Vector3i) -> bool: return one.z == 0), "beside a partner who calls nobody it makes its own: %s" % [own])
	var calls: Actor = _enemy(HERE, [_caller(0, 1), _plan(1, 0.5, 0.3)] as Array[AttackPlan])
	var gone: Actor = _enemy(THERE, [_plan(0, 0.5, 0.3), _part(1)] as Array[AttackPlan])
	_pair(calls, gone)
	check(AIJoint.partner_for(_brain(calls), _brain(calls).profile.attack_plans[0]) == _brain(gone), "it has one to call")
	fx.enemies.erase(gone)
	gone.free()
	var alone: Array[Vector3i] = _begun([calls] as Array[Actor], 8.0)
	check(alone.size() >= 4 and alone.all(func(one: Vector3i) -> bool: return one.z == 1), "and once that one is gone, what it can by itself: %s" % [alone])


## Regression: its patience ran out while its partner was still at an attack of its own, so that one never came up.
func test_the_caller_waits_for_a_busy_partner_to_come_up() -> void:
	var first: Actor = _enemy(HERE, [_caller(0, 1, 60.0)] as Array[AttackPlan])
	var second: Actor = _enemy(HERE + Vector2(150.0, 0.0), [_plan(0, AIJoint.PATIENCE + 1.5, 30.0), _part(1)] as Array[AttackPlan], 120.0)
	_pair(first, second)
	for tick in roundi(5.0 / STEP):
		_tick([second] as Array[Actor])
		if _brain(second).state == AIBrain.State.ATTACK:
			break
	check(_brain(second).state == AIBrain.State.ATTACK, "it is busy")
	for tick in roundi(12.0 / STEP):
		_tick([first, second] as Array[Actor])
		if _brain(first).state == AIBrain.State.ATTACK:
			break
	check(_brain(first).state == AIBrain.State.ATTACK, "they made it")
	check(first.place().distance_to(second.place()) <= 60.0, "side by side: %.0f px" % first.place().distance_to(second.place()))


func test_the_one_called_comes_up_first() -> void:
	var first: Actor = _enemy(HERE, [_caller(0, 1, 60.0)] as Array[AttackPlan])
	var second: Actor = _enemy(HERE + Vector2(150.0, 0.0), [_plan(0, 0.3, 30.0), _part(1)] as Array[AttackPlan], 120.0)
	_pair(first, second)
	for tick in roundi(8.0 / STEP):
		_tick([first, second] as Array[Actor])
		if _brain(first).state == AIBrain.State.ATTACK:
			break
	check(_brain(first).state == AIBrain.State.ATTACK, "they made it")
	check(first.place().distance_to(second.place()) <= 60.0, "side by side: %.0f px" % first.place().distance_to(second.place()))


func test_the_caller_waits_only_so_long_for_one_who_cannot_come() -> void:
	var first: Actor = _enemy(HERE, [_caller(0, 1, 60.0)] as Array[AttackPlan])
	var second: Actor = _enemy(THERE, [_plan(0, 0.3, 30.0), _part(1)] as Array[AttackPlan])
	_pair(first, second)
	check(not _begun([first, second] as Array[Actor], AIJoint.PATIENCE + 3.0).filter(func(one: Vector3i) -> bool: return one.y == 0).is_empty(), "from where they stand, in the end")


## Regression: each waited for the other to take its part, for good.
func test_two_who_call_each_other_never_both_wait() -> void:
	var plans: Callable = func() -> Array[AttackPlan]:
		var call: AttackPlan = _caller(0, 1)
		call.urgent = true
		return [call, _part(1)] as Array[AttackPlan]
	var first: Actor = _enemy(HERE, plans.call())
	var second: Actor = _enemy(THERE, plans.call())
	_pair(first, second)
	var made: Array[Vector3i] = _begun([first, second] as Array[Actor], 10.0)
	check(made.size() >= 8, "%d halves" % made.size())
	check(made.any(func(one: Vector3i) -> bool: return one.z == 0), "one of them calls (with all alike, always the same)")


## Regression: a dazed partner was called as if it could come, so the caller threw one who stood still. The caller makes
## what it can by itself meanwhile, and the two of them go together again after it.
func test_a_dazed_partner_is_not_called() -> void:
	for urgent: bool in [false, true]:
		var call: AttackPlan = _caller(0, 1)
		call.urgent = urgent
		var first: Actor = _enemy(HERE, [call, _plan(1, 0.5, 0.3)] as Array[AttackPlan])
		var second: Actor = _enemy(THERE, [_plan(0, 0.5, 0.3), _part(1)] as Array[AttackPlan])
		_pair(first, second)
		fx.combat.daze(second, 4.0)
		var during: Array[Vector3i] = _begun([first, second] as Array[Actor], 3.8)
		check(during.size() >= 3 and during.all(func(one: Vector3i) -> bool: return one.z == (1 if one.y == 0 else 0)), "dazed (urgent %s): %s" % [urgent, during])
		var after: Array[Vector3i] = _begun([first, second] as Array[Actor], 8.0)
		check(after.any(func(one: Vector3i) -> bool: return one.y == 1 and one.z == 1), "up again, it is called (urgent %s): %s" % [urgent, after])
		for body: Actor in [first, second]:
			fx.enemies.erase(body)
			body.free()


## Regression: the caller's patience compared its partner's due time with its own clock; the clocks drift apart.
func test_its_patience_is_by_each_one_s_own_clock() -> void:
	var first: Actor = _enemy(HERE, [_caller(0, 1, 20.0)] as Array[AttackPlan])
	var second: Actor = _enemy(THERE, [_plan(0, 0.5, 0.3), _part(1)] as Array[AttackPlan])
	_pair(first, second)
	_brain(second).clock += 10.0
	_brain(second).attack_due += 10.0
	var made: Array[Vector3i] = _begun([first, second] as Array[Actor], AIJoint.PATIENCE + 2.0)
	check(made.any(func(one: Vector3i) -> bool: return one.y == 0), "it goes from where it stands after its patience, not ten seconds later")


## Regression: a partner freed without falling raised an error wherever a turn or a target of its own was asked for.
func test_a_freed_partner_is_minded_nowhere() -> void:
	var big: AttackPlan = _plan(0, 0.5, 0.3)
	big.takes_turn = true
	var first: Actor = _enemy(HERE, [big] as Array[AttackPlan])
	_brain(first).profile.parts_targets = true
	var second: Actor = _enemy(THERE, [_plan(0, 0.5, 0.3)] as Array[AttackPlan])
	_pair(first, second)
	fx.enemies.erase(second)
	second.free()
	check(_begun([first] as Array[Actor], 6.0).size() >= 3, "it fights on")


## Regression: the Crutch and the Cane turned on each other whenever a shot of the one brushed the other.
func test_a_partner_is_owed_no_grudge() -> void:
	var first: Actor = _enemy(HERE, [_plan(0, 0.5, 0.5)] as Array[AttackPlan])
	var second: Actor = _enemy(THERE, [_plan(0, 0.5, 0.5)] as Array[AttackPlan])
	_brain(first).hurt_by(second.id)
	check_equal(_brain(first).grudge, second, "any other teammate's hit is answered")
	_brain(first).grudge = null
	_pair(first, second)
	_brain(first).hurt_by(second.id)
	check_equal(_brain(first).grudge, null, "a partner's is not")


func test_a_plan_names_what_is_wrong_with_it() -> void:
	var both: AttackPlan = _caller(0, 1)
	both.called = true
	check(not both.problems(1, true).is_empty(), "it calls or is called, not both")
	var lone: AttackPlan = _plan(0, 1.0, 1.0)
	lone.meets = 50.0
	check(not lone.problems(1, true).is_empty(), "it meets nobody it does not call")
	check(_caller(0, 1, 50.0).problems(1, true).is_empty() and _part(0).problems(1, true).is_empty(), "each half is sound")
