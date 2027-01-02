extends "res://tests/support/suite.gd"
## Attacks in a fixed order (`AIProfile.attack_order`, docs/milestones/wizard-boss.md): what comes next is always the
## same, nobody holds it up, the next player by seat is next after a set of blows, a planted staff casts the same
## pattern each time, and the health that waits while a phase makes its big attack.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = Fixture.STEP
const START := Vector2(300.0, 240.0)

var fx: Fixture


func before_each() -> void:
	_world(1)


func after_each() -> void:
	fx.free_all()


func _world(players: int) -> void:
	fx = Fixture.new(root, players)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	for at in players:
		fx.players[at].set_local_place(Vector2(240.0 + 40.0 * at, 180.0))
		fx.players[at].health.invincible = true


func _plan(staff: int, seconds: float = 0.5, pause: float = 0.25) -> AttackPlan:
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array([staff])
	plan.seconds = seconds
	plan.pause = pause
	return plan


func _profile(plans: Array[AttackPlan], order: Array, again: int = 0) -> AIProfile:
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.reaction = 0.05
	profile.rest_scale = 0.0
	profile.attack_plans = plans
	profile.attack_order = PackedInt32Array(order)
	profile.attack_order_again = again
	return profile


func _enemy(profile: AIProfile, cards: Array = [&"bolt"], phases: Array[EnemyPhase] = []) -> Actor:
	var data: EnemyBase = Fixture.staffed([])
	for at in 3:
		var entry: StaffCards = Fixture.staff_entry(cards, 1000.0, 1000.0, 0.1, 0.2)
		entry.staff.pours = true
		data.staffs.append(entry)
	data.contact_damage = 0
	data.move_speed = 60.0
	data.max_health = 1000
	data.profile = profile
	data.phases = phases
	var body: Actor = fx.imp(START, data)
	Fixture.ai(body).brain.profile = profile
	AIAttackPlans.restart(Fixture.ai(body).brain)
	return body


func _tick(body: Actor) -> void:
	body.tick_step(STEP)
	fx.combat.step(STEP)
	fx.projectiles.step(STEP)
	fx.spells.step(STEP)


## The attacks it begins in `seconds`, by their places in its list, and whom each is aimed at.
func _made(body: Actor, seconds: float) -> Array[Vector2i]:
	var brain: AIBrain = Fixture.ai(body).brain
	var found: Array[Vector2i] = []
	var was: AIBrain.State = brain.state
	for i in roundi(seconds / STEP):
		_tick(body)
		if brain.state == AIBrain.State.ATTACK and was != AIBrain.State.ATTACK:
			found.append(Vector2i(brain.attack_next, fx.players.find(brain.target)))
		was = brain.state
	return found


func _which(rows: Array[Vector2i]) -> Array:
	return rows.map(func(row: Vector2i) -> int: return row.x)


func test_always_the_same_order_and_again_from_where_it_says() -> void:
	var body: Actor = _enemy(_profile([_plan(0), _plan(1), _plan(2)] as Array[AttackPlan], [0, 0, 1, 2, 1], 2))
	check_equal(_which(_made(body, 9.0)).slice(0, 9), [0, 0, 1, 2, 1, 1, 2, 1, 1], "the order, then again from its third")


func test_nobody_holds_it_up_by_staying_away() -> void:
	var near: AttackPlan = _plan(0)
	near.within = 30.0
	var body: Actor = _enemy(_profile([near, _plan(1), _plan(2)] as Array[AttackPlan], [0, 1, 2]))
	body.mover.speed = 0.0
	check_equal(_which(_made(body, AIAttackPlans.ORDER_PATIENCE - 0.5)), [], "it waits for its target to be near")
	check_equal(_which(_made(body, 2.0)), [0, 1], "then makes it all the same, and goes on")


func test_the_next_player_by_seat_after_each_set() -> void:
	fx.free_all()
	_world(3)
	var last: AttackPlan = _plan(1)
	last.turns_on = true
	var body: Actor = _enemy(_profile([_plan(0), last, _plan(2)] as Array[AttackPlan], [0, 1]))
	var aimed: Array = _made(body, 6.5).map(func(row: Vector2i) -> int: return row.y)
	var first: int = aimed[0]
	check_equal(aimed.slice(0, 8), [first, first, (first + 1) % 3, (first + 1) % 3, (first + 2) % 3, (first + 2) % 3, first, first], "a set each, by seat")


## Its casts leave from the staff's foot along the plan's line, turned alike the second time, and its hand is its own again.
func test_a_planted_staff_makes_the_same_pattern_each_time() -> void:
	var plan: AttackPlan = _plan(0, 1.0, 1.0)
	plan.plants = StaffPlant.new()
	plan.plants.foot = Vector2(40.0, 6.0)
	plan.plants.degrees = 30.0
	var body: Actor = _enemy(_profile([plan, _plan(1), _plan(2)] as Array[AttackPlan], [0]), [&"nova", &"bolt"])
	body.staff_reach = 8.0
	var hand: Vector2 = body.hand_offset
	var brain: AIBrain = Fixture.ai(body).brain
	var turns: Array = []
	var casts: Array = []
	fx.bus.cast_left.connect(func(_actor: int, _staff: int) -> void:
		casts.append([fx.spells._cast_count[body.caster.number * SpellLimits.STAFFS], fx.spells.aim_origin_of(body.caster.number) - body.place(), fx.spells._aim_dir[body.caster.number]]))
	for i in roundi(4.4 / STEP):
		_tick(body)
		if brain.state != AIBrain.State.ATTACK and not casts.is_empty():
			turns.append(casts.duplicate())
			casts.clear()
			check(not body.staff_planted and body.hand_offset == hand, "it holds its staff again")
	check(turns.size() >= 2 and turns[0] == turns[1], "the same casts twice: %s" % [turns])
	check_equal(turns[0][0][0], 0, "counted anew")
	check((turns[0][0][1] as Vector2).distance_to(Vector2(40.0, 6.0)) < 0.01, "from the foot of the staff: %s" % turns[0][0][1])
	check((turns[0][0][2] as Vector2).is_equal_approx(DMath.rotated(Vector2.RIGHT, deg_to_rad(30.0))), "along its line")


func test_what_is_wrong_with_an_order() -> void:
	var waits: AttackPlan = _plan(2)
	waits.every = 5.0
	var profile: AIProfile = _profile([_plan(0), _plan(1), waits] as Array[AttackPlan], [0, 2, 7], 3)
	var said: String = "\n".join(profile.attack_plan_problems(_enemy(_profile([_plan(0), _plan(1), _plan(2)] as Array[AttackPlan], [0, 1, 2])).data.staffs, 4))
	for word: String in ["names attack plan 7", "plan 1 is not in attack_order", "plan 2 waits for something", "attack_order_again is 3"]:
		check(said.contains(word), "%s: %s" % [word, said])


func _phase(below: float, waits: float, profile: AIProfile) -> EnemyPhase:
	var phase := EnemyPhase.new()
	phase.health_below = below
	phase.health_waits = waits
	phase.transition = 0.25
	phase.profile = profile
	return phase


## However hard a hit is, a phase that waits is never skipped; its health stands till its time is over, then falls.
func test_the_health_waits_at_a_phases_mark() -> void:
	var one: AIProfile = _profile([_plan(0), _plan(1), _plan(2)] as Array[AttackPlan], [0, 1, 2])
	var body: Actor = _enemy(one, [&"bolt"], [_phase(0.7, 2.0, one), _phase(0.35, 0.0, one)] as Array[EnemyPhase])
	var told: Array = []
	body.health.waits_changed.connect(func(waits: bool) -> void: told.append(waits))
	_tick(body)
	body.health.take(5000.0)
	check_equal(body.health.health, 700.0, "it stops at the mark")
	_tick(body)
	check_equal(body.phases.current, 0, "the phase begins")
	var waited: int = 0
	while body.phases.waits_left > 0.0 and waited < 200:
		body.health.take(5000.0)
		_tick(body)
		waited += 1
	check(waited * STEP >= 2.25 and waited * STEP < 4.0, "it waits from the first attack on: %.2f s" % (waited * STEP))
	check_equal(body.health.health, 700.0, "nothing goes past it meanwhile")
	check_equal(told, [true, false], "told once each way")
	body.health.take(5000.0)
	check_equal(body.health.health, 0.0, "then it falls")


func test_the_health_waits_before_a_next_phase_only_when_that_one_waits() -> void:
	var one: AIProfile = _profile([_plan(0), _plan(1), _plan(2)] as Array[AttackPlan], [0, 1, 2])
	var body: Actor = _enemy(one, [&"bolt"], [_phase(0.5, 0.0, one)] as Array[EnemyPhase])
	_tick(body)
	body.health.take(5000.0)
	check(body.health.is_depleted(), "a plain phase holds nothing up")


## Its one player falls between the two staffs of an attack that aims each at another: the second goes the way the
## first did, and no one is asked where they stand.
func test_with_nobody_left_to_aim_at_an_attack_keeps_its_way() -> void:
	var plan: AttackPlan = _plan(0, 2.0)
	plan.staffs = PackedInt32Array([0, 1])
	plan.gap = 0.8
	plan.each_another = true
	var body: Actor = _enemy(_profile([plan] as Array[AttackPlan], [0]))
	var brain: AIBrain = Fixture.ai(body).brain
	_made(body, 0.5)
	check_equal([brain.state, brain.attack_aimed.size()], [AIBrain.State.ATTACK, 1], "the first staff is at it")
	var way: Vector2 = brain._locked_aim
	fx.players[0].set_down(true)
	_made(body, 1.0)
	check_equal([brain.state, brain.attack_aimed.size(), brain.target], [AIBrain.State.ATTACK, 2, null], "the second too, with nobody there")
	check_equal(brain._locked_aim, way, "the way the first went")
