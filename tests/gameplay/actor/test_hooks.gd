extends "res://tests/support/suite.gd"
## Lashes that hook what they strike first (`HookLine`, `Hooks`; docs/milestones/mini-bosses.md, the Fishing Rod):
## somebody comes all the way in and never into a hole, a prop holds the hook and dazes its caster, and each staff
## of an attack takes another player (`AttackPlan.each_another`).

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CRATE := preload("res://content/props/tombstone_slab/tombstone_slab.tres")
const STEP: float = 1.0 / 60.0
const START := Vector2(320.0, 240.0)
## Every way at once and two diagonals.
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(0.8, 0.6), Vector2(-0.6, 0.8)]

var fx: Fixture
var line: HookLine
var cards: Array[StringName] = [&"reel", &"reach", &"bigger", &"whip"]
var prop: Actor


func before_each() -> void:
	_world(1)


func after_each() -> void:
	if is_instance_valid(prop):
		prop.free()
	prop = null
	fx.free_all()


func _world(players: int) -> void:
	fx = Fixture.new(root, players)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))


## A body that throws `staffs` hooked lashes one after another, every 4 s.
func _rod(staffs: int = 1) -> Actor:
	line = HookLine.new()
	var plan := AttackPlan.new()
	plan.staffs = PackedInt32Array(range(staffs))
	plan.gap = 0.7 if staffs > 1 else 0.0
	plan.seconds = 2.5
	plan.pause = 1.5
	plan.opens = true
	plan.follows = true
	plan.each_another = staffs > 1
	plan.hooks = line
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.aim_lock = 0.3
	profile.rest_scale = 0.0
	profile.attack_plans = [plan] as Array[AttackPlan]
	var data: EnemyBase = Fixture.staffed([])
	for at in staffs:
		data.staffs.append(Fixture.staff_entry(cards, 1000.0, 1000.0, 3.0, 0.6))
	data.contact_damage = 0
	data.move_speed = 0.0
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


func _far(rod: Actor, player: int = 0) -> float:
	return fx.players[player].place().distance_to(rod.place())


func test_somebody_comes_all_the_way_in() -> void:
	for way in WAYS:
		var rod: Actor = _rod()
		fx.players[0].set_place(START + way * 150.0)
		check(_run(3.0, func() -> bool: return rod.hooks.states.has(Hooks.State.TOWS)), "%s: hooked" % way)
		_run(2.0, func() -> bool: return not rod.hooks.is_busy())
		_run(0.2)
		check(_far(rod) > 20.0 and _far(rod) <= CombatReels.LETS_GO + 10.0, "%s: pulled in to %.0f px" % [way, _far(rod)])
		check(not fx.combat.own_dazed(rod, rod.id), "%s: and not dazed" % way)
		after_each()
		before_each()


func test_who_steps_off_the_line_is_not_hooked() -> void:
	var rod: Actor = _rod()
	fx.players[0].set_place(START + Vector2(150.0, 0.0))
	_run(3.0, func() -> bool: return rod.caster.is_winding(0) and rod.caster.wind_left(0) < 0.25)
	fx.players[0].set_place(START + Vector2(150.0, 40.0))
	check(_run(1.0, func() -> bool: return rod.hooks.states.has(Hooks.State.BACK)), "it lands with nothing on it")
	check(_far(rod) > 140.0, "nobody moved")
	_run(Hooks.BACK_SECONDS + 0.1)
	check(rod.hooks.states.count(Hooks.State.NONE) == Hooks.MOST, "and is back")


func test_a_prop_in_the_way_holds_the_hook() -> void:
	var rod: Actor = _rod()
	fx.players[0].set_place(START + Vector2(150.0, 0.0))
	prop = PropBody.make(CRATE)
	prop.set_local_place(START + Vector2(90.0, 6.0))
	fx.wire(prop)
	root.add_child(prop)
	prop.ticking = false
	check(_run(3.0, func() -> bool: return rod.hooks.states.has(Hooks.State.STUCK)), "it is stuck")
	check(absf(rod.hooks.at[0].x - prop.place().x) < 24.0, "in the prop (%s)" % rod.hooks.at[0])
	check(fx.combat.own_dazed(rod, rod.id), "and can do nothing")
	_run(line.stuck_seconds - 0.3)
	check(rod.hooks.states.has(Hooks.State.STUCK), "for as long as it says")
	_run(0.6)
	check(not rod.hooks.is_busy() and not fx.combat.own_dazed(rod, rod.id), "then it comes loose")
	check(_far(rod) > 140.0, "and who stood behind it was never moved")


func test_nobody_is_pulled_into_a_hole() -> void:
	var rod: Actor = _rod()
	fx.players[0].set_place(START + Vector2(150.0, 0.0))
	fx.projectiles.grid().set_holes([Rect2(START + Vector2(60.0, -40.0), Vector2(32.0, 80.0))] as Array[Rect2])
	check(_run(3.0, func() -> bool: return rod.hooks.states.has(Hooks.State.TOWS)), "hooked over it")
	_run(2.0, func() -> bool: return not rod.hooks.is_busy())
	_run(0.4)
	check(fx.players[0].place().x > START.x + 92.0 and not fx.players[0].is_down(), "let go before it (%s)" % fx.players[0].place())


func test_each_staff_takes_another_player_and_one_alone_takes_both() -> void:
	for players: int in [1, 3]:
		fx.free_all()
		_world(players)
		var rod: Actor = _rod(2)
		for at in players:
			fx.players[at].set_place(START + [Vector2(120.0, 0.0), Vector2(-150.0, 0.0), Vector2(0.0, 190.0)][at])
		var hooked: Array[int] = []
		var on_struck := func(_by: int, struck: Node, _at: Vector2) -> void: hooked.append((struck as Actor).id if struck != null else -1)
		fx.bus.lash_struck.connect(on_struck)
		# (Its second attack too: it starts at the nearest again.)
		_run(3.4 + 4.0)
		check_equal(hooked.size(), 4, "%d players: two attacks of two hooks" % players)
		check(not hooked.has(-1), "%d players: every hook took somebody (%s)" % [players, hooked])
		for first in range(0, hooked.size() - 1, 2):
			check((hooked[first] != hooked[first + 1]) == (players > 1), "%d players: attack %d takes %s" % [players, first / 2 + 1, hooked])


func test_the_hook_holds_only_whom_its_reel_card_draws() -> void:
	cards = [&"reach", &"bigger", &"whip"]
	var rod: Actor = _rod()
	fx.players[0].set_place(START + Vector2(150.0, 0.0))
	check(_run(2.5, func() -> bool: return rod.hooks.states.count(Hooks.State.NONE) < Hooks.MOST), "its lash struck")
	check(rod.hooks.states.has(Hooks.State.BACK), "but without Reel its hook takes nobody along")
	cards = [&"reel", &"reach", &"bigger", &"whip"]


func test_a_stuck_hook_lets_go_of_everybody() -> void:
	var rod: Actor = _rod()
	fx.players[0].set_place(START + Vector2(150.0, 0.0))
	check(_run(3.0, func() -> bool: return rod.hooks.states.has(Hooks.State.TOWS)), "somebody is towed")
	_run(0.15)
	rod.hooks._stick(1)
	check(not rod.hooks.states.has(Hooks.State.TOWS), "nobody is towed while it is stuck")
	var from: float = _far(rod)
	_run(0.5)
	check(absf(_far(rod) - from) < 4.0, "and who was slides no further (%.1f px)" % absf(_far(rod) - from))


func test_who_is_towed_as_its_caster_goes_slides_no_further() -> void:
	var rod: Actor = _rod()
	fx.players[0].set_place(START + Vector2(150.0, 0.0))
	check(_run(3.0, func() -> bool: return rod.hooks.states.has(Hooks.State.TOWS)), "somebody is towed")
	_run(0.15)
	rod.hooks.detach()
	rod.hooks.states.fill(Hooks.State.NONE)
	var from: Vector2 = fx.players[0].place()
	for i in 30:
		fx.players[0].tick_step(STEP)
		fx.combat.step(STEP)
	check(fx.players[0].place().distance_to(from) < 4.0, "slid %.1f px" % fx.players[0].place().distance_to(from))
