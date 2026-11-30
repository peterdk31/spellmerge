extends "res://tests/support/suite.gd"
## A body in the air (a Leap's jump, content/spells/carriers/leap/; the owner, 2026-11-30: "nothing
## touches it") is out of Combat's reach: no hit, touch or new status lands on it, it touches nobody,
## and nothing finds it as a target; what was on it when it left the floor stays on it, and it is in
## reach again the tick it lands. Real actors with a real Mover and Combat, in the actor fixture's
## world; the card's own side is in `content/spells/carriers/leap/test_leap.gd`.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root, Fixture.FakeRegistry.new())


func after_each() -> void:
	_world.free_all()


## A kit actor on `team` with Health 50, a Hurtbox, a Contact of `touch` damage, a Mover and a
## caster (a move is asked of a caster's number).
func _actor(at: Vector2, team: int, touch: int = 0) -> Actor:
	var controller := Fixture.Scripted.new()
	controller.team = team
	var body: Actor = _world.actor(at, [&"health", &"hurtbox", &"contact", &"mover", &"caster"], controller)
	if touch > 0:
		# Combat reads a body's touch as its hurt shape registers: registered again with it.
		body.contact.damage = touch
		body.hurtbox.detach()
		body.hurtbox.attach()
	return body


## `body` jumps `move` over `seconds` (as a Leap asks it).
func _leap(body: Actor, move: Vector2, seconds: float) -> void:
	_world.bus.caster_move_requested.emit(body.caster_number(), &"leap", move, seconds, _world.tag_of(body))


## `count` ticks: each body's step and move, then Combat.
func _run(count: int) -> void:
	for i in count:
		for body in _world.actors:
			if is_instance_valid(body) and body.is_inside_tree():
				body.tick_step(Fixture.STEP)
		_world.combat.step(Fixture.STEP)


func test_no_hit_lands_on_a_body_in_the_air_and_it_is_no_target() -> void:
	var mage: Actor = _actor(Vector2.ZERO, ActorsScript.TEAM_WIZARDS)
	var foe: Actor = _actor(Vector2(300.0, 0.0), ActorsScript.TEAM_ENEMIES)
	_run(1)
	var found: Array[Node2D] = []
	check_equal(_world.projectiles.targets_in(Vector2.ZERO, 40.0, ProjectilesScript.ACTOR_LAYERS, found), 1, "on the floor it is a target")
	_leap(mage, Vector2(0.0, 0.0), 1.0)
	check(mage.is_airborne(), "in the air")
	check_equal(_world.projectiles.targets_in(Vector2.ZERO, 40.0, ProjectilesScript.ACTOR_LAYERS, found), 0, "in the air nothing finds it")
	check(not _world.combat.hit(foe.id, mage, 5), "a hit does not land")
	check_equal(mage.health.health, 50.0, "and takes nothing")
	check(not _world.combat.apply_status(foe.id, mage, &"burn", 3.0, 1.0), "no status is put on it")
	check(_world.combat.is_registered(mage), "its row is kept")
	_run(int(1.0 / Fixture.STEP) + 2)
	check(not mage.is_airborne(), "it landed")
	check_equal(_world.projectiles.targets_in(mage.global_position, 40.0, ProjectilesScript.ACTOR_LAYERS, found), 1, "a target again")
	check(_world.combat.hit(foe.id, mage, 5), "and a hit lands")
	check_equal(mage.health.health, 45.0, "taking its damage")


func test_what_was_on_it_stays_while_it_is_up() -> void:
	var mage: Actor = _actor(Vector2.ZERO, ActorsScript.TEAM_WIZARDS)
	var foe: Actor = _actor(Vector2(300.0, 0.0), ActorsScript.TEAM_ENEMIES)
	_run(1)
	check(_world.combat.apply_status(foe.id, mage, &"chill", 5.0, 1.0), "chilled on the floor")
	_world.combat.give_barrier(mage, 2, 5.0, 0)
	_leap(mage, Vector2.ZERO, 0.5)
	_run(2)
	check(mage.is_airborne(), "in the air")
	check(_world.combat.has_status(mage, &"chill"), "its chill is still on it")
	check_equal(_world.combat.shield(mage), 2, "and its barrier")


func test_what_it_takes_itself_still_heals_it_in_the_air() -> void:
	# Review, 2026-11-30: a potion drunk mid-jump was used up and healed nothing.
	var mage: Actor = _actor(Vector2.ZERO, ActorsScript.TEAM_WIZARDS)
	var foe: Actor = _actor(Vector2(300.0, 0.0), ActorsScript.TEAM_ENEMIES)
	_run(1)
	check(_world.combat.hit(foe.id, mage, 20), "hurt on the floor")
	_leap(mage, Vector2.ZERO, 1.0)
	check(mage.is_airborne(), "in the air")
	_world.bus.health_gift_requested.emit(mage.id, 10.0, 0.0)
	check_equal(mage.health.health, 40.0, "its potion's heal lands")


func test_a_burn_runs_on_in_the_air_but_its_ticks_miss() -> void:
	var mage: Actor = _actor(Vector2.ZERO, ActorsScript.TEAM_WIZARDS)
	var foe: Actor = _actor(Vector2(300.0, 0.0), ActorsScript.TEAM_ENEMIES)
	_run(1)
	check(_world.combat.apply_status(foe.id, mage, &"burn", 6.0, 4.0), "burning on the floor")
	_run(int(1.0 / Fixture.STEP))
	var burnt: float = mage.health.health
	check(burnt < 50.0, "the burn ticks on the floor (%s)" % burnt)
	_leap(mage, Vector2.ZERO, 2.0)
	_run(int(1.5 / Fixture.STEP))
	check(mage.is_airborne() and _world.combat.has_status(mage, &"burn"), "in the air, still burning")
	check_equal(mage.health.health, burnt, "its ticks miss while it is up")
	_run(int(1.5 / Fixture.STEP))
	check(not mage.is_airborne() and mage.health.health < burnt, "and land again once it is down (%s)" % mage.health.health)


func test_a_body_in_the_air_touches_nobody_and_is_touched_by_nobody() -> void:
	var imp: Actor = _actor(Vector2.ZERO, ActorsScript.TEAM_ENEMIES, 3)
	var mage: Actor = _actor(Vector2(6.0, 0.0), ActorsScript.TEAM_WIZARDS)
	_run(1)
	check_equal(mage.health.health, 47.0, "on the floor the imp's touch hurts")
	_leap(imp, Vector2.ZERO, 2.0)
	_run(int(Combat.CONTACT_COOLDOWN / Fixture.STEP) + 3)
	check(imp.is_airborne(), "the imp is in the air")
	check_equal(mage.health.health, 47.0, "an imp in the air touches nobody under it, past the touch's cooldown")
	_run(int(1.0 / Fixture.STEP) + 3)
	check(not imp.is_airborne() and mage.health.health < 47.0, "landed on the wizard, it touches it again (%s)" % mage.health.health)
	var before: float = mage.health.health
	_leap(mage, Vector2.ZERO, 3.0)
	_run(int(Combat.CONTACT_COOLDOWN / Fixture.STEP) + 4)
	check(mage.is_airborne(), "the wizard is in the air past the touch's cooldown")
	check_equal(mage.health.health, before, "and the imp under it does not touch it")
