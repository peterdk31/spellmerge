extends "res://tests/support/suite.gd"
## A body's attacks one after another (graveyard GY10, `AttackPlan`, `AIAttackPlans`; gameplay/ai/README.md,
## "Attacks in turn"): their order, seconds and pauses, two staffs at once, the aim held or following, what
## warns of them, and what is wrong with a plan. And a staff that pours, whose rings turn as it says.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = Fixture.STEP
const START := Vector2(200.0, 200.0)

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	fx.players[0].set_local_place(Vector2(200.0, 100.0))


func after_each() -> void:
	fx.free_all()


func _plan(staffs: Array, seconds: float, pause: float, gap: float = 0.0, follows: bool = false) -> AttackPlan:
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array(staffs)
	plan.seconds = seconds
	plan.pause = pause
	plan.gap = gap
	plan.follows = follows
	return plan


## An enemy with `many` bolt staffs that wind up for `wind_up` and pour, and makes `plans`.
func _enemy(many: int, plans: Array[AttackPlan], wind_up: float = 0.2) -> Actor:
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.reaction = 0.05
	profile.rest_scale = 0.0
	profile.attack_plans = plans
	var data: EnemyBase = Fixture.staffed([])
	for at in many:
		var entry: StaffCards = Fixture.staff_entry([&"bolt"], 1000.0, 1000.0, 0.1, wind_up)
		entry.staff.pours = true
		data.staffs.append(entry)
	data.contact_damage = 0
	data.move_speed = 60.0
	data.profile = profile
	check_equal(data.problems(), PackedStringArray(), "sound data")
	var body: Actor = fx.imp(START, data)
	Fixture.ai(body).brain.profile = profile
	return body


func _tick(body: Actor) -> void:
	body.tick_step(STEP)
	fx.combat.step(STEP)
	fx.projectiles.step(STEP)
	fx.spells.step(STEP)


## Which of its staffs it holds down after each of `ticks` steps, as bits.
func _held(body: Actor, ticks: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for i in ticks:
		_tick(body)
		found.append(body.intent.held_bits)
	return found


func test_one_after_another_with_a_pause_then_from_the_first() -> void:
	var body: Actor = _enemy(2, [_plan([0], 1.0, 0.5), _plan([1], 0.5, 0.5)] as Array[AttackPlan])
	var seen: Array[Vector2i] = []
	for bits: int in _held(body, roundi(4.4 / STEP)):
		if seen.is_empty() or seen[-1].x != bits:
			seen.append(Vector2i(bits, 0))
		seen[-1].y += 1
	if seen[0].x == 0:
		seen.pop_front()
	check_equal(seen.map(func(row: Vector2i) -> int: return row.x).slice(0, 6), [1, 0, 2, 0, 1, 0], "the first, a pause, the second, a pause, the first")
	for n in 4:
		check(absf(seen[n].y * STEP - [1.0, 0.5, 0.5, 0.5][n]) <= 0.15, "part %d lasts %.2f s" % [n, seen[n].y * STEP])


func test_two_at_once_the_second_a_little_behind() -> void:
	var body: Actor = _enemy(2, [_plan([1, 0], 2.0, 1.0, 0.5)] as Array[AttackPlan])
	var held: PackedInt32Array = _held(body, roundi(2.6 / STEP))
	check(absf((held.find(3) - held.find(2)) * STEP - 0.5) <= 0.1, "the second %.2f s behind" % ((held.find(3) - held.find(2)) * STEP))
	check(held.has(2) and not held.has(1), "both to the end")


func test_it_stands_while_it_attacks_and_holds_its_line_or_follows() -> void:
	for follows: bool in [false, true]:
		before_each() if follows else null
		var body: Actor = _enemy(1, [_plan([0], 1.5, 1.0, 0.0, follows)] as Array[AttackPlan])
		while Fixture.ai(body).brain.state != AIBrain.State.ATTACK:
			_tick(body)
		var from: Vector2 = body.place()
		var line: Vector2 = body.aim
		fx.players[0].set_local_place(from + Vector2(100.0, 0.0))
		_held(body, roundi(1.0 / STEP))
		check(body.place().distance_to(from) < 1.0, "it stands")
		var way: Vector2 = body.aim.normalized()
		check(way.dot(Vector2.RIGHT) > 0.95 if follows else way.dot(line.normalized()) > 0.99, "follows %s: %s" % [follows, way])
		fx.free_all() if not follows else null


func test_only_its_plans_cast_their_staffs() -> void:
	var body: Actor = _enemy(2, [_plan([0], 0.5, 2.0)] as Array[AttackPlan])
	var number: int = body.caster.number
	var others: int = 0
	for i in roundi(2.2 / STEP):
		_tick(body)
		if Fixture.ai(body).brain.state != AIBrain.State.ATTACK and body.caster.is_winding(0):
			check(false, "staff 0 wound up outside its attack")
			return
		others += 1 if fx.spells.cooldown_left(number, 1) > 0.0 else 0
	check(others > 10, "a staff no plan names is its behaviours'")


func test_it_warns_once_then_pours() -> void:
	var body: Actor = _enemy(1, [_plan([0], 2.0, 0.6)] as Array[AttackPlan], 0.4)
	var ai: AIController = Fixture.ai(body)
	var warned: Array[float] = [0.0]
	var was: bool = false
	var starts: int = 0
	var shots: int = 0
	for i in roundi(1.9 / STEP):
		var before: int = fx.projectiles.get_count()
		_tick(body)
		shots += maxi(fx.projectiles.get_count() - before, 0)
		var now: bool = ai.is_telegraphing()
		starts += 1 if now and not was else 0
		if now and was:
			check(ai.telegraph_progress() >= warned[-1], "it only goes on")
		warned.append(ai.telegraph_progress())
		was = now
	check_equal(starts, 1, "one warning for the whole stream")
	check(warned.max() > 0.8, "that runs to its end: %s" % warned.max())
	check(body.caster.number >= 0 and shots > 2, "and %d shots of it" % shots)


func test_a_new_phase_starts_its_own_attacks_and_lets_go() -> void:
	var body: Actor = _enemy(2, [_plan([0], 5.0, 1.0), _plan([1], 5.0, 1.0)] as Array[AttackPlan])
	_held(body, roundi(1.0 / STEP))
	check(body.intent.is_held(0), "the first under way")
	var next: AIProfile = Fixture.ai(body).brain.profile.duplicate() as AIProfile
	next.attack_plans = [_plan([1], 1.0, 1.0)] as Array[AttackPlan]
	Fixture.ai(body).brain.transition(0.2, next)
	check(not body.intent.is_held(0), "let go")
	check(_held(body, roundi(1.0 / STEP)).has(2), "then the new phase's first")


func test_a_plan_says_what_is_wrong_with_it() -> void:
	check_equal(_plan([0, 1], 5.0, 1.0, 1.0).problems(2, false).size(), 0, "sound")
	for row: Array in [[_plan([], 5.0, 1.0), "no staff"], [_plan([2], 5.0, 1.0), "a staff it has not"], [_plan([0, 0], 5.0, 1.0), "one twice"], [_plan([0], 0.0, 1.0), "no time"], [_plan([0], 5.0, -1.0), "a pause below 0"], [_plan([0, 1], 1.0, 1.0, 1.0), "a second that never starts"]]:
		check_equal((row[0] as AttackPlan).problems(2, false).size(), 1, row[1])
	var there: AttackPlan = _plan([0], 5.0, 1.0)
	there.at_rest = true
	check_equal(there.problems(1, false).size(), 1, "made at a place it has not")
	check_equal(there.problems(1, true).size(), 0, "sound with one")
	var data: EnemyBase = Fixture.staffed([[&"bolt"]])
	data.profile = AIProfile.new()
	data.profile.attack_plans = [_plan([3], 5.0, 1.0)] as Array[AttackPlan]
	check_equal(data.problems().size(), 1, "the enemy's data tells it: %s" % data.problems())
