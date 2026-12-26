extends "res://tests/support/suite.gd"
## Time standing still for one side (`StoppedTime`; the Pocket Watch): the players' bodies, shots and staffs
## go on while everything of the enemies stands, and what is done to a stopped foe. That every card goes on
## where it stopped: tests/core/test_stopped_time.gd.

const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const TICK: float = 1.0 / 60.0

var _world: Sided


## A world stepped as the Tick steps one: a body whose time stands is passed over.
class Sided:
	extends World

	func play(steps: int) -> void:
		for i in steps:
			table.stopped.step(TICK)
			for body: Actor in _bodies:
				if is_instance_valid(body) and body.is_inside_tree() and not table.stopped.stands(body.team()):
					body.step(TICK)
					body.move(TICK)
			projectiles.step(TICK)
			spells.step(TICK)
			combat.step(TICK)
			entities.step(TICK)


func before_each() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"sides"
	staff.slots = 8
	staff.cooldown = 0.2
	_world = Sided.new(root, shelf, staff)


func after_each() -> void:
	_world.free_all()


func _stop(seconds: float = 1.0) -> void:
	_world.table.stopped.stop_all_but(ActorsScript.TEAM_WIZARDS, seconds)


func _shot(caster: int, from: Vector2, velocity: Vector2, layers: int) -> int:
	return _world.projectiles.spawn(caster, from, velocity, 3.0, 5.0, layers)


func test_the_players_shots_and_casts_go_on_and_hit_a_stopped_foe() -> void:
	_world.add_wizard([&"bolt"])
	var foe: Actor = _world.add_enemy(&"foe", Vector2(90.0, 0.0)) as Actor
	_stop()
	_world.press(true)
	_world.play(50)
	check(_world.combat.health_of(foe) < World.HEALTH, "hurt while it stands: %s" % _world.combat.health_of(foe))
	check(_world.table.stopped.is_on(), "still stopped")


func test_a_foes_shot_stands_and_flies_on_and_one_struck_back_is_the_players() -> void:
	var wizard: Actor = _world.add_wizard([])
	var foe: Actor = _world.add_enemy(&"foe", Vector2(300.0, 200.0)) as Actor
	var shots: Node = _world.projectiles
	var theirs: int = _shot(foe.id, Vector2(200.0, -100.0), Vector2(-60.0, 0.0), shots.LAYER_PLAYER)
	var ours: int = _shot(wizard.id, Vector2(200.0, 100.0), Vector2(-60.0, 0.0), shots.LAYER_ENEMY)
	_world.play(1)
	var at: Vector2 = shots.get_position_of(theirs)
	var ours_at: Vector2 = shots.get_position_of(ours)
	_stop(0.5)
	_world.play(20)
	check_equal(shots.get_position_of(theirs), at, "it hangs where it was")
	check(shots.stands_still(theirs) and not shots.stands_still(ours), "whose stands")
	check(shots.get_position_of(ours).distance_to(ours_at) > 15.0, "ours flies on")
	_world.play(20)
	check(shots.get_position_of(theirs).x < at.x - 5.0, "and flies on after")
	check(is_equal_approx(shots.get_position_of(theirs).y, at.y), "the way it flew")


func test_a_stopped_foes_shot_harms_nobody_who_walks_into_it() -> void:
	var wizard: Actor = _world.add_wizard([])
	var foe: Actor = _world.add_enemy(&"foe", Vector2(300.0, 200.0)) as Actor
	_shot(foe.id, Vector2(40.0, 0.0), Vector2(-1.0, 0.0), _world.projectiles.LAYER_PLAYER)
	_stop()
	_world.brain.move = Vector2.RIGHT
	_world.play(20)
	check(wizard.place().x > 20.0, "it walks: %s" % wizard.place())
	check_equal(_world.combat.health_of(wizard), World.HEALTH, "through it unhurt")


func test_a_status_on_a_stopped_foe_counts_nothing_down() -> void:
	_world.add_wizard([])
	var foe: Actor = _world.add_enemy(&"foe", Vector2(90.0, 0.0)) as Actor
	_world.play(1)
	_world.combat.apply_status(_world.wizard.id, foe, &"burn", 2.0, 1.0)
	_world.play(5)
	var left: float = _world.combat.status_left(foe, &"burn")
	var health: float = _world.combat.health_of(foe)
	_stop(0.5)
	_world.play(30)
	check_equal(_world.combat.status_left(foe, &"burn"), left, "it burns no shorter")
	check_equal(_world.combat.health_of(foe), health, "nor hurts meanwhile")
	_world.play(30)
	check(_world.combat.status_left(foe, &"burn") < left, "and burns on after")


func test_a_push_on_a_stopped_foe_waits_and_throws_it_after() -> void:
	_world.add_wizard([])
	var foe: Actor = _world.add_enemy(&"foe", Vector2(90.0, 0.0)) as Actor
	_world.play(1)
	var at: Vector2 = foe.place()
	_stop(0.5)
	_world.play(2)
	_world.combat.hit(_world.wizard.id, foe, 5.0, Vector2.RIGHT, 200.0)
	_world.play(20)
	check_equal(foe.place(), at, "it stands under the blow")
	_world.play(30)
	check(foe.place().x > at.x + 4.0, "and is thrown as its time goes on: %s from %s" % [foe.place(), at])


func test_a_killed_foe_dies_while_it_stands() -> void:
	_world.add_wizard([])
	var foe: Actor = _world.add_enemy(&"foe", Vector2(90.0, 0.0), 10.0) as Actor
	_stop()
	_world.play(1)
	_world.combat.hit(_world.wizard.id, foe, 50.0)
	check(not is_instance_valid(foe) or foe.is_dying(), "it is dead")


func test_a_snapshot_and_a_views_copy_hold_the_stop() -> void:
	_world.add_wizard([])
	_stop(1.0)
	_world.play(10)
	var stopped: StoppedTime = _world.table.stopped
	var snapshot := Snapshot.take({"actors": _world.table}, root)
	var left: float = stopped.left
	_world.play(80)
	check(not stopped.is_on(), "over")
	snapshot.restore({"actors": _world.table}, root)
	stopped = _world.table.stopped
	check_equal([stopped.left, stopped.whole, stopped.side], [left, 1.0, ActorsScript.TEAM_WIZARDS], "as it was")
	var copy := StoppedTime.new()
	copy.copy_from(stopped)
	check(copy.stands(ActorsScript.TEAM_ENEMIES) and copy.left == left, "a view's copy says the same")


func test_the_longer_of_two_stops_stands_and_a_new_run_has_none() -> void:
	var stopped := StoppedTime.new()
	stopped.stop_all_but(ActorsScript.TEAM_WIZARDS, 1.0)
	check(stopped.is_on() and not stopped.stands(ActorsScript.TEAM_ENEMIES), "from the next steps on")
	stopped.step(0.25)
	stopped.stop_all_but(ActorsScript.TEAM_WIZARDS, 0.5)
	stopped.step(0.25)
	check_equal([stopped.left, stopped.whole], [0.75, 1.0], "a shorter one adds nothing")
	stopped.clear()
	check(not stopped.is_on(), "cleared")
