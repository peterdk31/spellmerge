extends "res://tests/support/suite.gd"
## Putting out lights with a cap (`LightSnuff`, `Snuffing`; docs/milestones/wizards-castle.md, the Snuffer): it goes from
## one light to the nearest next, is open while its cap is down, is called off with the light still burning, does what
## it keeps for the dark only in the dark, and comes back to work for one light lit again.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CANDLE: PropBase = preload("res://content/props/hall_candle/hall_candle.tres")
const STEP: float = 1.0 / 60.0
const START := Vector2(320.0, 240.0)
const BEFORE := Vector2(200.0, 240.0)

var fx: Fixture
var snuff: LightSnuff
var candles: Array[Actor] = []
var body: Actor


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 800.0, 480.0))
	snuff = LightSnuff.new()
	snuff.takes = 1.5
	candles.clear()


func after_each() -> void:
	for candle: Actor in candles:
		candle.free()
	fx.free_all()


func _candle(at: Vector2, state: StringName = &"lit") -> Actor:
	var candle: Actor = PropBody.make(CANDLE)
	candle.position = at
	fx.wire(candle)
	root.add_child(candle)
	candle.ticking = false
	candle.state_triggers.enter(state)
	candles.append(candle)
	return candle


## A body that snuffs, shoots while a light burns, and shoots otherwise in the dark.
func _snuffer(every: float = 0.0) -> Actor:
	var works := AttackPlan.new()
	works.snuffs = snuff
	works.urgent = true
	works.every = every
	works.pause = 0.2
	var lit := AttackPlan.new()
	lit.staffs = PackedInt32Array([0])
	lit.lights_least = 1
	lit.seconds = 0.5
	lit.pause = 0.2
	var dark := AttackPlan.new()
	dark.staffs = PackedInt32Array([1])
	dark.lights_most = 0
	dark.seconds = 0.5
	dark.pause = 0.2
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.rest_scale = 0.0
	profile.attack_plans = [works, lit, dark] as Array[AttackPlan]
	var data: EnemyBase = Fixture.staffed([[&"bolt"], [&"bolt"]])
	data.contact_damage = 0
	data.move_speed = 90.0
	data.max_health = 1000.0
	data.profile = profile
	check_equal(data.problems(), PackedStringArray(), "sound data")
	body = fx.imp(START, data)
	Fixture.ai(body).brain.profile = profile
	AIAttackPlans.restart(Fixture.ai(body).brain)
	return body


## Between two lights it goes to one of them, never back and forth.
func test_it_goes_straight_to_one_of_two_lights() -> void:
	_candle(START + Vector2(-60.0, -110.0))
	_candle(START + Vector2(60.0, -106.0))
	_snuffer()
	check(_run(6.0, func() -> bool: return body.snuffing.stage == Snuffing.Stage.COVERS), "it has put one out")


## The ones it has just been to it leaves, lit again or not, while another shines; with none other it goes back.
func test_it_leaves_the_last_it_put_out_for_last() -> void:
	snuff.leaves = 1
	var near: Actor = _candle(START + Vector2(-60.0, -40.0))
	var far: Actor = _candle(START + Vector2(200.0, 60.0))
	_snuffer()
	check(_until(Snuffing.Stage.COVERS) and body.snuffing.light == near.id, "the nearer one first")
	near.state_triggers.enter(&"lit")
	_until(Snuffing.Stage.NONE)
	near.state_triggers.enter(&"lit")
	check(_until(Snuffing.Stage.COVERS, 12.0) and body.snuffing.light == far.id, "then the other, though the near one burns again")
	_until(Snuffing.Stage.NONE)
	check(_until(Snuffing.Stage.COVERS, 12.0) and body.snuffing.light == near.id, "and back to that")
	near.state_triggers.enter(&"lit")
	_until(Snuffing.Stage.NONE)
	near.state_triggers.enter(&"lit")
	check(_until(Snuffing.Stage.COVERS, 12.0) and body.snuffing.light == near.id, "the only one left it takes again")


func _run(seconds: float, until: Callable = Callable()) -> bool:
	for i in roundi(seconds / STEP):
		for one: Actor in fx.enemies + fx.players + candles:
			one.tick_step(STEP)
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)
		if until.is_valid() and until.call():
			return true
	return false


func _until(stage: Snuffing.Stage, seconds: float = 6.0) -> bool:
	return _run(seconds, func() -> bool: return body.snuffing.stage == stage)


func _state(candle: Actor) -> StringName:
	return candle.state_triggers.state_id()


func test_it_goes_from_one_light_to_the_nearest_next() -> void:
	var near: Actor = _candle(START + Vector2(130.0, 0.0))
	var far: Actor = _candle(START + Vector2(330.0, 60.0))
	_snuffer()
	check(_until(Snuffing.Stage.LOWERS), "it walks to a light")
	check_equal(body.snuffing.light, near.id, "the nearest")
	check(body.place().distance_to(near.place() + Vector2(-snuff.beside.x, snuff.beside.y)) <= AIStation.THERE + 1.0, "and stands beside it, on the side it came from (%s)" % body.place())
	check_equal(_state(near), &"lit", "that burns till the cap is down")
	check(_until(Snuffing.Stage.COVERS), "the cap comes down")
	check_equal(_state(near), &"smothered", "and it is out")
	check(_run(9.0, func() -> bool: return _state(far) == &"smothered"), "then the next")
	check_equal(body.snuffing.put_out, 2, "each put out once")


func test_it_is_open_only_while_its_cap_is_down() -> void:
	_candle(START + Vector2(130.0, 0.0))
	_snuffer()
	_until(Snuffing.Stage.LOWERS)
	check_equal(fx.combat.open_left(body.id), 0.0, "not as it comes down")
	_until(Snuffing.Stage.COVERS)
	check(fx.combat.open_left(body.id) > snuff.cover_seconds - 0.1, "all the while it is down")
	var stood: Vector2 = body.place()
	check(_until(Snuffing.Stage.RAISES), "it is lifted")
	check(body.place().distance_to(stood) < 1.0, "it stood still by it")
	_run(0.1)
	check_equal(fx.combat.open_left(body.id), 0.0, "and it is shut again")
	check(_until(Snuffing.Stage.NONE, 1.0), "and done")


func test_called_off_as_it_comes_down_the_light_burns_on() -> void:
	var breaks: Dictionary[String, Callable] = {
		"a daze": func() -> void: fx.combat.daze(body, 1.0),
		"another driver": func() -> void: body.drive(null),
		"a shove": func() -> void: body.set_place(body.place() + Vector2(-120.0, 0.0)),
	}
	for name: String in breaks:
		var light: Actor = _candle(START + Vector2(130.0, 0.0))
		_snuffer()
		check(_until(Snuffing.Stage.LOWERS), "%s: it is at it" % name)
		_run(0.3)
		breaks[name].call()
		_run(0.1)
		check_equal(body.snuffing.stage, Snuffing.Stage.RAISES, "%s: its cap goes back" % name)
		_run(0.7)
		check_equal(_state(light), &"lit", "%s: the light burns" % name)
		after_each()
		before_each()


func test_called_off_under_the_cap_it_is_shut_at_once() -> void:
	_candle(START + Vector2(130.0, 0.0))
	_snuffer()
	_until(Snuffing.Stage.COVERS)
	body.snuffing.cancel()
	check_equal(fx.combat.open_left(body.id), 0.0, "nothing counts for more now")


func test_lit_again_under_the_cap_it_is_out_as_that_is_lifted() -> void:
	var light: Actor = _candle(START + Vector2(130.0, 0.0))
	_snuffer()
	_until(Snuffing.Stage.COVERS)
	_run(0.2)
	light.state_triggers.enter(&"lit")
	check(_until(Snuffing.Stage.RAISES), "the cap is lifted")
	check_equal(_state(light), &"smothered", "off a wick that is out")


func test_what_it_does_by_the_lights_left() -> void:
	var light: Actor = _candle(START + Vector2(0.0, 200.0), &"unlit")
	_snuffer()
	var brain: AIBrain = Fixture.ai(body).brain
	var plans: Array[AttackPlan] = brain.profile.attack_plans
	var able: Callable = func() -> Array: return plans.map(func(plan: AttackPlan) -> bool: return AIAttackPlans.serves(brain, plan))
	check_equal(able.call(), [false, false, true], "in the dark it hunts")
	light.state_triggers.enter(&"lit")
	check_equal(able.call(), [true, true, false], "with a light left it works")


func test_one_light_lit_again_calls_it_back() -> void:
	var light: Actor = _candle(START + Vector2(150.0, 0.0), &"unlit")
	_snuffer()
	_run(3.0)
	check_equal(body.snuffing.put_out, 0, "nothing to do")
	light.state_triggers.enter(&"lit")
	check(_until(Snuffing.Stage.LOWERS, 5.0), "it goes straight back to work")


func test_a_light_with_a_wall_beside_it_is_put_out_from_the_other_side() -> void:
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, START.x + 170.0, 480.0))
	var light: Actor = _candle(START + Vector2(140.0, 0.0))
	_snuffer()
	body.set_place(light.place() + Vector2(10.0, 60.0))
	check(Snuffing.spot(body, snuff, light).x < light.place().x, "though it stands on the wall's side")


## Dazed under its cap, that goes home all the same: it does not hang in the air till it comes to.
func test_a_daze_lets_the_cap_go_home() -> void:
	_candle(START + Vector2(130.0, 0.0))
	_snuffer()
	_until(Snuffing.Stage.COVERS)
	fx.combat.daze(body, 5.0)
	check(_until(Snuffing.Stage.NONE, snuff.raise_seconds + 0.2), "it is on its head again")
	check(fx.combat.own_dazed(body, body.id), "still dazed")


## Chilled or frozen it is bare as long as its cap is down, though that takes longer.
func test_it_is_bare_as_long_as_its_cap_is_down() -> void:
	_candle(START + Vector2(130.0, 0.0))
	_snuffer()
	_until(Snuffing.Stage.COVERS)
	fx.combat.apply_status(0, body, &"chill", 9.0, 50.0)
	var under: Array[int] = [0, 0]
	_run(9.0, func() -> bool:
		if body.snuffing.stage == Snuffing.Stage.COVERS:
			under[0] += 1
			under[1] += 1 if fx.combat.open_left(body.id) > 0.0 else 0
		return body.snuffing.stage == Snuffing.Stage.RAISES)
	check(under[0] * STEP > snuff.cover_seconds * 1.2, "%.2f seconds, chilled" % (under[0] * STEP))
	check(under[1] >= under[0] - 1, "bare in %d steps of %d" % [under[1], under[0]])
	_run(STEP)
	check_equal(fx.combat.open_left(body.id), 0.0, "and shut as it is lifted")


## A lone player gets a longer opening; two do not.
func test_it_stays_longer_over_a_light_with_one_player() -> void:
	snuff.alone_adds = 0.5
	var stayed: Array[float] = []
	for seats: int in [1, 2] as Array[int]:
		_candle(START + Vector2(130.0, 0.0))
		_snuffer()
		for seat in seats:
			fx.actors.open(0, 0, seat) if fx.actors.actor_of_seat(seat) < 0 else 0
		_until(Snuffing.Stage.COVERS)
		stayed.append(body.snuffing.stays)
		after_each()
		before_each()
		snuff.alone_adds = 0.5
	check_equal(stayed, [snuff.cover_seconds + 0.5, snuff.cover_seconds] as Array[float], "longer alone")


func test_a_plan_that_snuffs_has_two_staffs_at_most_and_does_nothing_else() -> void:
	var plan := AttackPlan.new()
	plan.snuffs = snuff
	check_equal(plan.problems(3, false), PackedStringArray(), "sound with no staff")
	plan.staffs = PackedInt32Array([0, 1])
	check_equal(plan.problems(3, false), PackedStringArray(), "with one under the cap and one as it is lifted")
	plan.gap = 0.5
	check_equal(plan.problems(3, false).size(), 1, "its cap says when each casts, not a gap")
	plan.gap = 0.0
	plan.staffs = PackedInt32Array([0, 1, 2])
	check_equal(plan.problems(3, false).size(), 1, "not with three")
	plan.staffs = PackedInt32Array()
	plan.rooted = true
	plan.walks = true
	check(plan.problems(3, false).size() >= 1, "nor does it walk on meanwhile")
	plan.rooted = false
	plan.walks = false
	snuff.cover_seconds = 0.0
	check_equal(plan.problems(1, false).size(), 1, "nor with no time")
	plan.snuffs = LightSnuff.new()
	plan.lights_least = 2
	plan.lights_most = 1
	check_equal(plan.problems(1, false).size(), 1, "nor for no number of lights")


## What was light comes back as something thrown: from before the light's foot, the first staff as the cap is down, the
## second as it is lifted.
func test_its_staffs_cast_from_the_light() -> void:
	var light: Actor = _candle(START + Vector2(130.0, 0.0))
	_snuffer()
	var brain: AIBrain = Fixture.ai(body).brain
	brain.profile.attack_plans[0].staffs = PackedInt32Array([0, 1])
	brain.profile.attack_plans[0].pause = 5.0
	var foot: Vector2 = light.place() + Vector2(0.0, Snuffing.BEFORE_IT)
	var wound: Array[float] = []
	fx.bus.cast_winding.connect(func(caster: int, _staff: int, _card: StringName, from: Vector2, _way: Vector2, _seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _cards: Array[StringName], _takes: PackedFloat32Array) -> void:
		if caster == body.id:
			wound.append(from.distance_to(foot)))
	var cast: Array[Array] = [[], []]
	fx.bus.cast_left.connect(func(caster: int, staff: int) -> void:
		if caster == body.id:
			cast[staff].append(body.snuffing.stage))
	check(_until(Snuffing.Stage.LOWERS), "it is at a light")
	check(_until(Snuffing.Stage.NONE), "and done with it")
	check(not cast[0].is_empty() and not cast[0].has(Snuffing.Stage.LOWERS), "the first once the light is out: %s" % [cast[0]])
	check(cast[1].size() == 1 and cast[1][0] != Snuffing.Stage.LOWERS, "the second once, no sooner: %s" % [cast[1]])
	check(not wound.is_empty() and wound.max() < 40.0 and body.place().distance_to(foot) > 60.0, "from the light, not from its body: %s" % [wound])


## Its round goes on as it attacks (`AttackPlan.walks`): toward the light it puts out next, and with none left after
## whom it fights, no nearer than it keeps.
func test_it_attacks_as_it_walks() -> void:
	for dark: bool in [false, true]:
		var light: Actor = _candle(START + Vector2(150.0, 150.0), &"unlit" if dark else &"lit")
		_snuffer()
		var brain: AIBrain = Fixture.ai(body).brain
		var walks := AttackPlan.new()
		walks.staffs = PackedInt32Array([0])
		walks.seconds = 1.2
		walks.walks = true
		walks.opens = true
		brain.profile.stands_off = 70.0
		brain.profile.attack_plans[0].urgent = false
		brain.profile.attack_plans.append(walks)
		AIAttackPlans.restart(brain)
		check(_run(3.0, func() -> bool: return brain.state == AIBrain.State.ATTACK and AIAttackPlans.current(brain) == walks), "dark %s: it attacks" % dark)
		var to: Vector2 = Actor.place_of(brain.target) if dark else light.place()
		var from: float = body.place().distance_to(to)
		_run(0.6)
		check(brain.state == AIBrain.State.ATTACK and body.place().distance_to(to) < from - 25.0, "dark %s: %.0f px nearer as it does" % [dark, from - body.place().distance_to(to)])
		after_each()
		before_each()


## A chill stretches what it does with its cap, as it does all its body does.
func test_a_chill_slows_its_cap() -> void:
	_candle(START + Vector2(130.0, 0.0))
	_snuffer()
	check(_until(Snuffing.Stage.LOWERS), "it is at it")
	fx.combat.apply_status(0, body, &"chill", 6.0, 40.0)
	var steps: Array[int] = [0]
	_run(6.0, func() -> bool:
		steps[0] += 1
		return body.snuffing.stage == Snuffing.Stage.COVERS)
	check(steps[0] * STEP > snuff.lower_seconds * 1.15, "%.2f seconds down, %.2f unchilled" % [steps[0] * STEP, snuff.lower_seconds])


## One it could not get near keeps its cap on, and waits its turn like one it has been to.
func test_a_light_out_of_its_reach_is_left_for_later() -> void:
	snuff.leaves = 1
	var far: Actor = _candle(START + Vector2(300.0, 0.0))
	_snuffer()
	body.snuffing.begin(snuff, far)
	check_equal(body.snuffing.stage, Snuffing.Stage.NONE, "its cap stays on")
	check(body.snuffing.been.has(far.id), "and it tries another first")


## Its room dark, it puts none out till so many are lit again (`rekindled`), and then goes on.
func test_after_the_dark_it_waits_for_some_to_be_lit() -> void:
	snuff.rekindled = 2
	var one: Actor = _candle(START + Vector2(130.0, 0.0))
	var other: Actor = _candle(START + Vector2(-130.0, 0.0), &"unlit")
	_snuffer()
	check(_run(9.0, func() -> bool: return _state(one) == &"smothered") , "it puts the last one out")
	check(_until(Snuffing.Stage.NONE), "its cap is home")
	one.state_triggers.enter(&"lit")
	check(not _until(Snuffing.Stage.LOWERS), "one alone is left burning")
	check_equal(_state(one), &"lit", "still")
	other.state_triggers.enter(&"lit")
	check(_until(Snuffing.Stage.LOWERS), "two, and it is back at work")
