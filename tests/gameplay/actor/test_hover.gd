extends "res://tests/support/suite.gd"
## A body that hovers (`Mover.is_held_up`), here a small enemy made here with the relic that hovers for
## good (`RelicBase.hovers`): whatever moves it goes over the ground of props and over pits, never over a
## wall or the void; the AI's ways and walking checks go over both with it while a prop still stops its
## line of fire; and an enemy that does not hover walks as it always has. A hover for a while, its end
## and both on one body: test_hover_ends.gd.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ROOM := Rect2(0.0, 0.0, 640.0, 400.0)
const START := Vector2(100.0, 200.0)
## A row of tombstone-like boxes of ground across the way right, and what lies past it.
const STONES := Rect2(180.0, 120.0, 24.0, 160.0)
const BLOCK := Rect2(320.0, 0.0, 32.0, 400.0)
const RADIUS: float = 6.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)
	fx.projectiles.set_bounds(ROOM)
	fx.projectiles.grid().set_footprint(200, STONES.get_center(), STONES.size, 0.0)


func after_each() -> void:
	WallSlide.use_native(true)
	AIWays.use_native(true)
	fx.free_all()


## The small enemy: the imp's body, no staff, wearing the relic or not.
func _enemy(hovers: bool, at: Vector2 = START) -> Actor:
	var data: EnemyBase = Fixture.ImpData.duplicate() as EnemyBase
	data.id = &"test_hoverer"
	data.staffs = [] as Array[StaffCards]
	data.relics = Array([&"trailing_hem"] if hovers else [], TYPE_STRING_NAME, &"", null)
	var body: Actor = fx.imp(at, data)
	body.drive(null)
	return body


## `ticks` of the body's move at `velocity`, all of it crossing (a push) or none (a walk).
func _go(body: Actor, velocity: Vector2, pushed: bool, ticks: int = 60) -> void:
	for i in ticks:
		body.velocity = velocity
		body.mover.crossing = velocity if pushed else Vector2.ZERO
		body.move(1.0 / 60.0)


func test_it_passes_over_props_walking_and_pushed() -> void:
	for native: bool in [false, true]:
		WallSlide.use_native(native)
		for pushed: bool in [false, true]:
			var floating: Actor = _enemy(true)
			var walking: Actor = _enemy(false)
			_go(floating, Vector2(150.0, 0.0), pushed)
			_go(walking, Vector2(150.0, 0.0), pushed)
			check(absf(floating.place().x - 250.0) < 0.1 and absf(floating.place().y - START.y) < 0.01, "it goes straight over them (pushed %s, native %s): %s" % [pushed, native, floating.place()])
			check(walking.place().x <= STONES.position.x, "a body that does not hover stops at them (pushed %s): %s" % [pushed, walking.place()])


func test_it_knows_when_it_is_over_a_prop() -> void:
	var body: Actor = _enemy(true)
	_go(body, Vector2(60.0, 0.0), false, 1)
	check(not body.mover.over_props, "clear floor")
	body.set_place(STONES.get_center())
	_go(body, Vector2.ZERO, false, 1)
	check(body.mover.over_props, "over the stones")
	check(body.place().is_equal_approx(STONES.get_center()), "and nothing pushes it out: %s" % body.place())


func test_a_glide_that_ends_over_a_prop_ends_there() -> void:
	for hovers: bool in [true, false]:
		var body: Actor = _enemy(hovers, STONES.get_center())
		body.mover.glide_to(STONES.get_center(), 100.0)
		body.mover.glide_off()
		check_equal(body.mover.gliding, not hovers, "hovering %s: it is its own at once only when it hovers" % hovers)


func test_a_wall_stops_it() -> void:
	fx.projectiles.set_walls([BLOCK] as Array[Rect2])
	for native: bool in [false, true]:
		WallSlide.use_native(native)
		for pushed: bool in [false, true]:
			var body: Actor = _enemy(true)
			_go(body, Vector2(300.0, 0.0), pushed, 90)
			check(absf(body.place().x - (BLOCK.position.x - body.wall_radius())) < 0.1, "at the wall (pushed %s, native %s): %s" % [pushed, native, body.place()])


func test_it_crosses_a_pit_walked_or_pushed_and_never_falls() -> void:
	fx.projectiles.set_holes([BLOCK] as Array[Rect2])
	for native: bool in [false, true]:
		WallSlide.use_native(native)
		for pushed: bool in [false, true]:
			var body: Actor = _enemy(true)
			_go(body, Vector2(300.0, 0.0), pushed, 47)
			check(fx.projectiles.is_hole(body.place()), "over the pit (pushed %s, native %s): %s" % [pushed, native, body.place()])
			_go(body, Vector2.ZERO, pushed, 30)
			check(not body.is_falling() and fx.projectiles.is_hole(body.place()), "it stays there and does not fall")
			_go(body, Vector2(300.0, 0.0), pushed, 40)
			check(body.place().x > BLOCK.end.x + 60.0 and not body.is_falling(), "and across it: %s" % body.place())


func test_the_void_stops_it() -> void:
	fx.projectiles.set_bounds(ROOM.grow(64.0))
	fx.projectiles.set_holes([BLOCK] as Array[Rect2])
	fx.projectiles.set_holes_outside(ROOM)
	for pushed: bool in [false, true]:
		var body: Actor = _enemy(true)
		_go(body, Vector2(-300.0, 0.0), pushed, 60)
		check(body.place().x >= ROOM.position.x + body.wall_radius() - 0.1, "it stays in the room (pushed %s): %s" % [pushed, body.place()])


func test_a_jump_of_its_own_lands_on_a_prop() -> void:
	var goal: Vector2 = STONES.get_center()
	check(_enemy(true).mover.jump_goal(START, goal).is_equal_approx(goal), "it lands over the stones")
	check(_enemy(false).mover.jump_goal(START, goal).x < STONES.position.x, "another backs off them")
	fx.projectiles.set_holes([Rect2(goal - Vector2(40.0, 40.0), Vector2(80.0, 80.0))] as Array[Rect2])
	check(_enemy(true).mover.jump_goal(START, goal).is_equal_approx(goal), "and over a pit")


func test_the_walking_checks_go_over_props_and_the_line_of_fire_does_not() -> void:
	var mgr: Fixture.ProjectileManagerScript = fx.projectiles
	var far := Vector2(280.0, 200.0)
	check(not AISight.walk_clear(mgr, START, far) and AISight.walk_clear(mgr, START, far, true), "a walk")
	check(not AISight.feet_clear(mgr, START, far) and AISight.feet_clear(mgr, START, far, true), "its feet")
	check(not AISight.stand_clear(mgr, STONES.get_center(), RADIUS) and AISight.stand_clear(mgr, STONES.get_center(), RADIUS, true), "a stand")
	check(AISight.run_along(mgr, START, Vector2.RIGHT, 200.0, RADIUS) < 80.0 and AISight.run_along(mgr, START, Vector2.RIGHT, 200.0, RADIUS, true) == 200.0, "a run")
	check(not AISight.shot_clear(mgr, START, far), "a shot still stops at them")
	mgr.set_holes([BLOCK] as Array[Rect2])
	var past := Vector2(400.0, 200.0)
	check(not AISight.walk_clear(mgr, STONES.end + Vector2(20.0, 0.0), past) and AISight.walk_clear(mgr, START, past, true), "a walk over a pit")
	check_equal(AISight.run_along(mgr, START, Vector2.RIGHT, 400.0, RADIUS, true), 400.0, "and a run")
	mgr.set_bounds(ROOM.grow(64.0))
	mgr.set_holes([BLOCK] as Array[Rect2])
	mgr.set_holes_outside(ROOM)
	check(AISight.walk_clear(mgr, START, past, true), "over the pit still")
	check(not AISight.walk_clear(mgr, START, START - Vector2(140.0, 0.0), true), "never over the void")
	check(AISight.run_along(mgr, START, Vector2.LEFT, 400.0, RADIUS, true) <= START.x, "nor a run")


func test_its_way_goes_over_props_and_round_walls() -> void:
	var mgr: Fixture.ProjectileManagerScript = fx.projectiles
	# A wall round which the short way lies over the stones' row, laid on to both walls of the room.
	mgr.grid().set_footprint(200, Vector2(192.0, 200.0), Vector2(24.0, 400.0), 0.0)
	mgr.set_walls([Rect2(150.0, 100.0, 16.0, 200.0)] as Array[Rect2])
	var goal := Vector2(300.0, 200.0)
	for native: bool in [false, true]:
		AIWays.use_native(native)
		check_equal(AIWays.toward(mgr, START, goal, RADIUS), Vector2.INF, "no way for a body on foot (native %s)" % native)
		var at: Vector2 = START
		for leg in 12:
			if at.distance_to(goal) < 12.0:
				break
			var via: Vector2 = AIWays.toward(mgr, at, goal, RADIUS, PackedInt32Array(), 0, 0.0, Vector2.ZERO, true)
			if via == Vector2.INF:
				break
			check(AIWays.walk_line(mgr, at, via, RADIUS, true), "each leg is clear")
			at = via
		check(at.distance_to(goal) < 12.0, "a hovering body gets there (native %s): %s" % [native, at])


func test_its_way_goes_over_a_pit() -> void:
	var mgr: Fixture.ProjectileManagerScript = fx.projectiles
	mgr.set_bounds(ROOM.grow(64.0))
	mgr.set_holes([BLOCK] as Array[Rect2])
	mgr.set_holes_outside(ROOM)
	mgr.set_walls([Rect2(300.0, 100.0, 16.0, 200.0)] as Array[Rect2])
	mgr.set_holes([BLOCK] as Array[Rect2])
	mgr.set_holes_outside(ROOM)
	var from := Vector2(260.0, 200.0)
	var goal := Vector2(460.0, 200.0)
	for native: bool in [false, true]:
		AIWays.use_native(native)
		check_equal(AIWays.toward(mgr, from, goal, RADIUS), Vector2.INF, "none on foot (native %s)" % native)
		var at: Vector2 = from
		for leg in 12:
			var via: Vector2 = AIWays.toward(mgr, at, goal, RADIUS, PackedInt32Array(), 0, 0.0, Vector2.ZERO, true) if at.distance_to(goal) >= 12.0 else Vector2.INF
			if via == Vector2.INF:
				break
			check(ROOM.has_point(via) and AIWays.walk_line(mgr, at, via, RADIUS, true), "each leg is clear, in the room: %s" % via)
			at = via
		check(at.distance_to(goal) < 12.0, "round the wall and over the pit (native %s): %s" % [native, at])


func test_its_ai_walks_straight_over_them_to_its_target() -> void:
	fx.players[0].set_local_place(Vector2(340.0, 200.0))
	var data: EnemyBase = Fixture.ImpData.duplicate() as EnemyBase
	data.staffs = [] as Array[StaffCards]
	data.relics = [&"trailing_hem"] as Array[StringName]
	data.profile = Fixture.exact()
	var body: Actor = fx.imp(START, data)
	var strayed: float = 0.0
	for i in 60:
		body.tick_step(Fixture.STEP)
		fx.combat.step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)
		strayed = maxf(strayed, absf(body.place().y - START.y))
	check(body.place().x > STONES.end.x, "it is past the stones: %s" % body.place())
	check(strayed < 4.0, "in a line: %s" % strayed)


func test_its_ai_crosses_a_pit_to_its_target() -> void:
	fx.projectiles.set_holes([Rect2(240.0, 0.0, 64.0, 400.0)] as Array[Rect2])
	fx.players[0].set_local_place(Vector2(400.0, 200.0))
	for hovers: bool in [true, false]:
		var body: Actor = _enemy(hovers, Vector2(215.0, 200.0))
		body.drive(body.home_controller)
		for i in 90:
			body.tick_step(Fixture.STEP)
			fx.combat.step(Fixture.STEP)
			fx.projectiles.step(Fixture.STEP)
		check_equal(body.place().x > 304.0, hovers, "hovering %s: %s" % [hovers, body.place()])
		check(not body.is_falling(), "neither falls")


func test_only_one_that_wears_it_hovers() -> void:
	check(not _enemy(false).hovers() and _enemy(true).hovers(), "the body by its data's relics")
	check(not fx.players[0].hovers(), "a wizard does not")
