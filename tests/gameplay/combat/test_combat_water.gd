extends "res://tests/support/suite.gd"
## Frost and lightning on still water (open-world OW5, gameplay/combat/water.gd): a frost touch on the
## floor freezes the water within its reach; a body walks over the ice and, left on it as it melts, is
## put on the nearest dry cell, never drowned; a lightning touch on water runs along every joined water
## and ice cell and strikes each body within one cell of it, or on its ice, once a spell a step, and
## is told to the view. Real actors with a real Mover and Combat, in the actor fixture's world.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## A pool across the room, x 144 to 176, y 0 to 200 (the fixture's bounds hold it).
const POOL: Rect2 = Rect2(144.0, -100.0, 32.0, 300.0)

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root, Fixture.FakeRegistry.new())
	_world.projectiles.grid().add_water(POOL)


func after_each() -> void:
	_world.free_all()


func _actor(at: Vector2, team: int) -> Actor:
	var controller := Fixture.Scripted.new()
	controller.team = team
	return _world.actor(at, [&"health", &"hurtbox", &"mover", &"caster"], controller)


## `count` ticks: each body's step and move, then Combat.
func _run(count: int) -> void:
	for i in count:
		for body in _world.actors:
			if is_instance_valid(body) and body.is_inside_tree():
				body.tick_step(Fixture.STEP)
		_world.combat.step(Fixture.STEP)


func _touch(element: StringName, at: Vector2, radius: float, tag: int = 7) -> void:
	_world.bus.floor_touched.emit(0, element, at, radius, tag)


func test_frost_freezes_the_water_and_a_body_walks_the_ice_and_is_put_on_dry_ground_as_it_melts() -> void:
	var grid: RoomGrid = _world.projectiles.grid()
	var walker: Actor = _actor(Vector2(120.0, 0.0), ActorsScript.TEAM_WIZARDS)
	_run(1)
	walker.velocity = Vector2(200.0, 0.0)
	walker.move(0.3)
	check(walker.place().x < 144.0, "the water stops a walk at its edge: %s" % walker.place())
	_touch(&"lightning", Vector2(300.0, 300.0), 4.0)
	_touch(&"fire", Vector2(160.0, 0.0), 24.0)
	_run(1)
	check(grid.water.ice_cells.is_empty(), "fire and a touch off the water freeze nothing")
	_touch(&"frost", Vector2(160.0, 0.0), 24.0)
	_run(int(1.0 / Fixture.STEP))
	check(grid.water.is_ice(grid.cell_of(Vector2(160.0, 0.0))), "the frost froze the water")
	walker.set_place(Vector2(136.0, 0.0))
	walker.velocity = Vector2(80.0, 0.0)
	walker.move(0.3)
	check_equal(walker.place(), Vector2(160.0, 0.0), "the walker walks onto the ice")
	_run(int(RoomWater.ICE_SECONDS / Fixture.STEP))
	check(grid.is_open_water(Vector2(160.0, 0.0)), "the ice melted")
	check(not grid.is_water(walker.place()) and not grid.circle_blocked(walker.place(), walker.wall_radius(), true), "the walker stands on dry ground, never drowned: %s" % walker.place())


func test_a_frost_shot_passing_freezes_the_cells_it_passes() -> void:
	var grid: RoomGrid = _world.projectiles.grid()
	var elements: Array[StringName] = [&"frost"]
	_world.bus.floor_passed.emit(PackedInt32Array([0]), PackedInt64Array([7]), elements, PackedVector2Array([Vector2(160.0, 40.0)]))
	_run(int(0.5 / Fixture.STEP))
	check(grid.water.is_ice(grid.cell_of(Vector2(160.0, 40.0))), "the cell under it froze")
	check(not grid.water.is_ice(grid.cell_of(Vector2(160.0, 80.0))), "and not the water far from it")


func test_lightning_runs_along_the_water_and_strikes_each_body_by_it_once() -> void:
	var near: Actor = _actor(Vector2(136.0, 150.0), ActorsScript.TEAM_ENEMIES)
	var far_side: Actor = _actor(Vector2(186.0, -80.0), ActorsScript.TEAM_ENEMIES)
	var away: Actor = _actor(Vector2(80.0, 0.0), ActorsScript.TEAM_ENEMIES)
	_run(1)
	var arcs: Array = []
	_world.bus.water_arced.connect(func(_caster: int, points: PackedVector2Array) -> void: arcs.append(points.duplicate()))
	var struck: Dictionary = {}
	_world.bus.damage_dealt.connect(func(_by: int, target: Node, _amount: float, _at: Vector2) -> void:
		struck[target] = int(struck.get(target, 0)) + 1)
	# Two touches of one spell in one step: one hit a body.
	_touch(&"lightning", Vector2(160.0, 0.0), 0.0)
	_touch(&"lightning", Vector2(160.0, 100.0), 0.0)
	_run(1)
	check_equal(arcs.size(), 2, "each touch's arc told to the view")
	check((arcs[0] as PackedVector2Array).size() > 100, "along the whole pool: %d cells" % (arcs[0] as PackedVector2Array).size())
	check_equal(int(struck.get(near, 0)), 1, "a body by the water is struck once")
	check_equal(int(struck.get(far_side, 0)), 1, "so is one by its far end")
	check(not struck.has(away), "one away from it is not")
	check(near.health.health < 50.0, "and takes its damage: %s" % near.health.health)


## Ice is slid on (open-world OW5b): a body walking on ice keeps its momentum and steers less (its
## walk turns toward its intent by `Mover.ICE_GRIP` times its speed a second): it starts slowly, glides
## on once its intent stops, and turns wide; on dry floor its walk follows its intent at once. The same
## steps make the same slide, and its momentum goes through a snapshot of the mover.
func test_a_body_on_ice_keeps_its_momentum_and_steers_less() -> void:
	var grid: RoomGrid = _world.projectiles.grid()
	var dry: Actor = _actor(Vector2(60.0, 0.0), ActorsScript.TEAM_WIZARDS)
	var skater: Actor = _actor(Vector2(120.0, -60.0), ActorsScript.TEAM_WIZARDS)
	for y in range(-90, 200, 20):
		_touch(&"frost", Vector2(160.0, float(y)), 16.0)
	_run(int(1.0 / Fixture.STEP))
	skater.set_place(Vector2(160.0, -60.0))
	check(grid.is_ice_at(skater.place()), "the skater stands on ice")
	check(not grid.is_ice_at(dry.place()), "the other on dry floor")
	var mover: Mover = skater.mover
	var speed: float = mover.speed
	(dry.controller as Fixture.Scripted).move = Vector2(0.0, 1.0)
	(skater.controller as Fixture.Scripted).move = Vector2(0.0, 1.0)
	_run(1)
	check(absf(dry.velocity.y - speed) < 0.01, "on dry floor: its whole walk at once: %s" % dry.velocity)
	check(skater.velocity.y > 0.0 and skater.velocity.y <= Mover.ICE_GRIP * speed * Fixture.STEP + 0.001, "on ice: it starts slowly, ICE_GRIP times its speed a second: %s" % skater.velocity)
	_run(int(1.0 / Mover.ICE_GRIP / Fixture.STEP) + 2)
	check(absf(skater.velocity.y - speed) < 0.01, "and comes to its whole walk in 1 / ICE_GRIP seconds: %s" % skater.velocity)
	(dry.controller as Fixture.Scripted).move = Vector2.ZERO
	(skater.controller as Fixture.Scripted).move = Vector2(1.0, 0.0)
	_run(1)
	check_equal(dry.velocity, Vector2.ZERO, "on dry floor it stops at once")
	check(skater.velocity.y > speed * 0.8 and skater.velocity.x > 0.0 and skater.velocity.x < speed * 0.2, "on ice it turns wide, still sliding on: %s" % skater.velocity)
	var kept: Vector2 = mover.slide
	(skater.controller as Fixture.Scripted).move = Vector2.ZERO
	_run(2)
	check(skater.velocity.length() > speed * 0.4, "its intent let go, it glides on: %s" % skater.velocity)
	mover.slide = kept
	check_equal(mover.slide, kept, "its momentum is the mover's state (`slide`), as a snapshot keeps it")
