extends "res://tests/support/suite.gd"
## A staff that stands where it was planted and casts on under its body's next attacks (`AttackPlan.stays`, `AIStands`,
## `Spells.stand_staff`). A small enemy made here, in a small world.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = Fixture.STEP
const FOOT := Vector2(20.0, 0.0)

var fx: Fixture
## Its casts: [staff, tick, from].
var casts: Array[Array] = []
var ticks: int = 0


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 480.0, 320.0))
	fx.players[0].set_local_place(Vector2(400.0, 240.0))
	casts.clear()
	ticks = 0


func after_each() -> void:
	fx.free_all()


## An enemy that plants its first staff, which stands on for `stays`, and then strikes with its second.
func _enemy(stays: float, turns: float = 0.0, veers: float = 0.0, most: PackedInt32Array = PackedInt32Array()) -> Actor:
	return _made(_data(stays, turns, veers, most))


func _data(stays: float, turns: float = 0.0, veers: float = 0.0, most: PackedInt32Array = PackedInt32Array()) -> EnemyBase:
	var plants := StaffPlant.new()
	plants.foot = FOOT
	plants.degrees = 90.0
	plants.turns = turns
	plants.veers = veers
	var pattern := AttackPlan.new()
	pattern.staffs = PackedInt32Array([0])
	pattern.seconds = 0.6
	pattern.pause = 0.1
	pattern.plants = plants
	pattern.stays = stays
	pattern.stays_casts = most
	var blow := AttackPlan.new()
	blow.staffs = PackedInt32Array([1])
	blow.seconds = 0.5
	blow.pause = 0.3
	blow.once = true
	check_equal(pattern.problems(2, false), PackedStringArray(), "a sound plan")
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.reaction = 0.05
	profile.attack_plans = [pattern, blow] as Array[AttackPlan]
	profile.attack_order = PackedInt32Array([0, 1])
	profile.attack_order_again = 1
	var data: EnemyBase = Fixture.staffed([])
	for cooldown: float in [0.2, 0.2]:
		data.staffs.append(Fixture.staff_entry([&"bolt"], 1000.0, 1000.0, cooldown))
	data.move_speed = 120.0
	data.max_health = 1000.0
	data.contact_damage = 0
	data.profile = profile
	return data


## `data`'s body, whose casts are written down.
func _made(data: EnemyBase) -> Actor:
	var body: Actor = fx.imp(Vector2(100.0, 100.0), data)
	Fixture.ai(body).profile = data.profile
	Fixture.ai(body).brain.profile = data.profile
	body.events.cast_winding.connect(func(by: int, hand: int, _card: StringName, from: Vector2, _way: Vector2, _seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _cards: Array[StringName], _each: PackedFloat32Array) -> void:
		if by == body.id:
			casts.append([hand, ticks, from]))
	return body


func _run(body: Actor, count: int) -> void:
	for n in count:
		fx.run(body, 1)
		ticks += 1


func _until_stands(body: Actor) -> void:
	while not AIStands.goes_on(Fixture.ai(body).brain, 0) and ticks < 300:
		_run(body, 1)
	check(AIStands.goes_on(Fixture.ai(body).brain, 0), "its staff stands on")


func test_it_stands_on_under_the_next_attacks_and_then_ends() -> void:
	var body: Actor = _enemy(2.0)
	_until_stands(body)
	var mark: Vector2 = body.spells.cast_origin_of(body.caster_number(), 0)
	var from: Vector2 = body.place()
	var began: int = ticks
	var blows: int = 0
	while body.spells.is_standing(body.caster_number(), 0) and ticks < began + 300:
		_run(body, 1)
		check_equal(body.spells.cast_origin_of(body.caster_number(), 0) if body.spells.is_standing(body.caster_number(), 0) else mark, mark, "it stays where it was put")
	for cast: Array in casts:
		if cast[0] == 1 and cast[1] >= began:
			blows += 1
	check(absf((ticks - began) * STEP - 2.0) < 0.1, "for its two seconds: %.2f" % ((ticks - began) * STEP))
	check(body.place().distance_to(from) > 30.0, "its body walks off meanwhile")
	check(blows > 0, "and strikes with its other staff")
	check(casts.all(func(cast: Array) -> bool: return cast[0] != 0 or (cast[2] as Vector2).distance_to(mark) < 1.0), "every cast of the pattern leaves from its mark")


## Regression (the Lightning Rod's feather): each cast of what stood apart put that staff on show in the hand again, so
## two of them took turns there every step, each turn with the poof of a changed staff.
func test_what_stands_apart_is_not_shown_in_the_hand() -> void:
	var body: Actor = _enemy(2.0)
	var shown: Array[int] = []
	body.events.staff_shown.connect(func(by: int, _actor: Actor, hand: int) -> void:
		if by == body.id:
			shown.append(hand))
	_until_stands(body)
	while body.spells.is_standing(body.caster_number(), 0) and ticks < 300:
		_run(body, 1)
	check(casts.size() > 3 and shown.count(0) == 0, "its hand shows only what it holds: %s" % [shown])


func test_it_ends_after_its_last_cast() -> void:
	var body: Actor = _enemy(30.0, 0.0, 0.0, PackedInt32Array([7]))
	_until_stands(body)
	while body.spells.is_standing(body.caster_number(), 0) and ticks < 900:
		_run(body, 1)
	var made: Callable = func(cast: Array) -> bool: return cast[0] == 0
	check_equal(casts.filter(made).size(), 7, "seven casts and not one more")
	check(ticks < 900, "long before its time is over (%d ticks)" % ticks)
	_run(body, 20)
	check_equal(casts.filter(made).size(), 7, "nor any later")


## One that `stands_once` is not planted anew while its staff stands, and is once that stands no more.
func test_one_that_stands_once_waits_until_its_staff_stands_no_more() -> void:
	var data: EnemyBase = _data(1.5)
	var plan: AttackPlan = data.profile.attack_plans[0]
	var body: Actor = _made(data)
	var brain: AIBrain = Fixture.ai(body).brain
	_until_stands(body)
	check(AIStands.serves(brain, plan), "one that does not may be planted while it stands")
	plan.stands_once = true
	check(not AIStands.serves(brain, plan), "one that does may not")
	while AIStands.goes_on(brain, 0) and ticks < 900:
		_run(body, 1)
	check(AIStands.serves(brain, plan), "it stands no more, and may be planted again")


func test_without_stays_it_ends_with_its_attack() -> void:
	var body: Actor = _enemy(0.0)
	var stood: int = 0
	for n in 120:
		_run(body, 1)
		stood += int(body.spells.is_standing(body.caster_number(), 0))
		check(not AIStands.goes_on(Fixture.ai(body).brain, 0), "nothing outlives the attack")
		if stood > 0 and not body.spells.is_standing(body.caster_number(), 0):
			return
	check(false, "it never planted it and took it up again (%d)" % stood)


## The third staff's turn comes after the attack is over: it begins then, with those that stand (`AttackPlan.problems` calls
## the plan sound; the wizard's Bloom and Galaxy). Without `stays` it never would, and the plan says so.
func test_a_staff_whose_turn_comes_after_the_attack_begins_as_it_stands() -> void:
	var data: EnemyBase = _data(2.0)
	data.staffs.append(Fixture.staff_entry([&"bolt"], 1000.0, 1000.0, 0.2))
	var pattern: AttackPlan = data.profile.attack_plans[0]
	pattern.staffs = PackedInt32Array([0, 1, 2])
	pattern.gap = 0.4
	check_equal(pattern.problems(3, false), PackedStringArray(), "a sound plan")
	data.profile.attack_plans = [pattern] as Array[AttackPlan]
	data.profile.attack_order = PackedInt32Array([0])
	data.profile.attack_order_again = 0
	var body: Actor = _made(data)
	_run(body, roundi(3.0 / STEP))
	for hand in 3:
		check(casts.any(func(cast: Array) -> bool: return cast[0] == hand), "staff %d of the pattern casts" % hand)
	pattern.stays = 0.0
	check(not pattern.problems(3, false).is_empty(), "a pattern that ends with its attack would leave one out")


func test_its_line_turns() -> void:
	var body: Actor = _enemy(2.0, 90.0)
	_until_stands(body)
	var before: Vector2 = body.spells.cast_way_of(body.caster_number(), 0)
	_run(body, roundi(1.0 / STEP))
	var turned: float = rad_to_deg(before.angle_to(body.spells.cast_way_of(body.caster_number(), 0)))
	check(absf(turned - 90.0) < 2.0, "a quarter in a second: %.1f" % turned)


## A line that veers goes there and back (`StaffPlant.veers`): as far one way as the other, and slowest where it turns.
func test_its_line_veers_there_and_back() -> void:
	var body: Actor = _enemy(3.0, 90.0, 2.0)
	while not body.spells.is_standing(body.caster_number(), 0) and ticks < 300:
		_run(body, 1)
	var began: Vector2 = Vector2.from_angle(PI * 0.5)
	var least: float = 0.0
	var most: float = 0.0
	for n in roundi(2.0 / STEP) - 1:
		_run(body, 1)
		var turned: float = rad_to_deg(began.angle_to(body.spells.cast_way_of(body.caster_number(), 0)))
		least = minf(least, turned)
		most = maxf(most, turned)
	# (A quarter of its time at a cosine's pace: `turns` * `veers` / TAU.)
	check(absf(most - least - 2.0 * 90.0 / PI) < 1.0 and most > 25.0 and least < -25.0, "there and back: %.1f to %.1f" % [least, most])
	var last: float = rad_to_deg(began.angle_to(body.spells.cast_way_of(body.caster_number(), 0)))
	check(absf(last) < 4.0, "it is where it began: %.1f" % last)


func test_only_a_line_that_turns_can_veer() -> void:
	var plants := StaffPlant.new()
	plants.veers = 2.0
	check(not plants.problems().is_empty(), "a still line veers nowhere")
	plants.turns = 10.0
	check_equal(plants.problems(), PackedStringArray(), "one that turns may")


func test_a_new_phase_ends_what_stands() -> void:
	var body: Actor = _enemy(5.0)
	_until_stands(body)
	Fixture.ai(body).brain.transition(0.5, null)
	check(not body.spells.is_standing(body.caster_number(), 0), "nothing of the last phase sounds on")


func test_only_a_planted_attack_that_casts_on_can_stay() -> void:
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array([0])
	plan.stays = 2.0
	check(not plan.problems(2, false).is_empty(), "not without a foot")
	plan.plants = StaffPlant.new()
	check_equal(plan.problems(2, false), PackedStringArray(), "with one, yes")
	plan.stays_casts = PackedInt32Array([7])
	check_equal(plan.problems(2, false), PackedStringArray(), "for so many casts")
	plan.stays_casts = PackedInt32Array([7, 7])
	check(not plan.problems(2, false).is_empty(), "a number a staff, no more")
	plan.stays_casts = PackedInt32Array([-1])
	check(not plan.problems(2, false).is_empty(), "nor below nothing")
	plan.stays_casts = PackedInt32Array()
	plan.once = true
	check(not plan.problems(2, false).is_empty(), "nor cast once")


## A staff that goes round the lights (`StaffPlant.rounds`) stands at its foot in a room that has none.
func test_without_lights_what_goes_round_them_stands() -> void:
	var data: EnemyBase = _data(2.0)
	data.profile.attack_plans[0].plants.rounds = LightRound.new()
	check_equal(data.profile.attack_plans[0].problems(2, false), PackedStringArray(), "a sound plan")
	var body: Actor = _made(data)
	_until_stands(body)
	var mark: Vector2 = body.spells.cast_origin_of(body.caster_number(), 0)
	_run(body, 20)
	check_equal(body.spells.cast_origin_of(body.caster_number(), 0), mark, "it stays at its foot")
	check(casts.size() > 2, "and casts from there")


## What comes `after_stands` is not made while a planted staff still casts, and is once it is over.
func test_after_stands_waits_for_what_was_planted() -> void:
	var data: EnemyBase = _data(2.0)
	data.profile.attack_order = PackedInt32Array()
	data.profile.attack_plans[1].after_stands = true
	var body: Actor = _made(data)
	var brain: AIBrain = Fixture.ai(body).brain
	var blow: AttackPlan = data.profile.attack_plans[1]
	_until_stands(body)
	check(not AIStands.serves(brain, blow), "not while it stands")
	AIStands.end_all(brain)
	check(AIStands.serves(brain, blow), "then it may")


func test_the_lights_of_a_round_by_cast() -> void:
	var goes := LightRound.new()
	goes.begins = PackedInt32Array([0, 6])
	goes.goes_on = PackedInt32Array([1, -1])
	check_equal([goes.light_of(0, 0), goes.light_of(0, 3), goes.light_of(1, 0), goes.light_of(1, 8)], [0, 3, 6, -2], "one on, the other back")
	goes.casts = PackedInt32Array([3, 1])
	check_equal([goes.light_of(0, 2), goes.light_of(0, 3), goes.light_of(1, 1)], [0, 1, 5], "three casts from each, and one")
	check(goes.is_first(0, 3) and not goes.is_first(0, 4), "a light's first cast")
	goes.goes_on = PackedInt32Array([0])
	check(not goes.problems().is_empty(), "one that goes nowhere is told")


# --- Beyond the target -------------------------------------------------------------------------

## A planted staff that stands behind whom its body aims at (`StaffBeyond`): at the room's far edge, its line back at the
## body, and there anew as the target has moved; one of `from_body` stands at the body.
func test_it_stands_behind_its_target_and_draws_in() -> void:
	var data: EnemyBase = _data(20.0)
	var beyond := StaffBeyond.new()
	beyond.inset = 30.0
	beyond.half_width = 40.0
	data.profile.attack_plans[0].plants = StaffPlant.new()
	data.profile.attack_plans[0].plants.beyond = beyond
	check_equal(data.profile.attack_plans[0].problems(2, false), PackedStringArray(), "a sound plan")
	var body: Actor = _made(data)
	fx.players[0].health.invincible = true
	_until_stands(body)
	for at: Vector2 in [Vector2(400.0, 240.0), Vector2(100.0, 60.0)]:
		fx.players[0].set_local_place(at)
		_run(body, 120)
		fx.players[0].set_local_place(at)
		var brain: AIBrain = Fixture.ai(body).brain
		check(AIStands.goes_on(brain, 0), "it stands on")
		var from: Vector2 = body.spells.cast_origin_of(body.caster_number(), 0)
		var there: Vector2 = fx.players[0].place()
		check(from.distance_to(body.place()) > there.distance_to(body.place()), "behind them: %s, they at %s, it at %s" % [from, there, body.place()])
		check(from.direction_to(body.place()).dot(body.place().direction_to(there)) < -0.95, "on their line")
	beyond.from_body = PackedInt32Array([0])
	_run(body, 40)
	check(AIStands.goes_on(Fixture.ai(body).brain, 0), "and on")
	check(body.spells.cast_origin_of(body.caster_number(), 0).distance_to(body.place()) < 12.0, "one that casts from the body stands there: %s, it at %s" % [body.spells.cast_origin_of(body.caster_number(), 0), body.place()])
	# Over, the hand is free of it: what lies in wait on it next casts from its own head (review finding).
	AIStands.end_all(Fixture.ai(body).brain)
	check_equal(Fixture.ai(body).brain.stand_plan[0], -1, "nothing moves that hand's staff on any more")


func test_where_a_staff_beyond_stands() -> void:
	var beyond := StaffBeyond.new()
	beyond.inset = 20.0
	beyond.half_width = 50.0
	beyond.weaves = 40.0
	var room := Rect2(0.0, 0.0, 800.0, 500.0)
	var there: Vector3 = beyond.place(Vector2(200.0, 250.0), Vector2(400.0, 250.0), room, 0)
	check(absf(there.x - 780.0) < 0.01, "at the far edge")
	check(absf(absf(there.z) - PI) < 0.001, "its line back at the body")
	var seen: Dictionary[int, bool] = {}
	for cast in 6:
		var y: float = beyond.place(Vector2(200.0, 250.0), Vector2(400.0, 250.0), room, cast).y
		check(absf(y - 250.0) <= 20.0, "it wanders no farther than its gap")
		seen[roundi(y)] = true
	check(seen.size() >= 5, "and to another place each time")
	# Into a corner, it stops where its whole row still has room.
	there = beyond.place(Vector2(400.0, 250.0), Vector2(500.0, 330.0), room, 1)
	var side: Vector2 = Vector2.from_angle(there.z).orthogonal() * 50.0
	for hand: float in [-0.75, 0.75]:
		check(room.has_point(Vector2(there.x, there.y) + side * hand), "room to its side in a corner")
