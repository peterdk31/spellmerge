extends "res://tests/support/suite.gd"
## What holds a body up as it hovers, and what happens when nothing does any more (`Mover.hover_for`,
## `RelicBase.hovers`; the owner, 2026-12-22: "No safe endings. It's on you, if you fall down"): over a pit
## it falls as anyone does, at a fall's cost; over a prop it comes down off it by the nearest edge, a pit
## or not. The same for a wizard and an enemy.

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ROOM := Rect2(0.0, 0.0, 640.0, 400.0)
const START := Vector2(100.0, 200.0)
## Props' ground, a pit and a wall across the way right.
const STONES := Rect2(160.0, 120.0, 24.0, 160.0)
const PIT := Rect2(220.0, 0.0, 96.0, 400.0)
const WALL := Rect2(400.0, 0.0, 32.0, 400.0)
const STEP: float = 1.0 / 60.0
const NEVER: float = 1000.0
const HEM: StringName = &"trailing_hem"

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)
	_world.projectiles.set_bounds(ROOM)
	_world.projectiles.set_walls([WALL] as Array[Rect2])
	_world.projectiles.set_holes([PIT] as Array[Rect2])
	_grid().set_footprint(200, STONES.get_center(), STONES.size, 0.0)


func after_each() -> void:
	WallSlide.use_native(true)
	_world.free_all()


func _grid() -> RoomGrid:
	return _world.projectiles.grid()


func _wizard(at: Vector2 = START, seat: int = 0) -> Actor:
	var body: Actor = _world.wizard(seat, at)
	_tick(body)
	return body


## `count` steps of `body` as the game steps it; the farthest it went in one, in pixels.
func _tick(body: Actor, count: int = 1) -> float:
	var most: float = 0.0
	for i in count:
		var from: Vector2 = body.place()
		_world.frames.tick(STEP)
		body.tick_step(STEP)
		_world.projectiles.step(STEP)
		_world.combat.step(STEP)
		most = maxf(most, from.distance_to(body.place()))
	return most


func _wear(body: Actor) -> void:
	check(body.inventory.add(ItemStack.of(ItemKinds.RELIC, HEM, 1)), "it takes the relic")


func _take_off(body: Actor) -> void:
	check_equal(body.inventory.take_off_relic(body.inventory.relic_slot_of(HEM)), Inventory.Refusal.NONE, "it takes the relic off")


func test_for_a_while_it_goes_over_props_and_pits_and_stops_at_a_wall() -> void:
	for native: bool in [false, true]:
		WallSlide.use_native(native)
		var body: Actor = _wizard()
		body.mover.hover_for(NEVER)
		_world.hold(0, &"move_right")
		var over_stones: bool = false
		var over_pit: bool = false
		for i in 400:
			_tick(body)
			over_stones = over_stones or body.mover.over_props
			over_pit = over_pit or _grid().is_hole(body.place())
			if body.is_falling() or body.is_out_of_reach():
				check(false, "it neither falls nor leaves anyone's reach")
				break
		_world.release(0, &"move_right")
		check(over_stones and over_pit, "over the stones and over the pit (native %s)" % native)
		check(absf(body.place().x - (WALL.position.x - body.wall_radius())) < 0.1, "at the wall (native %s): %s" % [native, body.place()])
		_world.wizards.erase(body)
		body.free()


func test_on_its_feet_the_same_walk_stops_at_the_stones() -> void:
	var body: Actor = _wizard()
	_world.hold(0, &"move_right")
	_tick(body, 200)
	check(body.place().x < STONES.position.x, "held up: %s" % body.place())


func test_the_void_stops_it() -> void:
	_world.projectiles.set_bounds(ROOM.grow(64.0))
	_world.projectiles.set_holes([PIT] as Array[Rect2])
	_world.projectiles.set_holes_outside(ROOM)
	var body: Actor = _wizard()
	body.mover.hover_for(NEVER)
	_world.hold(0, &"move_left")
	_tick(body, 200)
	check(body.place().x >= ROOM.position.x + body.wall_radius() - 0.1 and body.place().x < START.x, "it stays in the room: %s" % body.place())


func test_it_is_hit_as_on_its_feet() -> void:
	var body: Actor = _wizard()
	body.mover.hover_for(NEVER)
	_tick(body, 5)
	check(not body.is_airborne() and _world.combat.hit(-1, body, 3.0), "it is hit")


func test_its_time_is_its_seconds_and_a_second_use_never_cuts_it() -> void:
	var body: Actor = _wizard()
	body.mover.hover_for(1.0)
	_tick(body, 58)
	check(body.hovers(), "just short of a second it hovers")
	_tick(body, 3)
	check(not body.hovers(), "past it, it does not")
	body.mover.hover_for(2.0)
	body.mover.hover_for(0.5)
	check_equal(body.mover.hover_left, 2.0, "the longer of the two")


## No safe endings: it falls where it is, and pays for it as for any fall.
func test_its_time_over_above_a_pit_it_falls_at_a_falls_cost() -> void:
	var body: Actor = _wizard()
	var ground: Vector2 = body.place()
	body.mover.hover_for(1.0)
	body.set_place(PIT.get_center())
	var health: float = body.health.health
	_tick(body, 58)
	check(not body.is_falling() and body.place() == PIT.get_center(), "it hovers to its last moment")
	_tick(body, 4)
	check(body.is_falling() and body.place() == PIT.get_center(), "then it falls right there: %s" % body.place())
	_tick(body, 60)
	check(not body.is_falling() and body.place().is_equal_approx(ground), "back on its last ground: %s" % body.place())
	check(body.health.health < health, "and it cost it: %s of %s" % [body.health.health, health])


## Its last ground is the last it hovered over, not only the last it stood on.
func test_it_comes_back_on_the_last_ground_it_hovered_over() -> void:
	var body: Actor = _wizard()
	body.mover.hover_for(1.0)
	body.set_place(Vector2(360.0, 200.0))
	_tick(body, 30)
	body.set_place(Vector2(290.0, 200.0))
	_tick(body, 100)
	check(body.place().distance_to(Vector2(360.0, 200.0)) < 1.0, "on the far side: %s" % body.place())


func test_its_relic_taken_off_above_a_pit_it_falls() -> void:
	var body: Actor = _wizard()
	_wear(body)
	body.set_place(PIT.get_center())
	_tick(body, 300)
	check(body.hovers() and not body.is_falling() and body.place() == PIT.get_center(), "worn, it hovers for good")
	_take_off(body)
	_tick(body, 2)
	check(body.is_falling(), "off, it falls")


## Whoever holds it up: a hover for a while running out, or a relic taken off, ends nothing the other holds.
func test_what_holds_it_up_ends_only_its_own() -> void:
	var body: Actor = _wizard()
	_wear(body)
	body.set_place(PIT.get_center())
	body.mover.hover_for(1.0)
	_tick(body, 90)
	check(body.hovers() and not body.is_falling(), "its seconds over, the relic holds it")
	check(body.seen.hover_left() == INF, "and no end is shown")
	body.mover.hover_for(1.0)
	_take_off(body)
	_tick(body, 40)
	check(body.hovers() and not body.is_falling(), "the relic off, its seconds hold it")
	check(body.seen.hover_left() < 1.0, "and its end is shown")
	_tick(body, 30)
	check(body.is_falling(), "neither: it falls")


func test_a_daze_or_a_freeze_ends_no_hover() -> void:
	for what: StringName in [&"freeze", &"daze"]:
		var fx := AIFixture.new(root)
		var foe: Actor = _foe(fx)
		if what == &"freeze":
			for i in 20:
				fx.combat.apply_status(1, foe, &"chill", 5.0, 30.0)
		else:
			fx.combat.hit(-1, foe, fx.combat.stagger.whole_of(foe.id))
		foe.tick_step(STEP)
		check(foe.is_held(), "%s holds it" % what)
		for i in 40:
			foe.tick_step(STEP)
		check(foe.hovers() and not foe.is_falling() and fx.projectiles.is_hole(foe.place()), "%s: it hovers on" % what)
		fx.free_all()


## Nobody stands or falls in a prop: it comes down by the nearest edge, smoothly, with no jump.
func test_its_time_over_above_a_prop_it_comes_down_by_the_nearest_edge() -> void:
	for at: Vector2 in [Vector2(166.0, 200.0), Vector2(180.0, 200.0), Vector2(172.0, 276.0)]:
		var body: Actor = _wizard()
		body.mover.hover_for(1.0)
		body.set_place(at)
		var health: float = body.health.health
		_tick(body, 58)
		check(body.place() == at, "it hovers over it")
		var far: float = _tick(body, 40)
		check(far <= Mover.SETTLE_SPEED * STEP + 0.01, "no jump from %s: %s a step" % [at, far])
		check(not body.mover.settling and not _grid().over_ground(body.place(), body.wall_radius()), "off it: %s" % body.place())
		check(body.place().distance_to(at) < 32.0, "by the nearest edge: %s from %s" % [body.place(), at])
		check_equal(body.health.health, health, "and it cost nothing")
		_world.wizards.erase(body)
		body.free()


## The nearest edge is over a pit: it gets no other help.
func test_a_prop_beside_a_pit_lets_it_down_into_it() -> void:
	_grid().set_footprint(201, Vector2(204.0, 200.0), Vector2(32.0, 120.0), 0.0)
	var body: Actor = _wizard()
	body.mover.hover_for(0.5)
	body.set_place(Vector2(216.0, 200.0))
	_tick(body, 45)
	check(body.is_falling(), "it falls: %s" % body.place())


## An edge past a wall is none.
func test_it_never_comes_down_past_a_wall() -> void:
	_world.projectiles.set_walls([Rect2(STONES.end.x - 4.0, 0.0, 12.0, 400.0)] as Array[Rect2])
	var body: Actor = _wizard()
	body.mover.hover_for(0.5)
	body.set_place(Vector2(STONES.end.x - 4.0 - body.wall_radius() - 1.0, 200.0))
	_tick(body, 90)
	check(body.place().x < STONES.position.x and not body.mover.settling, "on the side it came from: %s" % body.place())


func test_held_up_again_on_its_way_down_it_hovers_on() -> void:
	var body: Actor = _wizard()
	body.mover.hover_for(0.5)
	body.set_place(STONES.get_center())
	_tick(body, 33)
	check(body.mover.settling, "on its way down")
	body.mover.hover_for(1.0)
	var at: Vector2 = body.place()
	_tick(body, 10)
	check(body.hovers() and not body.mover.settling and body.place() == at, "it hovers where it is")


func test_downed_it_hovers_no_more() -> void:
	var body: Actor = _wizard()
	_wear(body)
	body.set_place(PIT.get_center())
	_tick(body, 5)
	body.set_down(true)
	_tick(body, 2)
	check(body.is_falling(), "downed over a pit it falls")
	_tick(body, 60)
	check(body.is_downed() and body.place().is_equal_approx(START), "and lies on its last ground, in its friends' reach: %s" % body.place())


func test_a_dash_and_a_jump_across_its_end_land_as_ever() -> void:
	for mode: StringName in [&"dash", &"leap"]:
		var body: Actor = _wizard(Vector2(205.0, 200.0))
		body.mover.hover_for(1.0)
		_tick(body, 50)
		_world.bus.caster_move_requested.emit(body.caster_number(), mode, Vector2(140.0, 0.0), 0.5, SpellTag.make(body.caster_number(), 0, 0, 0))
		_tick(body, 1)
		check(body.mover.is_moving(), "its %s goes" % mode)
		_tick(body, 90)
		check(body.place().x > PIT.end.x and not body.is_falling(), "%s: it came across: %s" % [mode, body.place()])
		_world.wizards.erase(body)
		body.free()


## A jump begun in a hover that is over before it lands on a prop: it comes down off it like any other.
func test_a_jump_that_lands_on_a_prop_after_its_end_comes_off_it() -> void:
	var body: Actor = _wizard(Vector2(STONES.position.x - 40.0, STONES.get_center().y))
	body.mover.hover_for(0.6)
	_tick(body, 20)
	_world.bus.caster_move_requested.emit(body.caster_number(), &"leap", Vector2(52.0, 0.0), 0.5, SpellTag.make(body.caster_number(), 0, 0, 0))
	_tick(body, 2)
	check(body.mover.is_airborne() and body.hovers(), "it jumps while it hovers")
	var landed: bool = false
	var most: float = 0.0
	for i in 90:
		var step: float = _tick(body)
		if not body.mover.is_airborne() and not landed:
			landed = true
			check(not body.hovers() and _grid().over_ground(body.place(), body.wall_radius()), "it lands on the stones, its hover over: %s" % body.place())
			check(body.mover.settling, "it comes down off them from its first step")
		if landed:
			most = maxf(most, step)
	check(landed and most <= Mover.SETTLE_SPEED * STEP + 0.1, "it glides off, never jumps: %s" % most)
	check(not _grid().over_ground(body.place(), body.wall_radius()) and not body.mover.settling, "clear of them: %s" % body.place())


func test_placed_anew_a_hover_for_a_while_is_over() -> void:
	var body: Actor = _wizard()
	body.mover.hover_for(NEVER)
	_wear(body)
	_tick(body, 40)
	body.placed()
	check_equal(body.mover.hover_age, 0.0, "the next rises from the floor")
	check(body.mover.hover_left == 0.0 and body.hovers(), "what it wears still holds it")


## An enemy that hovers over the pit by a relic its data wears, hard to kill and with a boss's meter.
func _foe(fx: AIFixture) -> Actor:
	var data: EnemyBase = AIFixture.ImpData.duplicate() as EnemyBase
	data.relics = [HEM] as Array[StringName]
	data.stagger = &"boss"
	data.max_health = 5000.0
	fx.projectiles.set_bounds(ROOM)
	fx.projectiles.set_holes([PIT] as Array[Rect2])
	var foe: Actor = fx.imp(PIT.get_center(), data)
	foe.drive(null)
	return foe


## An enemy's hover is the same one: worn it crosses, taken off it falls.
func test_an_enemys_ends_the_same() -> void:
	var fx := AIFixture.new(root)
	var foe: Actor = _foe(fx)
	for i in 30:
		foe.tick_step(STEP)
	check(foe.hovers() and not foe.is_falling(), "it hovers over the pit")
	check_equal(foe.inventory.take_off_relic(0), Inventory.Refusal.NONE, "its relic off")
	foe.tick_step(STEP)
	check(foe.is_falling(), "it falls")
	fx.free_all()
