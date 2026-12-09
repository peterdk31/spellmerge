extends "res://tests/support/relic_rig.gd"
## Void Step (content/relics/void_step/; the owner, 2026-12-09: "Void step: walk over it", "complete
## freedom", fabled): its wearer's body walks the void between a biome's pieces (the dark the grid lays
## outside them, `RoomGrid.wall_outside`, and a piece's ground's edge off its slab, `add_wall`'s
## `built` false) as floor (`RelicBase.walks_void`, `RelicEffects.walks_void`, the Mover's
## `walks_void`, `RoomGrid.walk_mask`). A built wall still stops it, as do the grid's outer ring and a
## hole; nobody else walks the void; taken off over it, its wearer falls and comes back on its last
## ground. Room entry from the void, the seals, the secrets and the map teleport are
## tests/gameplay/flow/test_void_walk.gd; the grid's marks tests/core/test_void_cells.gd.
const ID: StringName = &"void_step"
const STEP: float = 1.0 / 60.0
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
## Two pieces with the void between them: A's floor ends at x -48 (its slab's edge, the void, from -48
## to -40), B begins at 80; a built wall stands in B (a pillar of the room's own).
const PIECE_A := Rect2(-200.0, -100.0, 160.0, 200.0)
const PIECE_B := Rect2(80.0, -100.0, 160.0, 200.0)
const EDGE_A := Rect2(-48.0, -100.0, 8.0, 200.0)
const PILLAR := Rect2(144.0, 40.0, 16.0, 40.0)


func test_it_is_a_fabled_relic_that_walks_the_void() -> void:
	var relic: RelicBase = _check_relic(ID)
	check(relic != null and relic.walks_void and relic.tier == LootTier.FABLED, "a fabled relic that walks the void")
	check(relic != null and not relic.shapes_spells() and relic.ward == &"" and relic.passes == &"", "it changes no card, wards nothing and passes nothing")
	var effects: RelicEffects = RelicEffects.of([relic])
	check(effects.walks_void and not effects.same_as(null), "its summary walks the void")


func test_worn_it_walks_the_void_and_copies_walk_as_one() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	check(body.mover.walks_void, "worn: its body walks the void")
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	check(body.mover.walks_void, "two copies: the same")
	var bag: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	check(body.inventory.take(bag, ID) and body.mover.walks_void, "one let go: still")
	check(body.inventory.take(bag, ID) and not body.mover.walks_void, "none: no more")
	var plain: Actor = _wizard([&"bolt"], &"", 1, Vector2(0.0, 40.0))
	check(not plain.mover.walks_void, "a wizard without it does not")


func test_only_a_worn_one_walks_the_void() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	check(body.inventory.take_off_relic(0) == Inventory.Refusal.NONE, "taken off its slot into the bag")
	check(not body.mover.walks_void, "carried in the bag it does nothing")
	check(body.inventory.wear_relic(0, ID) == Inventory.Refusal.NONE and body.mover.walks_void, "worn again: it walks the void")


func test_its_wearer_walks_across_the_void_and_nobody_else_does() -> void:
	_lay()
	var wearer: Actor = _wizard([&"bolt"], ID, 0, Vector2(-100.0, 0.0))
	var plain: Actor = _wizard([&"bolt"], &"", 1, Vector2(-100.0, -40.0))
	var over: bool = false
	for _i in 180:
		_walk(wearer, Vector2(90.0, 0.0))
		_walk(plain, Vector2(90.0, 0.0))
		over = over or wearer.mover.on_void
	check(wearer.place().x > PIECE_B.position.x + 20.0, "the wearer walked off A's slab, over the void and onto B: %s" % wearer.place())
	check(over, "and stood over the void on the way")
	check(not wearer.mover.on_void, "on B's floor it is no longer over the void")
	check(plain.place().x <= EDGE_A.position.x, "a wizard without it stops at A's edge: %s" % plain.place())


func test_a_built_wall_and_the_bounds_stop_its_wearer_and_a_hole_does_not() -> void:
	_lay()
	var grid: RoomGrid = _world.projectiles.grid()
	grid.add_hole(Rect2(-160.0, 60.0, 16.0, 16.0))
	var wearer: Actor = _wizard([&"bolt"], ID, 0, Vector2(100.0, 60.0))
	for _i in 120:
		_walk(wearer, Vector2(90.0, 0.0))
	check(wearer.place().x < PILLAR.position.x, "the room's own wall stops it: %s" % wearer.place())
	wearer.set_place(Vector2(0.0, 0.0))
	for _i in 600:
		_walk(wearer, Vector2(0.0, -120.0))
	var bounds: Rect2 = _world.projectiles.bounds()
	check(wearer.place().y > bounds.position.y + RoomGrid.WALL_CELL, "the void ends inside the bounds: it stops at their ring (%s, bounds %s)" % [wearer.place(), bounds])
	wearer.set_place(Vector2(-120.0, 68.0))
	var over_hole: bool = false
	for _i in 60:
		_walk(wearer, Vector2(-90.0, 0.0))
		over_hole = over_hole or (grid.is_hole(wearer.place()) and wearer.mover.on_void)
	check(wearer.place().x < -160.0 and over_hole and not wearer.is_falling(), "a room's hole is the void to it (the owner, 2026-12-09): it walked over it and never fell (%s)" % wearer.place())
	var plain: Actor = _wizard([&"bolt"], &"", 1, Vector2(-120.0, 68.0))
	for _i in 60:
		_walk(plain, Vector2(-90.0, 0.0))
	check(plain.place().x > -144.0 and not plain.is_falling(), "anyone else stops at its lip (%s)" % plain.place())


func test_taken_off_over_the_void_it_falls_and_comes_back_on_its_ground() -> void:
	_lay()
	var grid: RoomGrid = _world.projectiles.grid()
	# A hole far off, so the grid keeps each body's last ground (`Actor.ground`), as a biome does.
	grid.add_hole(Rect2(200.0, -96.0, 8.0, 8.0))
	var wearer: Actor = _wizard([&"bolt"], ID, 0, Vector2(-100.0, 0.0))
	for _i in 60:
		_walk(wearer, Vector2(90.0, 0.0))
	check(grid.is_void(wearer.place()) and wearer.mover.on_void, "over the void: %s" % wearer.place())
	check(wearer.has_ground and not grid.is_void(wearer.ground), "its last ground is A's floor, never the void (%s)" % wearer.ground)
	check(wearer.inventory.take_off_relic(0) == Inventory.Refusal.NONE, "the relic taken off there")
	_walk(wearer, Vector2.ZERO)
	check(wearer.is_falling(), "the void no longer holds it: it falls")
	for _i in roundi(HoleRules.FALL_SECONDS / STEP) + 4:
		wearer.step(STEP)
	check(not wearer.is_falling() and not grid.is_void(wearer.place()), "back on its ground: %s" % wearer.place())


func test_downed_over_the_void_it_drifts_back_to_the_last_floor_it_stood_on() -> void:
	_lay()
	var wearer: Actor = _wizard([&"bolt"], ID, 0, Vector2(-100.0, 0.0))
	for _i in 60:
		_walk(wearer, Vector2(90.0, 0.0))
	var grid: RoomGrid = _world.projectiles.grid()
	check(grid.is_void(wearer.place()) and wearer.mover.has_last_ground and not grid.is_void(wearer.mover.last_ground), "over the void, its last floor A's: %s" % wearer.mover.last_ground)
	var floor_at: Vector2 = wearer.mover.last_ground
	var from: Vector2 = wearer.place()
	wearer.set_down(true)
	var steps: Array[float] = []
	for _i in 120:
		_walk(wearer, Vector2.ZERO)
		steps.append(wearer.place().distance_to(floor_at))
	check(not wearer.is_falling(), "downed there it does not fall (the owner: \"Drift to the last stepped ground\")")
	check(steps[0] > 0.0 and steps[0] < from.distance_to(floor_at) and steps[0] > from.distance_to(floor_at) - 2.0, "it drifts, a little a step, never a jump (%s from %s)" % [steps[0], from.distance_to(floor_at)])
	check(wearer.place() == floor_at and wearer.is_downed(), "back on the last floor it stood on, within reach, still down: %s" % wearer.place())


func test_its_jump_crosses_the_void_and_anyone_elses_stops() -> void:
	_lay()
	var wearer: Actor = _wizard([&"bolt"], ID, 0, Vector2(-100.0, 0.0))
	var goal: Vector2 = wearer.mover.jump_goal(Vector2(-100.0, 0.0), Vector2(120.0, 0.0))
	check_equal(goal, Vector2(120.0, 0.0), "a wearer's teleport lands across the void")
	var mid: Vector2 = wearer.mover.jump_goal(Vector2(-100.0, 0.0), Vector2(20.0, 0.0))
	check_equal(mid, Vector2(20.0, 0.0), "or on it")
	var plain: Actor = _wizard([&"bolt"], &"", 1, Vector2(-100.0, 40.0))
	check(plain.mover.jump_goal(Vector2(-100.0, 40.0), Vector2(120.0, 40.0)).x < EDGE_A.position.x, "anyone else's stops short of A's edge")


## Every move crosses the void for its wearer, as its walk does (the owner, 2026-12-09: "Yes, all
## movement"): a dash, a pull, a recoil and a leap ride the walk (`RoomGrid.walk_place`, `fly_body`), a
## teleport its goal (`Mover.jump_goal`); anyone else's stops at the void's edge.
func test_every_move_crosses_the_void_for_its_wearer() -> void:
	_lay()
	for mode: StringName in [&"dash", &"pull", &"recoil", &"leap", &"teleport"]:
		var wearer: Actor = _wizard([&"bolt"], ID, 0, Vector2(-100.0, 0.0))
		var plain: Actor = _wizard([&"bolt"], &"", 1, Vector2(-100.0, 40.0))
		for body: Actor in [wearer, plain]:
			_world.bus.caster_move_requested.emit(body.caster_number(), mode, Vector2(220.0, 0.0), 0.6, SpellTag.make(body.caster_number(), 0, 0, 0))
		for _i in 60:
			for body: Actor in [wearer, plain]:
				body.mover.step(STEP)
				body.move(STEP)
		check(wearer.place().x > PIECE_B.position.x, "%s: the wearer's goes over the void into B (%s)" % [mode, wearer.place()])
		check(plain.place().x <= EDGE_A.position.x, "%s: anyone else's stops at A's edge (%s)" % [mode, plain.place()])
		_world.free_all()
		_world = Fixture.new(root)
		_lay()


func test_shots_still_stop_at_the_void() -> void:
	_lay()
	var grid: RoomGrid = _world.projectiles.grid()
	check(not grid.line_clear(Vector2(-100.0, 0.0), Vector2(120.0, 0.0)), "a shot's way across the void meets a wall")
	check(grid.wall_hit(Vector2(-100.0, 0.0), Vector2(120.0, 0.0)) > 0.0, "where A's edge is")


func test_its_wearers_bolt_crosses_the_void_and_hits_a_foe_in_the_next_room() -> void:
	_lay_rooms_one_above_the_other()
	var wearer: Actor = _wizard([&"bolt"], ID, 0, Vector2(0.0, -120.0))
	check(_world.projectiles.crosses_void(wearer.id), "its spells cross the void (Combat told the manager)")
	var foe: Node2D = _foe(Vector2(0.0, 100.0))
	var seen: Dictionary = _watch(foe)
	_cast_out(wearer, 2.0)
	check(int(_landed_on(seen)[0]) > 0 and float(_landed_on(seen)[2]) > 0.0, "the bolt flew over the void into the next room and hit the foe: %s" % [_landed_on(seen)])


## The native hit pass (`ShotKernel`, F_VOID) gives the GDScript's bits: the same cast, both ways, lands
## the same and leaves its shots where the other does.
func test_the_native_hit_pass_crosses_the_void_as_the_gdscript() -> void:
	var outcomes: Array = []
	for native in [true, false]:
		_world.free_all()
		_world = Fixture.new(root)
		_world.projectiles.native = native
		_lay_rooms_one_above_the_other()
		var wearer: Actor = _wizard([&"bolt"], ID, 0, Vector2(0.0, -120.0))
		var foe: Node2D = _foe(Vector2(0.0, 100.0))
		var seen: Dictionary = _watch(foe)
		check(wearer.caster.cast(0), "it casts")
		var ends: Array = []
		for _i in 40:
			_world.run(1, false)
			for slot in _world.projectiles._cap:
				if _world.projectiles._alive[slot] != 0:
					ends.append(var_to_bytes(_world.projectiles._pos[slot]))
		outcomes.append([_landed_on(seen), ends])
	check_equal(outcomes[0], outcomes[1], "native and GDScript: the same flight over the void, the same hit")


func test_anyone_elses_bolt_stops_at_the_void() -> void:
	_lay_rooms_one_above_the_other()
	var plain: Actor = _wizard([&"bolt"], &"", 0, Vector2(0.0, -120.0))
	check(not _world.projectiles.crosses_void(plain.id), "a wizard without it: its spells do not cross")
	var foe: Node2D = _foe(Vector2(0.0, 100.0))
	var seen: Dictionary = _watch(foe)
	_cast_out(plain, 2.0)
	check(_untouched(seen), "its bolt ended at the void: %s" % [_landed_on(seen)])
	# A foe's shot (any caster no wearer is: an enemy's) the same.
	var wearer: Actor = _wizard([&"bolt"], ID, 1, Vector2(40.0, 100.0))
	var watched: Dictionary = _watch(wearer)
	# An actor id no wizard has: a foe's.
	var enemy: int = 40
	check(not _world.projectiles.crosses_void(enemy), "an enemy's spells do not cross")
	var slot: int = _world.projectiles.spawn(enemy, Vector2(40.0, -120.0), Vector2(0.0, 300.0), 2.0, 4.0, ManagerScript.PLAYER_LAYERS)
	check(slot >= 0 and (_world.projectiles._flags[slot] & ManagerScript.F_VOID) == 0, "its shot is no void crosser")
	_world.run(roundi(1.5 / Fixture.STEP), false)
	check_equal(int(_landed_on(watched)[0]), 0, "and ends at the void, short of the wearer")


func test_its_wearers_bolt_still_stops_at_a_rooms_wall() -> void:
	_lay_rooms_one_above_the_other()
	_world.projectiles.grid().add_wall(Rect2(-100.0, 56.0, 200.0, 8.0))
	var wearer: Actor = _wizard([&"bolt"], ID, 0, Vector2(0.0, -120.0))
	var foe: Node2D = _foe(Vector2(0.0, 100.0))
	var seen: Dictionary = _watch(foe)
	_cast_out(wearer, 2.0)
	check(_untouched(seen), "the room's own wall stops it: %s" % [_landed_on(seen)])


## The two pieces laid in the rig's grid as a biome lays them: A's slab edge as the void, the dark
## outside both, the pillar in B built.
func _lay() -> void:
	var grid: RoomGrid = _world.projectiles.grid()
	grid.add_wall(EDGE_A, false)
	grid.add_wall(PILLAR)
	grid.wall_outside([PIECE_A, PIECE_B] as Array[Rect2])


## `body` walks at `velocity` for a step (its move against the grid, `Actor.move`).
func _walk(body: Actor, velocity: Vector2) -> void:
	body.velocity = velocity
	body.move(STEP)


## Two rooms one above the other, the void between (y -40 to 40), for a cast down (the rig's aim).
func _lay_rooms_one_above_the_other() -> void:
	_world.projectiles.grid().wall_outside([Rect2(-100.0, -200.0, 200.0, 160.0), Rect2(-100.0, 40.0, 200.0, 160.0)] as Array[Rect2])
