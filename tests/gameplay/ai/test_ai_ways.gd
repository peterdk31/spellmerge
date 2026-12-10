extends "res://tests/support/suite.gd"
## Way-finding over the room grid (`AIWays`, gameplay/ai/README.md, "Ways"): an enemy finds its way
## round pits, holes and walls to its goal, where steering alone (`AISight.detour`) is pinned at a pit
## wider than its probe or in a pocket between pits. Test rooms of their own, not content: an island
## joined by one crossing in a moat wider than 80 px, and a pocket of pits open away from the wizard.
## A crypt mite (no staff: it walks all the way to touch) from every spawn reaches a wizard, never
## falling; a way is worked out the same each time it is asked, whatever was asked between.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const MiteData: EnemyBase = preload("res://content/enemies/crypt_mite/crypt_mite.tres")

## The test room: its size, then the island (ISLAND) in its moat (MOAT round it, 96 px wide), joined
## by one crossing 32 px wide on its left, half way down.
const ROOM: Vector2 = Vector2(960.0, 640.0)
const ISLAND: Rect2 = Rect2(352.0, 224.0, 256.0, 192.0)
const MOAT_WIDE: float = 96.0
const CROSSING: Rect2 = Rect2(256.0, 304.0, 96.0, 32.0)
## Spawns round the moat, the far side from the crossing among them.
const OUTSIDE: Array[Vector2] = [Vector2(64.0, 64.0), Vector2(896.0, 64.0), Vector2(896.0, 576.0), Vector2(64.0, 576.0), Vector2(896.0, 320.0), Vector2(480.0, 64.0), Vector2(480.0, 592.0), Vector2(160.0, 320.0)]
## Wizards on the island.
const ON_ISLAND: Array[Vector2] = [Vector2(540.0, 320.0), Vector2(480.0, 256.0), Vector2(400.0, 392.0)]
## The pocket: pits on three sides of the mite, open at the top, the wizard below.
const POCKET_HOLES: Array[Rect2] = [Rect2(300.0, 160.0, 96.0, 336.0), Rect2(504.0, 160.0, 96.0, 336.0), Rect2(396.0, 400.0, 108.0, 96.0)]
const IN_POCKET: Vector2 = Vector2(450.0, 300.0)
const BELOW_POCKET: Vector2 = Vector2(450.0, 580.0)
## Within its reach: a touch, the brain's least close reach and a body's width (as test_ai_pit_rooms).
const REACH: float = 24.0 + 16.0
## A chase has this many times its straight walk's time (the way round the moat from its far side is over three times as long), and at least SECONDS.
const WAY_ROUND: float = 4.0
const SECONDS: float = 10.0

var fx: Fixture


func after_each() -> void:
	if fx != null:
		fx.free_all()
		fx = null


## The moat's four sides, the left one cut by the crossing.
static func moat() -> Array[Rect2]:
	var outer: Rect2 = ISLAND.grow(MOAT_WIDE)
	return [
		Rect2(outer.position, Vector2(outer.size.x, MOAT_WIDE)),
		Rect2(Vector2(outer.position.x, ISLAND.end.y), Vector2(outer.size.x, MOAT_WIDE)),
		Rect2(Vector2(outer.position.x, ISLAND.position.y), Vector2(MOAT_WIDE, CROSSING.position.y - ISLAND.position.y)),
		Rect2(Vector2(outer.position.x, CROSSING.end.y), Vector2(MOAT_WIDE, ISLAND.end.y - CROSSING.end.y)),
		Rect2(Vector2(ISLAND.end.x, ISLAND.position.y), Vector2(MOAT_WIDE, ISLAND.size.y)),
	] as Array[Rect2]


## A world of the test room with `holes`, its outside the void.
func _world(holes: Array[Rect2]) -> void:
	if fx != null:
		fx.free_all()
	fx = Fixture.new(root)
	var mgr: Fixture.ProjectileManagerScript = fx.projectiles
	mgr.set_bounds(Rect2(Vector2(-64.0, -64.0), ROOM + Vector2(128.0, 128.0)))
	mgr.set_walls([] as Array[Rect2])
	mgr.set_holes(holes)
	mgr.set_holes_outside(Rect2(Vector2.ZERO, ROOM))


func test_the_moat_is_wider_than_steering_crosses() -> void:
	_world(moat())
	var mgr: Fixture.ProjectileManagerScript = fx.projectiles
	check(MOAT_WIDE > 80.0, "the moat is wider than 80 px")
	# The far side: steering's probes see no way, the crossing is out of their reach.
	var from := Vector2(800.0, 320.0)
	var goal := Vector2(540.0, 320.0)
	check(not AISight.walk_clear(mgr, from, goal), "the walk straight at the island is not clear")
	var way: Vector2 = AIWays.toward(mgr, from, goal, 7.0)
	check(way != Vector2.INF, "a way is found round the moat")
	check(AIWays.walk_line(mgr, from, way, 7.0), "its point is walked to in a line: %s" % way)
	check(not mgr.grid().touches_hole(way, 7.0), "and stands on the ground: %s" % way)


func test_a_way_is_the_same_each_time_it_is_asked() -> void:
	_world(moat())
	var mgr: Fixture.ProjectileManagerScript = fx.projectiles
	var first: Vector2 = AIWays.toward(mgr, Vector2(896.0, 320.0), Vector2(540.0, 320.0), 7.0)
	var looked: int = AIWays.looked
	AIWays.toward(mgr, Vector2(64.0, 64.0), Vector2(480.0, 256.0), 7.0)
	AIWays.toward(mgr, Vector2(480.0, 592.0), Vector2(896.0, 64.0), 5.0)
	check_equal(AIWays.toward(mgr, Vector2(896.0, 320.0), Vector2(540.0, 320.0), 7.0), first, "the same way, whatever was asked between")
	check_equal(AIWays.looked, looked, "looking at the same cells")


func test_no_way_to_an_island_with_no_crossing() -> void:
	var shut: Array[Rect2] = moat()
	shut.append(CROSSING)
	_world(shut)
	check_equal(AIWays.toward(fx.projectiles, Vector2(896.0, 320.0), Vector2(540.0, 320.0), 7.0), Vector2.INF, "no way: the caller steers as before")
	check(AIWays.looked <= AIWays.MOST_CELLS, "within its most cells (%d)" % AIWays.looked)


func test_no_way_asked_where_the_walk_is_clear() -> void:
	_world(moat())
	check_equal(AIWays.toward(fx.projectiles, Vector2(64.0, 64.0), Vector2(70.0, 64.0), 7.0), Vector2.INF, "the goal's own cell: no way")


func test_a_mite_from_every_spawn_reaches_a_wizard_on_the_island() -> void:
	var missed := PackedStringArray()
	for wizard_at: Vector2 in ON_ISLAND:
		for mite_at: Vector2 in OUTSIDE:
			var miss: String = _chase(moat(), mite_at, wizard_at)
			if miss != "":
				missed.append(miss)
	check(missed.is_empty(), "every mite crosses to the island; not: %s" % "; ".join(missed))


func test_a_mite_on_the_island_reaches_a_wizard_round_the_moat() -> void:
	var missed := PackedStringArray()
	for wizard_at: Vector2 in OUTSIDE:
		var miss: String = _chase(moat(), ON_ISLAND[0], wizard_at)
		if miss != "":
			missed.append(miss)
	check(missed.is_empty(), "the mite leaves the island by its crossing; not: %s" % "; ".join(missed))


func test_a_mite_walks_out_of_a_pocket_between_pits() -> void:
	var holes: Array[Rect2] = POCKET_HOLES.duplicate()
	var miss: String = _chase(holes, IN_POCKET, BELOW_POCKET)
	check_equal(miss, "", "it walks out of the pocket's open side and round")


## A crypt mite at `mite_at` chasing a wizard standing still at `wizard_at` in the test room with
## `holes`: empty when it came within its reach and never fell, else what went wrong.
func _chase(holes: Array[Rect2], mite_at: Vector2, wizard_at: Vector2) -> String:
	_world(holes)
	var wizard: Actor = fx.players[0]
	wizard.set_local_place(wizard_at)
	var mite: Actor = MiteData.scene.instantiate() as Actor
	Fixture.ai(mite).profile = MiteData.profile
	mite.data = MiteData
	mite.position = mite_at
	fx.wire(mite)
	root.add_child(mite)
	mite.ticking = false
	fx.enemies.append(mite)
	var closest: float = INF
	var seconds: float = maxf(SECONDS, WAY_ROUND * mite_at.distance_to(wizard_at) / MiteData.move_speed)
	for i in int(seconds / Fixture.STEP):
		mite.tick_step(Fixture.STEP)
		fx.combat.step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)
		fx.board.step(Fixture.STEP)
		if mite.is_falling():
			return "%s to %s fell at %s" % [mite_at, wizard_at, mite.global_position]
		closest = minf(closest, mite.global_position.distance_to(wizard.global_position))
		if closest <= REACH:
			return ""
	return "%s to %s held at %s after %.0f s (%.0f px off)" % [mite_at, wizard_at, mite.global_position, seconds, closest]


func test_no_way_is_not_looked_for_again_at_every_decision() -> void:
	# The crossing shut: the island is walled off, and a mite across the moat must not search the room
	# at each decision (`AIBrain.WAY_RETRY`).
	var shut: Array[Rect2] = moat()
	shut.append(CROSSING)
	_world(shut)
	fx.players[0].set_local_place(ON_ISLAND[0])
	var mite: Actor = MiteData.scene.instantiate() as Actor
	Fixture.ai(mite).profile = MiteData.profile
	mite.data = MiteData
	mite.position = Vector2(896.0, 320.0)
	fx.wire(mite)
	root.add_child(mite)
	mite.ticking = false
	fx.enemies.append(mite)
	var before: int = AIWays.asks
	var seconds: float = 4.0
	for i in int(seconds / Fixture.STEP):
		mite.tick_step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)
		fx.board.step(Fixture.STEP)
		check(not mite.is_falling(), "it never falls (tick %d)" % i)
	var asked: int = AIWays.asks - before
	# A decision comes every 0.4 s or so (the swarmer's reaction): looking at each would be 10 or more.
	check(asked >= 1 and asked <= 5, "it looked for a way about once a second at most (%d in %.0f s)" % [asked, seconds])
