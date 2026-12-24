extends "res://tests/support/suite.gd"
## Lying in wait for a foot (`LieInWait`, `Ambush`; docs/milestones/mini-bosses.md, the Rake): shots pass over the body
## while it lies, a foot on it springs its blow, who stays is thrown back over it, a miss dazes it, and nobody's foot
## has it get up again.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = 1.0 / 60.0
const START := Vector2(320.0, 240.0)
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(0.8, 0.6), Vector2(-0.6, 0.8)]

var fx: Fixture
var lie: LieInWait


func before_each() -> void:
	_world(1)


func after_each() -> void:
	fx.free_all()


func _world(players: int) -> void:
	fx = Fixture.new(root, players)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	lie = LieInWait.new()
	lie.most_seconds = 2.0
	lie.miss_takes = 1.5


## A body that does nothing but lie in wait.
func _waiter() -> Actor:
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array([0])
	plan.once = true
	plan.lies = lie
	plan.seconds = 1.0
	plan.pause = 0.5
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.rest_scale = 0.0
	profile.attack_plans = [plan] as Array[AttackPlan]
	var data: EnemyBase = Fixture.staffed([])
	data.staffs.append(Fixture.staff_entry([&"heavy", &"bigger", &"bigger", &"bigger", &"hammer"] as Array[StringName], 1000.0, 1000.0, 1.0, 0.7))
	data.staffs[0].staff.strikes_along = true
	data.staffs[0].staff.flings_over = true
	data.contact_damage = 0
	data.move_speed = 40.0
	data.max_health = 1000.0
	data.profile = profile
	check_equal(data.problems(), PackedStringArray(), "sound data")
	var body: Actor = fx.imp(START, data)
	Fixture.ai(body).brain.profile = profile
	AIAttackPlans.restart(Fixture.ai(body).brain)
	return body


func _run(seconds: float, until: Callable = Callable()) -> bool:
	for i in roundi(seconds / STEP):
		for body: Actor in fx.enemies + fx.players:
			body.tick_step(STEP)
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)
		if until.is_valid() and until.call():
			return true
	return false


func _until(body: Actor, stage: Ambush.Stage, seconds: float = 4.0) -> bool:
	return _run(seconds, func() -> bool: return body.ambush.stage == stage)


func test_it_lies_out_of_reach_and_gets_up_again() -> void:
	var body: Actor = _waiter()
	fx.players[0].set_place(START + Vector2(160.0, 0.0))
	var casts: Array[int] = [0]
	var count := func(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null, _e: Variant = null) -> void: casts[0] += 1
	body.caster.cast_done.connect(count)
	check(_until(body, Ambush.Stage.DOWN), "it falls")
	check(body.hurtbox.enabled, "and can be hit as it does")
	check(_until(body, Ambush.Stage.LIES), "it lies")
	check(not body.hurtbox.enabled, "and shots pass over it")
	check(body.ambush.way.dot(Vector2.RIGHT) > 0.95, "toward its target (%s)" % body.ambush.way)
	check(_until(body, Ambush.Stage.UP, 2.5), "nobody comes: it gets up")
	check(body.hurtbox.enabled, "and can be hit")
	check(_until(body, Ambush.Stage.NONE, 1.0) and casts[0] == 0, "having cast nothing (%d)" % casts[0])
	check(not fx.combat.own_dazed(body, body.id), "nor dazed")
	check(_until(body, Ambush.Stage.DOWN, 4.0), "then it lies down again")


func test_who_stays_on_it_is_thrown_over_its_foot() -> void:
	for way in WAYS:
		var body: Actor = _waiter()
		var wizard: Actor = fx.players[0]
		wizard.set_place(START + way * 160.0)
		check(_until(body, Ambush.Stage.LIES), "%s: it lies" % way)
		var foot: Vector2 = body.place()
		var lay: Vector2 = body.ambush.way
		wizard.set_place(foot + lay * 60.0)
		check(_until(body, Ambush.Stage.SPRUNG, 0.1), "%s: a foot on it springs it" % way)
		check(body.hurtbox.enabled, "%s: and it can be hit" % way)
		var health: float = wizard.health.health
		check(_until(body, Ambush.Stage.WHIPS, 1.2), "%s: it whips up" % way)
		_run(0.35)
		check(wizard.health.health < health, "%s: and strikes" % way)
		check((wizard.place() - foot).dot(lay) < 30.0, "%s: back over its foot (%.0f px along it)" % [way, (wizard.place() - foot).dot(lay)])
		check(not fx.combat.own_dazed(body, body.id), "%s: it is not dazed" % way)
		after_each()
		before_each()


func test_a_miss_dazes_it() -> void:
	var body: Actor = _waiter()
	var wizard: Actor = fx.players[0]
	wizard.set_place(START + Vector2(160.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	wizard.set_place(body.place() + body.ambush.way * 60.0)
	check(_until(body, Ambush.Stage.SPRUNG, 0.1), "trodden on")
	wizard.set_place(body.place() + body.ambush.way * 60.0 + body.ambush.way.orthogonal() * 70.0)
	var health: float = wizard.health.health
	check(_until(body, Ambush.Stage.NONE, 1.6), "it whips up all the same")
	check_equal(wizard.health.health, health, "past who stepped aside")
	check(fx.combat.own_dazed(body, body.id), "and stands dazed")
	_run(lie.miss_seconds - 0.2)
	check(fx.combat.own_dazed(body, body.id), "for as long as it says")
	_run(0.4)
	check(not fx.combat.own_dazed(body, body.id), "and no longer")


func test_only_a_foot_on_it_counts() -> void:
	lie.reach = 120.0
	check(lie.holds(Vector2(60.0, 9.0), Vector2.RIGHT) and not lie.holds(Vector2(60.0, 12.0), Vector2.RIGHT), "its shaft is thin")
	check(lie.holds(Vector2(100.0, 20.0), Vector2.RIGHT), "its head is wide")
	check(not lie.holds(Vector2(8.0, 0.0), Vector2.RIGHT) and not lie.holds(Vector2(121.0, 0.0), Vector2.RIGHT), "nothing at its foot or past it")
	check(not lie.holds(Vector2(-60.0, 0.0), Vector2.RIGHT), "nor behind it")


func test_it_lies_where_there_is_room() -> void:
	for pit: bool in [false, true]:
		var body: Actor = _waiter()
		var ahead := Rect2(START + Vector2(70.0, -30.0), Vector2(30.0, 60.0))
		if pit:
			fx.projectiles.grid().set_holes([ahead] as Array[Rect2])
		else:
			fx.projectiles.grid().add_wall(ahead)
		fx.players[0].set_place(START + Vector2(160.0, 0.0))
		check(_until(body, Ambush.Stage.LIES), "it lies")
		var free: bool = range(0, roundi(lie.reach), 4).all(func(along: int) -> bool: return not ahead.has_point(body.place() + body.ambush.way * along))
		check(free, "not across the %s (%s)" % ["pit" if pit else "wall", body.ambush.way])
		check(body.ambush.way.x > 0.3, "but as near to its target as there is room (%s)" % body.ambush.way)
		after_each()
		before_each()


func test_it_creeps_after_its_target() -> void:
	lie.creeps = 30.0
	lie.turns = 40.0
	lie.most_seconds = 3.0
	var body: Actor = _waiter()
	fx.players[0].set_place(START + Vector2(200.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	var from: Vector2 = body.place()
	fx.players[0].set_place(from + Vector2(120.0, 150.0))
	_run(1.5)
	check((body.place() - from).length() > 20.0, "it drags itself on (%.0f px)" % (body.place() - from).length())
	check(body.ambush.way.y > 0.4, "and turns to them (%s)" % body.ambush.way)


func test_a_phase_calls_it_off() -> void:
	var body: Actor = _waiter()
	fx.players[0].set_place(START + Vector2(160.0, 0.0))
	check(_until(body, Ambush.Stage.LIES), "it lies")
	body.ambush.cancel()
	check(body.hurtbox.enabled and body.ambush.stage == Ambush.Stage.UP, "it gets up")
	_run(1.0)
	check(not fx.combat.own_dazed(body, body.id) and body.ambush.stage != Ambush.Stage.WHIPS, "and strikes nobody")


func test_unsound_numbers_are_named() -> void:
	check_equal(lie.problems(), PackedStringArray(), "the default is sound")
	lie.turns = 10.0
	lie.head_from = 500.0
	check_equal(lie.problems().size(), 2, "%s" % [lie.problems()])


func test_drawn_it_never_jumps() -> void:
	for way in WAYS:
		var pose := LyingPose.new()
		var delta: float = 1.0 / 120.0
		var stages: Array[Array] = [[Ambush.Stage.DOWN, 0.6], [Ambush.Stage.LIES, 0.5], [Ambush.Stage.SPRUNG, 0.7], [Ambush.Stage.WHIPS, 0.3], [Ambush.Stage.NONE, 3.0]]
		var turned: float = 0.0
		var most: float = 0.0
		var over: float = 0.0
		for one: Array in stages:
			var seconds: float = one[1]
			for i in roundi(seconds / delta):
				var share: float = (i + 1) * delta / seconds
				pose.step(one[0], share, share if one[0] == Ambush.Stage.SPRUNG else 0.0, way, one[0] == Ambush.Stage.NONE, delta)
				most = maxf(most, absf(wrapf(pose.turn - turned, -180.0, 180.0)))
				turned = pose.turn
				over = maxf(over, pose.rise)
		check(most < 30.0, "%s: at most %.1f degrees in a 120th of a second" % [way, most])
		check(over > 120.0, "%s: it whips well over its foot (%.0f degrees)" % [way, over])
		check(pose.is_still() and absf(pose.turn) < 0.5 and pose.flat == 0.0, "%s: then stands as it did" % way)
