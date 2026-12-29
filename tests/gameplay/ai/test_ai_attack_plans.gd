extends "res://tests/support/suite.gd"
## A body's attacks one after another (graveyard GY10, `AttackPlan`, `AIAttackPlans`; gameplay/ai/README.md,
## "Attacks in turn"): how the next is drawn, their seconds and pauses, a list longer than its hands, two staffs at once, the aim held or following, what
## warns of them, and what is wrong with a plan.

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
	if not plans.any(func(plan: AttackPlan) -> bool: return plan.opens):
		plans[0].opens = true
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
	AIAttackPlans.restart(Fixture.ai(body).brain)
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


func test_one_after_another_with_a_pause() -> void:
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


## Regression: an attack whose staffs cast one time (`once`) never let go of the button, so a staff ready again before
## the attack's end wound up a second time.
func test_one_that_casts_once_lets_go() -> void:
	for once: bool in [false, true]:
		before_each() if once else null
		var plan: AttackPlan = _plan([0], 4.0, 1.0)
		plan.once = once
		var body: Actor = _enemy(1, [plan] as Array[AttackPlan], 0.4)
		body.caster.staff_of(0).pours = false
		var winds: int = 0
		var was: bool = false
		for i in roundi(4.0 / STEP):
			_tick(body)
			var now: bool = body.caster.is_winding(0)
			winds += 1 if now and not was else 0
			was = now
		check(winds == 1 if once else winds > 1, "once %s: it winds up %d times" % [once, winds])
		fx.free_all() if not once else null


func test_the_first_waits_for_its_fight_to_open() -> void:
	var body: Actor = _enemy(1, [_plan([0], 0.5, 0.5)] as Array[AttackPlan])
	var brain: AIBrain = Fixture.ai(body).brain
	brain.profile.attack_first = 1.0
	AIAttackPlans.restart(brain)
	var bits: PackedInt32Array = _held(body, roundi(1.4 / STEP))
	check(not bits.slice(0, roundi(0.95 / STEP)).has(1), "none in its first second")
	check(bits.has(1), "then it begins")


func test_two_at_once_the_second_a_little_behind() -> void:
	var body: Actor = _enemy(2, [_plan([1, 0], 2.0, 1.0, 0.5)] as Array[AttackPlan])
	var held: PackedInt32Array = _held(body, roundi(2.6 / STEP))
	check(absf((held.find(3) - held.find(2)) * STEP - 0.5) <= 0.1, "the second %.2f s behind" % ((held.find(3) - held.find(2)) * STEP))
	check(held.has(2) and not held.has(1), "both to the end")


func test_it_stands_while_it_attacks_and_holds_its_line_or_follows() -> void:
	for follows: bool in [false, true]:
		before_each() if follows else null
		var body: Actor = _enemy(1, [_plan([0], 1.5, 1.0, 0.0, follows)] as Array[AttackPlan])
		for i in roundi(3.0 / STEP):
			if Fixture.ai(body).brain.state == AIBrain.State.ATTACK:
				break
			_tick(body)
		check_equal(Fixture.ai(body).brain.state, AIBrain.State.ATTACK, "it attacks")
		var from: Vector2 = body.place()
		var line: Vector2 = body.aim
		fx.players[0].set_local_place(from + Vector2(100.0, 0.0))
		_held(body, roundi(1.0 / STEP))
		check(body.place().distance_to(from) < 1.0, "it stands")
		var way: Vector2 = body.aim.normalized()
		check(way.dot(Vector2.RIGHT) > 0.95 if follows else way.dot(line.normalized()) > 0.99, "follows %s: %s" % [follows, way])
		fx.free_all() if not follows else null


## Regression: a body looking for a clear line (`REPOSITION`) never came back to its attacks: up against a
## wall it chose the same way again for good, and the Last Mourner stood there silent.
func test_a_due_attack_waits_for_no_clear_line() -> void:
	var body: Actor = _enemy(1, [_plan([0], 1.0, 0.5)] as Array[AttackPlan])
	var brain: AIBrain = Fixture.ai(body).brain
	for i in roundi(4.0 / STEP):
		_tick(body)
		if brain.state == AIBrain.State.ATTACK:
			return check(true, "it attacks")
		brain.state = AIBrain.State.REPOSITION
		brain._state_left = 1.0
	check(false, "it never attacked")


## Regression: a wind-up held back (a chill, a freeze) past the pause ran into the next attack.
func test_no_attack_starts_while_the_last_winds_up() -> void:
	var body: Actor = _enemy(2, [_plan([0], 0.5, 0.2), _plan([1], 0.5, 0.2)] as Array[AttackPlan], 0.9)
	var brain: AIBrain = Fixture.ai(body).brain
	var overlaps: int = 0
	var begun: int = 0
	var was: AIBrain.State = brain.state
	for i in roundi(8.0 / STEP):
		_tick(body)
		if brain.state == AIBrain.State.ATTACK and was != AIBrain.State.ATTACK:
			begun += 1
		if brain.state == AIBrain.State.ATTACK and body.caster.is_winding(0) and body.caster.is_winding(1):
			overlaps += 1
		was = brain.state
	check(begun >= 4 and overlaps == 0, "%d attacks, %d ticks of two at once" % [begun, overlaps])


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


## The owner, 2026-12-22: "somewhat random as to which it uses, but maybe weighted towards attack that have
## not been used yet", and a set opening.
func test_the_next_is_drawn_and_all_come_round() -> void:
	var plans: Array[AttackPlan] = []
	for at in 6:
		plans.append(_plan([at % 4], 1.0, 1.0))
	plans[2].opens = true
	var found: PackedInt32Array = []
	var body: Actor = _enemy(4, plans)
	var brain: AIBrain = Fixture.ai(body).brain
	check_equal(brain.attack_next, 2, "the one that opens is first")
	for n in 300:
		found.append(brain.attack_next)
		AIAttackPlans.draw(brain)
	var orders: Dictionary[int, bool] = {}
	for n in range(1, found.size()):
		check(found[n] != found[n - 1], "never the same twice running (draw %d)" % n)
		if n % 6 == 0:
			orders[hash(found.slice(n - 6, n))] = true
	check(orders.size() > 20, "in no set order: %d of 49" % orders.size())
	for at in 6:
		var last: int = -1
		for n in found.size():
			if found[n] == at:
				check(n - last <= 6 + 3 + 6, "attack %d after %d draws" % [at, n - last])
				last = n
		check(absi(found.count(at) - 50) <= 12, "attack %d %d times of 300" % [at, found.count(at)])


func test_a_heavier_one_and_one_that_leans_come_more() -> void:
	var plans: Array[AttackPlan] = []
	for at in 4:
		plans.append(_plan([at], 1.0, 1.0))
	plans[1].far_lean = 1.0
	plans[2].far_lean = -1.0
	var body: Actor = _enemy(4, plans)
	var brain: AIBrain = Fixture.ai(body).brain
	for far: bool in [true, false]:
		fx.players[0].set_local_place(START + Vector2(300.0 if far else 30.0, 0.0))
		check_equal(AIAttackPlans.far_share(brain), 1.0 if far else 0.0, "how far they stand")
		var found := PackedInt32Array()
		for n in 400:
			AIAttackPlans.draw(brain)
			found.append(brain.attack_next)
		var leant: int = found.count(1) - found.count(2)
		check(leant > 15 if far else leant < -15, "far %s: %d and %d" % [far, found.count(1), found.count(2)])
		check(mini(found.count(1), found.count(2)) > 40, "a lean, no rule")


## The owner, 2026-12-22: the pauses get shorter as its health falls, with a floor.
func test_its_pauses_shorten_as_its_health_falls() -> void:
	var body: Actor = _enemy(2, [_plan([0], 1.0, 2.0), _plan([1], 1.0, 2.0)] as Array[AttackPlan])
	var brain: AIBrain = Fixture.ai(body).brain
	check_equal(AIAttackPlans.pause_after(brain, brain.profile.attack_plans[0]), 2.0, "whole at full health")
	brain.profile.attack_pause_least = 0.5
	body.health.health = body.health.max_health * 0.5
	check(is_equal_approx(AIAttackPlans.pause_after(brain, brain.profile.attack_plans[0]), 1.5), "less at half")
	body.health.health = 0.0
	check(is_equal_approx(AIAttackPlans.pause_after(brain, brain.profile.attack_plans[0]), 1.0), "never under its floor")


## A list longer than a body's hands: each attack's staffs are taken onto the hands unused for longest.
func test_a_list_longer_than_its_hands() -> void:
	var plans: Array[AttackPlan] = []
	for at in 3:
		plans.append(_plan([at * 2, at * 2 + 1], 0.5, 0.3))
	var body: Actor = _enemy(6, plans)
	var brain: AIBrain = Fixture.ai(body).brain
	check_equal(body.caster.staff_count, 4, "four hands")
	var seen: Dictionary[int, bool] = {}
	var before := PackedInt32Array()
	var casts: int = 0
	for i in roundi(8.0 / STEP):
		var was: AIBrain.State = brain.state
		var shots: int = fx.projectiles.get_count()
		_tick(body)
		casts += maxi(fx.projectiles.get_count() - shots, 0)
		if brain.state != AIBrain.State.ATTACK or was == AIBrain.State.ATTACK:
			continue
		var plan: AttackPlan = AIAttackPlans.current(brain)
		var hands := PackedInt32Array()
		for at: int in plan.staffs:
			seen[at] = true
			var hand: int = AIAttackPlans.hand_of(brain, at)
			check(hand >= 0, "staff %d is on a hand" % at)
			check(not before.has(hand), "not on one the attack before just used")
			check_equal(body.inventory.hands()[hand] >= 0, true, "its inventory holds it too")
			hands.append(hand)
		before = hands
	check_equal(seen.size(), 6, "every staff cast: %s" % [seen.keys()])
	check(casts > 6, "and they do: %d" % casts)


## Regression: a staff no attack has lost its hand to the first staff taken up, and never came back.
func test_a_staff_no_attack_has_keeps_its_hand() -> void:
	var body: Actor = _enemy(6, [_plan([1], 0.4, 0.1), _plan([2, 3], 0.4, 0.1), _plan([4], 0.4, 0.1), _plan([5], 0.4, 0.1)] as Array[AttackPlan])
	var own_staff: StaffBase = body.caster.staff_of(0)
	var up: Dictionary[int, bool] = {}
	for i in roundi(12.0 / STEP):
		_tick(body)
		for at in range(4, 6):
			if AIAttackPlans.hand_of(Fixture.ai(body).brain, at) >= 0:
				up[at] = true
	check_equal(up.size(), 2, "the two past its hands were taken up")
	check(body.caster.staff_of(0) == own_staff, "the one no attack has is on its hand still")
	var profile: AIProfile = Fixture.ai(body).brain.profile
	profile.attack_plans[1] = _plan([1, 2, 3, 4], 0.4, 0.1)
	check_equal(profile.attack_plan_problems(body.staff_entries(), 4).size(), 1, "an attack of four staffs with three hands left for it is told")


## Regression: asked which staff its telegraph is for before it has its actor (a snapshot taken in an attack is
## put back member by member), it broke off with an error.
func test_put_back_in_an_attack_before_its_actor_it_answers() -> void:
	var brain := AIBrain.new()
	brain.state = AIBrain.State.ATTACK
	brain.chosen = 2
	check_equal(brain.telegraph_staff(), 2, "the staff it last pressed")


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
	data = Fixture.staffed([[&"bolt"], [&"bolt"], [&"bolt"], [&"bolt"], [&"bolt"]])
	check_equal(data.problems().size(), 1, "five staffs and no attacks: %s" % data.problems())
	data.profile = AIProfile.new()
	data.profile.attack_plans = [_plan([0], 5.0, 1.0)] as Array[AttackPlan]
	check_equal(data.problems().size(), 1, "a fifth no attack takes up: %s" % data.problems())
	data.profile = AIProfile.new()
	data.profile.attack_plans = [_plan([4], 5.0, 1.0)] as Array[AttackPlan]
	check_equal(data.problems().size(), 1, "no hand is left for the fifth: %s" % data.problems())
	data.profile = AIProfile.new()
	data.profile.attack_plans = [_plan([4], 5.0, 1.0), _plan([0], 5.0, 1.0)] as Array[AttackPlan]
	check_equal(data.problems(), PackedStringArray(), "sound")


## An attack that follows its target stops for the last `aim_lock` seconds of the wind-up, and says so once:
## what it warned of is where it goes.
func test_one_that_follows_stands_still_before_it_hits() -> void:
	var body: Actor = _enemy(1, [_plan([0], 1.5, 1.0, 0.0, true)] as Array[AttackPlan], 0.8)
	var brain: AIBrain = Fixture.ai(body).brain
	brain.profile.aim_lock = 0.3
	var told: Array[int] = []
	body.events.aim_locked.connect(func(actor: int, _staff: int) -> void: told.append(actor))
	var held: Vector2 = Vector2.ZERO
	for i in roundi(4.0 / STEP):
		_tick(body)
		fx.players[0].set_local_place(body.place() + Vector2.from_angle(i * 0.02) * 100.0)
		if brain.state != AIBrain.State.ATTACK or not body.caster.is_winding(0):
			if held != Vector2.ZERO:
				break
			continue
		if body.caster.wind_left(0) > 0.3:
			check(told.is_empty(), "it follows till then")
		elif held == Vector2.ZERO:
			held = body.aim
		elif body.caster.wind_left(0) > STEP:
			check(body.aim.is_equal_approx(held), "its line stands still, %.2f s left" % body.caster.wind_left(0))
	check(held != Vector2.ZERO, "it came to its lock")
	check_equal(told, [body.id] as Array[int], "told once")


## An attack over in the middle of a wind-up sees it out: the line it locked is still where the cast goes.
func test_a_wind_up_outlasting_its_attack_keeps_its_line() -> void:
	var body: Actor = _enemy(1, [_plan([0], 0.6, 1.0, 0.0, true)] as Array[AttackPlan], 0.8)
	var brain: AIBrain = Fixture.ai(body).brain
	brain.profile.aim_lock = 0.3
	var held: Vector2 = Vector2.ZERO
	var left: float = INF
	for i in roundi(4.0 / STEP):
		_tick(body)
		fx.players[0].set_local_place(body.place() + Vector2.from_angle(i * 0.02) * 100.0)
		if not body.caster.is_winding(0):
			if held != Vector2.ZERO:
				break
			continue
		left = body.caster.wind_left(0)
		if left <= 0.3 and held == Vector2.ZERO:
			held = body.aim
		elif held != Vector2.ZERO and left > STEP:
			check(body.aim.is_equal_approx(held), "its line stands still, %.2f s left" % left)
	check(held != Vector2.ZERO and left < 0.1, "it was seen out: %.2f s left at the last" % left)
	check(_ends(brain, 1.0), "then the attack is over")


func _ends(brain: AIBrain, most: float) -> bool:
	for i in roundi(most / STEP):
		if brain.state != AIBrain.State.ATTACK:
			return true
		_tick(brain.actor)
	return false


## The attack it starts at each start within `seconds`, as (its place, the second it started).
func _starts(body: Actor, seconds: float) -> Array[Vector2]:
	var brain: AIBrain = Fixture.ai(body).brain
	var found: Array[Vector2] = []
	var was: bool = false
	for i in roundi(seconds / STEP):
		_tick(body)
		var on: bool = brain.state == AIBrain.State.ATTACK
		if on and not was:
			found.append(Vector2(brain.attack_next, i * STEP))
		was = on
	return found


func test_one_with_a_clock_comes_when_it_is_time_and_no_sooner() -> void:
	var clocked: AttackPlan = _plan([2], 0.5, 0.25)
	clocked.every = 6.0
	clocked.urgent = true
	var body: Actor = _enemy(3, [_plan([0], 0.5, 0.25), _plan([1], 0.5, 0.25), clocked] as Array[AttackPlan])
	fx.players[0].health.max_health = 100000.0
	fx.players[0].health.reset(100000.0)
	var at: Array[float] = []
	for start: Vector2 in _starts(body, 20.0):
		if int(start.x) == 2:
			at.append(start.y)
	check_equal(at.size(), 3, "at 3, 9 and 15 s: %s" % [at])
	check(at[0] >= 3.0 and at[0] < 4.0, "half its clock before the first: %s" % at[0])
	for n in range(1, at.size()):
		check(at[n] - at[n - 1] >= 6.0 and at[n] - at[n - 1] < 7.0, "then its whole clock, one attack late at most: %s" % [at])


func test_one_for_its_charges() -> void:
	var spends: AttackPlan = _plan([2], 0.5, 0.25)
	spends.charge_least = 3
	spends.urgent = true
	var body: Actor = _enemy(3, [_plan([0], 0.5, 0.25), _plan([1], 0.5, 0.25), spends] as Array[AttackPlan])
	check(not _starts(body, 8.0).any(func(start: Vector2) -> bool: return int(start.x) == 2), "never without them")
	body.sky_call = SkyCall.new()
	body.sky_call.setup(body)
	body.sky_call.charges = 3
	var starts: Array[Vector2] = _starts(body, 2.5)
	body.sky_call.free()
	body.sky_call = null
	check(starts.any(func(start: Vector2) -> bool: return int(start.x) == 2), "at once with them: %s" % [starts])


## One for a party (`AttackPlan.players_least`) never comes to one who plays alone.
func test_one_for_a_party_comes_only_to_one() -> void:
	for count in [1, 2, 4]:
		after_each()
		before_each()
		var shared: AttackPlan = _plan([2], 0.5, 0.25)
		shared.players_least = 2
		var body: Actor = _enemy(3, [_plan([0], 0.5, 0.25), _plan([1], 0.5, 0.25), shared] as Array[AttackPlan])
		body.players = count
		check_equal(_starts(body, 8.0).any(func(start: Vector2) -> bool: return int(start.x) == 2), count >= 2, "with %d players" % count)


## One for a lone player (`AttackPlan.players_most`) never comes to a party.
func test_one_for_a_lone_player_comes_to_no_party() -> void:
	for count in [1, 2, 4]:
		after_each()
		before_each()
		var own_one: AttackPlan = _plan([2], 0.5, 0.25)
		own_one.players_most = 1
		var body: Actor = _enemy(3, [_plan([0], 0.5, 0.25), _plan([1], 0.5, 0.25), own_one] as Array[AttackPlan])
		body.players = count
		check_equal(_starts(body, 8.0).any(func(start: Vector2) -> bool: return int(start.x) == 2), count == 1, "with %d players" % count)


## What never comes to as many as play does not put off what has waited too long.
func test_one_for_others_does_not_count_for_what_is_overdue() -> void:
	var plans: Array[AttackPlan] = [_plan([0], 0.5, 0.25), _plan([1], 0.5, 0.25)]
	for more in 4:
		var other: AttackPlan = _plan([2], 0.5, 0.25)
		other.players_least = 2
		plans.append(other)
	plans[0].weight = 100.0
	plans[1].weight = 0.01
	var brain: AIBrain = (_enemy(3, plans).controller as AIController).brain
	AIAttackPlans.restart(brain)
	brain.attack_waits[1] = 3
	AIAttackPlans.draw(brain)
	check_equal(brain.attack_next, 1, "two there are: three draws are enough")


## Data that would leave a lone player unattacked, or wait for a party in a fixed order, says so.
func test_one_for_a_party_cannot_be_all_there_is() -> void:
	var staffs: Array[StaffCards] = [Fixture.staff_entry([&"bolt"]), Fixture.staff_entry([&"bolt"])]
	var shared: AttackPlan = _plan([0], 0.5, 0.25)
	var plain: AttackPlan = _plan([1], 0.5, 0.25)
	var profile := AIProfile.new()
	profile.attack_plans = [shared, plain] as Array[AttackPlan]
	shared.players_least = 2
	check_equal(profile.attack_plan_problems(staffs, 4), PackedStringArray(), "one of two is sound")
	check(shared.is_drawn_by_state(), "it has no place in a fixed order")
	plain.players_least = 2
	check_equal(profile.attack_plan_problems(staffs, 4).size(), 1, "but not both")
	plain.players_least = 1
	plain.players_most = 1
	check_equal(profile.attack_plan_problems(staffs, 4), PackedStringArray(), "one for one, one for a party")
	shared.players_least = 3
	check_equal(profile.attack_plan_problems(staffs, 4).size(), 1, "nothing for two")
	shared.players_least = 5
	check(not shared.problems(2, false).is_empty(), "nor for more than there can be")


## A wave already on the body when it comes to begin (BJ7): too late to ride, so it makes another.
func test_it_lets_a_wave_go_by_that_it_would_miss() -> void:
	fx.bus.tide_looked.connect(func(_actor: int, _at: Vector2, look: TideLook) -> void: look.note(0.1, Vector2.LEFT))
	var ride: AttackPlan = _plan([1], 0.6, 0.2)
	ride.on_wave = 0.5
	ride.weight = 100.0
	var body: Actor = _enemy(2, [_plan([0], 0.6, 0.2), ride] as Array[AttackPlan])
	var held: int = 0
	for i in roundi(4.0 / STEP):
		_tick(body)
		held |= body.intent.held_bits
	check_equal(held, 1, "only the other staff is used")


## An attack that rides a wave (BJ7): held back until the wave is so near, and aimed the way it runs.
func test_it_rides_the_wave() -> void:
	var clock: Array[float] = [4.0]
	fx.bus.tide_looked.connect(func(_actor: int, _at: Vector2, look: TideLook) -> void: look.note(clock[0], Vector2.LEFT))
	var ride: AttackPlan = _plan([1], 0.6, 0.2)
	ride.on_wave = 0.5
	ride.weight = 100.0
	var body: Actor = _enemy(2, [_plan([0], 0.6, 0.2), ride] as Array[AttackPlan])
	var began: float = -1.0
	while clock[0] > 0.0:
		clock[0] -= STEP
		_tick(body)
		if body.intent.held_bits & 2 != 0:
			began = clock[0]
			break
	check(began > 0.4 and began <= 0.51, "it begins %.2f s before the wave" % began)
	check(body.aim.dot(Vector2.LEFT) > 0.99, "the wave's way, not its target's: %s" % body.aim)
	ride.follows = true
	check_equal(ride.problems(2, false).size(), 1, "it cannot follow its target too")


func test_it_waits_before_its_first_attack_and_only_that() -> void:
	var body: Actor = _enemy(1, [_plan([0], 0.5, 0.5)] as Array[AttackPlan])
	Fixture.ai(body).brain.profile.attack_first = 2.0
	AIAttackPlans.restart(Fixture.ai(body).brain)
	var held: PackedInt32Array = _held(body, roundi(4.5 / STEP))
	var first: int = held.find(1)
	check(first >= roundi(1.9 / STEP) and first <= roundi(2.4 / STEP), "its first comes after its wait (%.2f s)" % (first * STEP))
	var ends: int = held.find(0, first)
	check(ends > 0 and held.find(1, ends) - ends < roundi(1.0 / STEP), "its next after its pause alone (%.2f s)" % ((held.find(1, ends) - ends) * STEP))


## An attack that leaves its body open (`AttackOpening`): it stands, does nothing, is hurt more, and goes on.
func test_an_attack_may_leave_it_open() -> void:
	var plan: AttackPlan = _plan([0], 0.5, 0.2)
	plan.opening = AttackOpening.new()
	plan.opening.cue = &"proud"
	plan.opening.seconds = 1.0
	plan.opening.takes = 1.5
	var body: Actor = _enemy(1, [plan] as Array[AttackPlan])
	var brain: AIBrain = Fixture.ai(body).brain
	for i in roundi(4.0 / STEP):
		_tick(body)
		if brain.state == AIBrain.State.OPEN:
			break
	check_equal(brain.state, AIBrain.State.OPEN, "open once its attack is over")
	check_equal(body.seen.opens_by(), &"proud", "its look hears by what gesture")
	var from: Vector2 = body.place()
	var health: float = body.health.health
	fx.combat.hit(0, body, 4.0)
	check(is_equal_approx(health - body.health.health, 6.0), "a hit takes half as much again (%.1f)" % (health - body.health.health))
	var steps: int = 0
	while brain.state == AIBrain.State.OPEN and steps < 100:
		_tick(body)
		steps += 1
	check(absf(steps * STEP - 1.0) <= 0.15, "for as long as it says (%.2f s)" % (steps * STEP))
	check(body.place().distance_to(from) < 1.0, "it stood")
	check_equal(body.seen.opens_by(), &"", "then it is over")
	health = body.health.health
	fx.combat.hit(0, body, 4.0)
	check(is_equal_approx(health - body.health.health, 4.0), "and a hit takes what it takes")


func test_a_daze_or_a_phase_ends_an_opening() -> void:
	var body: Actor = _enemy(1, [_plan([0], 0.5, 0.2)] as Array[AttackPlan])
	fx.combat.open_guard(body, 2.0, 1.5)
	check(fx.combat.open_left(body) > 1.0, "open")
	fx.combat.daze(body, 0.5)
	check_equal(fx.combat.open_left(body), 0.0, "dazed, it is not")


## An attack may name the one made right after it (`AttackPlan.then`), with no draw; one that cannot be made then is drawn
## as ever; and a name that is no other attack of the profile is caught.
func test_one_may_name_the_one_after_it() -> void:
	var plans: Array[AttackPlan] = [_plan([0], 0.4, 0.2), _plan([1], 0.4, 0.2), _plan([2], 0.4, 0.2)]
	plans[0].then = 2
	plans[2].weight = 0.01
	var body: Actor = _enemy(3, plans)
	var brain: AIBrain = Fixture.ai(body).brain
	var made: Array[int] = []
	var was: AIBrain.State = brain.state
	for i in roundi(12.0 / STEP):
		_tick(body)
		if brain.state == AIBrain.State.ATTACK and was != AIBrain.State.ATTACK:
			made.append(brain.attack_next)
		was = brain.state
	check(made.count(0) >= 3, "it came round: %s" % [made])
	for n in made.size() - 1:
		check(made[n] != 0 or made[n + 1] == 2, "the third after each first: %s" % [made])
	plans[2].alone = true
	brain.actor.circled_by = 1
	AIAttackPlans.take(brain, 0)
	AIAttackPlans.finish(brain)
	check_equal(brain.attack_next, 1, "one that cannot be made is passed over")
	for wrong: int in [0, 3]:
		plans[0].then = wrong
		check_equal(body.data.problems().size(), 1, "%d is no other attack of its own" % wrong)


## An attack may take no stagger while it is under way (`AttackPlan.takes_stagger`): no hit breaks its cast, each hurts as
## ever, and once it is over the meter fills again. From its first: a boss begins that before Combat has its row, and the
## rate it said then was lost.
func test_one_may_not_be_broken() -> void:
	var plan: AttackPlan = _plan([0], 1.0, 1.0)
	plan.takes_stagger = 0.0
	var body: Actor = _enemy(1, [plan] as Array[AttackPlan], 0.6)
	var brain: AIBrain = Fixture.ai(body).brain
	var broke: Array[int] = [0]
	body.events.cast_interrupted.connect(func(_by: int, _staff: int, _tag: int) -> void: broke[0] += 1)
	for i in roundi(3.0 / STEP):
		_tick(body)
		if body.caster.is_winding(0):
			break
	var health: float = body.health.health
	fx.combat.hit(0, body, health * 0.4)
	_tick(body)
	check_equal(broke[0], 0, "a hard hit does not break it")
	check(body.caster.is_winding(0), "it winds up still")
	check(body.health.health < health, "and is hurt")
	for i in roundi(3.0 / STEP):
		if brain.state != AIBrain.State.ATTACK:
			break
		_tick(body)
	check(not brain.braced, "over, it is as it was")
	fx.combat.hit(0, body, health * 0.3)
	check(fx.combat.stagger_of(body).x > 0.0, "and its meter fills")


## An attack done with what the body carries before it (`AttackPlan.needs_front`) is passed over while that is broken.
func test_one_done_with_its_front_waits_until_it_has_one() -> void:
	var plans: Array[AttackPlan] = [_plan([0], 0.3, 0.1), _plan([1], 0.3, 0.1)]
	plans[1].needs_front = true
	var body: Actor = _enemy(2, plans)
	var brain: AIBrain = Fixture.ai(body).brain
	AIAttackPlans.finish(brain)
	check_equal(brain.attack_next, 0, "with no front at all it is never made")
	var guard := FrontGuard.new()
	guard.wears = FrontWear.new()
	body.add_child(guard)
	body.front_guard = guard
	AIAttackPlans.finish(brain)
	check_equal(brain.attack_next, 1, "with one it is")
	guard.broken = true
	AIAttackPlans.finish(brain)
	AIAttackPlans.finish(brain)
	check_equal(brain.attack_next, 0, "broken, it waits")
