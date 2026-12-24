extends "res://tests/support/suite.gd"
## The Reel card (docs/CARRIERS.md, "Reel"): whoever the next spell hits is drawn all the way in to its caster.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = 1.0 / 60.0
const StaffKit := preload("res://tests/support/staff_kit.gd")
const START := Vector2(320.0, 240.0)
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2(0.6, 0.8)]

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 2)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 640.0, 480.0))
	fx.players[0].set_place(START)
	fx.players[1].set_place(Vector2(60.0, 60.0))


func after_each() -> void:
	fx.free_all()


func _foe(at: Vector2, mass: float = 1.0, boss: bool = false) -> Actor:
	var data: EnemyBase = Fixture.staffed([])
	data.contact_damage = 0
	data.move_speed = 0.0
	data.max_health = 1000.0
	data.boss = boss
	data.stats = ActorStats.new()
	data.stats.mass = mass
	return fx.imp(at, data)


func _reel(body: Actor, strength: float = 1.0) -> void:
	fx.combat.events.reel_requested.emit(fx.players[0].id, body, strength, Color.WHITE, 0)


func _run(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		for body: Actor in fx.enemies + fx.players:
			body.tick_step(STEP)
		fx.spells.set_aim(0, START, Vector2.RIGHT)
		fx.combat.step(STEP)
		fx.projectiles.step(STEP)
		fx.spells.step(STEP)


func _far(body: Actor) -> float:
	return body.place().distance_to(fx.players[0].place())


func test_a_foe_comes_all_the_way_in_from_any_way() -> void:
	for way in WAYS:
		var foe: Actor = _foe(START + way * 170.0)
		_reel(foe)
		_run(1.2)
		check(_far(foe) > 20.0 and _far(foe) <= CombatReels.LETS_GO + 8.0, "%s: drawn in to %.0f px" % [way, _far(foe)])
		check(is_zero_approx(fx.combat.knockback_of(foe).length()), "%s: and stands still" % way)
		foe.set_place(Vector2(600.0, 30.0))


func test_a_heavy_foe_comes_its_share_and_more_cards_bring_it_further() -> void:
	var heavy: Actor = _foe(START + Vector2(184.0, 0.0), 3.0)
	_reel(heavy)
	_run(1.2)
	check(absf(_far(heavy) - 134.0) < 10.0, "a third of the way: %.0f px off" % _far(heavy))
	heavy.set_place(START + Vector2(184.0, 0.0))
	_reel(heavy, 3.0)
	_run(1.2)
	check(_far(heavy) <= CombatReels.LETS_GO + 8.0, "three cards bring it all the way: %.0f px" % _far(heavy))


func test_a_boss_stays() -> void:
	var boss: Actor = _foe(START + Vector2(150.0, 0.0), 1.0, true)
	_reel(boss, 5.0)
	_run(0.6)
	check(absf(_far(boss) - 150.0) < 1.0, "not moved: %.0f px" % _far(boss))


func test_never_through_a_wall() -> void:
	fx.projectiles.grid().add_wall(Rect2(START.x + 70.0, START.y - 60.0, 16.0, 120.0))
	var foe: Actor = _foe(START + Vector2(150.0, 0.0))
	_reel(foe)
	_run(2.0)
	check(foe.place().x > START.x + 86.0, "held up by the wall: %.0f px off" % _far(foe))
	check(_far(foe) < 120.0, "but it came as far as that: %.0f px off" % _far(foe))
	check(not fx.combat.reels.holds(foe.id), "and let go")


func test_let_go_before_a_hole() -> void:
	fx.projectiles.grid().add_hole(Rect2(START.x + 60.0, START.y - 60.0, 32.0, 120.0))
	var foe: Actor = _foe(START + Vector2(150.0, 0.0))
	_reel(foe)
	_run(1.5)
	check(_far(foe) < 130.0, "it came as far as the hole: %.0f px off" % _far(foe))
	check(foe.place().x > START.x + 92.0 and not foe.is_down(), "stands before the hole: %.0f px off" % _far(foe))


func test_a_friend_comes_gently() -> void:
	var friend: Actor = fx.players[1]
	friend.set_place(START + Vector2(200.0, 0.0))
	var foe: Actor = _foe(START - Vector2(200.0, 0.0))
	_reel(friend)
	_reel(foe)
	_run(0.2)
	check(_far(friend) < 195.0 and _far(friend) > _far(foe) + 15.0, "slower than a foe: %.0f and %.0f px" % [_far(friend), _far(foe)])


func test_its_caster_leaving_lets_go() -> void:
	var foe: Actor = _foe(START + Vector2(200.0, 0.0))
	_reel(foe)
	_run(0.1)
	check(fx.combat.reels.holds(foe.id), "on its way")
	fx.combat.unregister_actor(fx.players[0])
	_run(0.1)
	check(not fx.combat.reels.holds(foe.id), "nobody draws it")


func test_a_downed_caster_lets_go() -> void:
	var foe: Actor = _foe(START + Vector2(200.0, 0.0))
	_reel(foe)
	_run(0.1)
	check(fx.combat.reels.holds(foe.id), "on its way")
	fx.players[0].set_down(true)
	_run(0.1)
	check(fx.players[0].is_down(), "down")
	check(not fx.combat.reels.holds(foe.id), "nobody draws it")


func test_with_pull_the_two_meet() -> void:
	var foe: Actor = _foe(START + Vector2(140.0, 0.0))
	StaffKit.build(fx.spells, 0, 0, [&"pull", &"reel", &"bolt"] as Array[StringName])
	_run(0.1)
	fx.spells.cast_staff(0, 0, START, Vector2.RIGHT, 100.0)
	_run(1.6)
	check(fx.players[0].place().x > START.x + 20.0, "the caster went: %.0f px" % (fx.players[0].place().x - START.x))
	check(_far(foe) < 60.0, "and they meet: %.0f px apart" % _far(foe))


func test_the_whole_cast_on_three_carriers() -> void:
	for carrier: StringName in [&"bolt", &"beam", &"whip"]:
		var foe: Actor = _foe(START + Vector2(75.0, 0.0))
		StaffKit.build(fx.spells, 0, 0, [&"reel", carrier] as Array[StringName])
		_run(0.1)
		check(fx.spells.cast_staff(0, 0, START, Vector2.RIGHT, 100.0) != fx.spells.REFUSED, "%s: cast" % carrier)
		_run(1.6)
		check(_far(foe) <= CombatReels.LETS_GO + 14.0, "%s: drawn in to %.0f px" % [carrier, _far(foe)])
		foe.set_place(Vector2(600.0, 30.0))
