extends RefCounted
## What one staff of a boss takes from a wizard who walks out of it from the first tick of its warning, or stands still:
## the real body and its AI with that one attack, in the AI tests' small world (`AIFixture`), hitting as hard as the
## foes of its place do. A planted staff stands at the body's own feet. The wizard is put `off` the body as the
## warning starts and walks (no dash, no shove: what a hit moves is not in it): a straight line, or as they are told each step.
##
##     StepAway.new(root).costs(CRUTCH, entry, plan, 1.8, Vector2(30.0, 0.0), Vector2.RIGHT)   # health lost within one second, at most
##     away.costs_on(ROD, entry, plan, 1.8, Vector2(70.0, 0.0), StepAway.round_it(1.0))   # the same of who circles it
##     away.whole   # all that attack took of them

const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = 1.0 / 60.0
## px a second a wizard walks.
const WALKS: float = 90.0
## Seconds that count together, seconds watched from the cast on (and at least from the attack's end), and the most waited for the warning.
const TOGETHER: float = 1.0
const WATCHED: float = 2.6
const LEFT_IN_AIR: float = 1.2
const WAITS: float = 13.0
const HEALTH: float = 1000000.0

## All the health the last attack played took of the wizard.
var whole: float = 0.0
var _root: Node
var _time: float = 0.0
var _warned: float = -1.0


func _init(root: Node) -> void:
	_root = root


## The most it takes within TOGETHER of a wizard put `off` the body who walks along `way` (ZERO: stands); -1 when
## the staff was never cast.
func costs(boss: EnemyBase, entry: StaffCards, plan: AttackPlan, harm: float, off: Vector2, way: Vector2) -> float:
	return _play(_alone(boss, entry, plan), entry.staff.wind_up + WATCHED, harm, off, func(_from_body: Vector2) -> Vector2: return way)


## A walk round the body for `costs_on`, the one way (1) or the other (-1).
static func round_it(turn: float) -> Callable:
	return func(from_body: Vector2) -> Vector2: return from_body.normalized().orthogonal() * turn


## The same of the whole attack, made once by the boss's own profile (`costs` has the body cast the staff as any foe does):
## its stream poured on and aimed anew as its plan says. The wizard's way may change as they go:
## `way_from` is told where they are from the body, and says which way they walk now (a way as long as 1).
func costs_on(boss: EnemyBase, entry: StaffCards, plan: AttackPlan, harm: float, off: Vector2, way_from: Callable) -> float:
	var data: EnemyBase = _alone(boss, entry, plan)
	data.profile.attack_first = 0.0
	data.profile.attack_plans[0].pause = WAITS
	return _play(data, maxf(entry.staff.wind_up + WATCHED, plan.seconds + LEFT_IN_AIR), harm, off, way_from, data.profile)


## `data` played till `watched` seconds after its warning began; with a `profile` its brain goes by that, else by the
## world's plain one.
func _play(data: EnemyBase, watched: float, harm: float, off: Vector2, way_from: Callable, profile: AIProfile = null) -> float:
	var world := AIFixture.new(_root, 1)
	var wizard: Actor = world.players[0]
	# (Where the whole attack is played its aim begins on them, so they stand there from the first.)
	wizard.set_local_place(off if profile != null else off.normalized() * 100.0)
	wizard.health.max_health = HEALTH
	wizard.health.health = HEALTH
	var body: Actor = world.enemy(data.scene, data, Vector2.ZERO, func(made: Actor) -> void: AIFixture.ai(made).profile = profile)
	body.harm = harm
	world.bus.cast_winding.connect(_on_winding.unbind(12))
	_time = 0.0
	_warned = -1.0
	var losses: Array[Vector2] = []
	var health: float = HEALTH
	var placed: bool = false
	while _time < (WAITS if _warned < 0.0 else _warned + watched):
		body.step(STEP)
		body.set_local_place(body.position + body.velocity * STEP)
		world.combat.step(STEP)
		world.projectiles.step(STEP)
		world.spells.call("step", STEP)
		world.board.step(STEP)
		_time += STEP
		if _warned < 0.0:
			continue
		if placed:
			wizard.velocity = way_from.call(wizard.position - body.position) * WALKS
			wizard.set_local_place(wizard.position + wizard.velocity * STEP)
		else:
			wizard.set_local_place(body.position + off)
		placed = true
		if wizard.health.health < health:
			losses.append(Vector2(_time, health - wizard.health.health))
			health = wizard.health.health
	whole = HEALTH - health
	world.free_all()
	return _most_together(losses) if _warned >= 0.0 else -1.0


func _on_winding() -> void:
	if _warned < 0.0:
		_warned = _time


## The boss with this one attack of this one staff, no phases, partners or touch.
static func _alone(boss: EnemyBase, entry: StaffCards, plan: AttackPlan) -> EnemyBase:
	var attack := plan.duplicate() as AttackPlan
	attack.staffs = PackedInt32Array([0])
	attack.within = 0.0
	attack.calls = -1
	attack.called = false
	attack.urgent = false
	attack.every = 0.0
	attack.needs_front = false
	if attack.plants != null:
		attack.plants = attack.plants.duplicate() as StaffPlant
		attack.plants.marks = PackedVector3Array()
		attack.plants.foot = Vector2.ZERO
	var profile := boss.profile.duplicate() as AIProfile
	profile.attack_plans = [attack] as Array[AttackPlan]
	profile.attack_order = PackedInt32Array()
	profile.attack_first = 0.1
	profile.randomness = 0.0
	var data := boss.duplicate() as EnemyBase
	data.profile = profile
	data.staffs = [entry] as Array[StaffCards]
	data.phases = [] as Array[EnemyPhase]
	data.partners = [] as Array[StringName]
	data.entrance = null
	data.contact_damage = 0
	return data


## The most lost within TOGETHER, of losses as (seconds, health).
static func _most_together(losses: Array[Vector2]) -> float:
	var most: float = 0.0
	for first in losses:
		var sum: float = 0.0
		for loss in losses:
			if loss.x >= first.x and loss.x < first.x + TOGETHER:
				sum += loss.y
		most = maxf(most, sum)
	return most
