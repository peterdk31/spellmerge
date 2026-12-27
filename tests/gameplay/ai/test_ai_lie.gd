extends "res://tests/support/suite.gd"
## Lying in wait (`AIProfile.wakes_within`; docs/milestones/castle-gardens.md, the Topiary): still till a foe
## is near, it is hurt, or its team is gone; then it stands up, and stays up. Till then nothing aims at it.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const WAKES: float = 80.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)
	fx.players[0].set_local_place(Vector2(200.0, 0.0))


func after_each() -> void:
	fx.free_all()


func _lying(at: Vector2) -> Actor:
	var body: Actor = fx.staffed_enemy([["bolt"]], at)
	var profile := Fixture.exact().duplicate() as AIProfile
	profile.wakes_within = WAKES
	Fixture.ai(body).profile = profile
	Fixture.ai(body).started(body)
	return body


func test_it_lies_till_a_foe_is_near_then_stands_up() -> void:
	var body: Actor = _lying(Vector2.ZERO)
	fx.staffed_enemy([["bolt"]], Vector2(0.0, 300.0))
	var mind: AIController = Fixture.ai(body)
	fx.run_all(80)
	check(mind.is_lying(), "it lies")
	check_equal(body.position, Vector2.ZERO, "where it was")
	fx.players[0].set_local_place(Vector2(WAKES - 10.0, 0.0))
	fx.run_all(8)
	check(not mind.is_lying(), "someone is near")
	check(mind.is_transitioning(), "it stands up first")
	fx.players[0].set_local_place(Vector2(400.0, 0.0))
	fx.run_all(40)
	check(not mind.is_lying() and mind.target != null, "and does not lie down again")


func test_a_hit_wakes_it() -> void:
	var body: Actor = _lying(Vector2.ZERO)
	fx.staffed_enemy([["bolt"]], Vector2(0.0, 300.0))
	fx.run_all(8)
	body.damaged.emit(fx.players[0].id, 1.0, &"")
	fx.run_all(2)
	check(not Fixture.ai(body).is_lying(), "hurt")


func test_the_last_of_its_team_gets_up() -> void:
	var body: Actor = _lying(Vector2.ZERO)
	fx.run_all(roundi(AIBrain.LIE_ALONE / Fixture.STEP) + 12)
	check(not Fixture.ai(body).is_lying(), "nobody has to look for it")


## An elite's own souls stand by it as it lies: a lone wizard far off waited for ever for the room to end.
func test_the_last_of_its_team_gets_up_though_its_souls_stand_by() -> void:
	var body: Actor = _lying(Vector2.ZERO)
	var mate: Actor = fx.staffed_enemy([["bolt"]], Vector2(0.0, 300.0))
	fx.run_all(roundi(AIBrain.LIE_ALONE / Fixture.STEP) + 12)
	check(Fixture.ai(body).is_lying(), "a teammate is up")
	mate.belongs_to = body.id
	fx.run_all(12)
	check(not Fixture.ai(body).is_lying(), "what belongs to it is none")


func test_once_another_drove_it_it_lies_down_no_more() -> void:
	var body: Actor = _lying(Vector2.ZERO)
	fx.staffed_enemy([["bolt"]], Vector2(0.0, 300.0))
	fx.run_all(8)
	var mind: AIController = Fixture.ai(body)
	check(mind.is_lying(), "it lies")
	mind.stopped(body)
	mind.started(body)
	check(not mind.is_lying(), "it was found out")


## What aims finds of `body` round `at` for the first wizard: nearest, in reach of a zap, homed on, foe near.
func _aimed_at(body: Actor, at: Vector2) -> Array:
	var us: int = fx.players[0].id
	var team: int = fx.players[0].team()
	var near: Array[Node2D] = []
	fx.projectiles.targets_near(at, 60.0, ProjectileManagerScript.ACTOR_LAYERS, team, near, PackedVector2Array(), PackedFloat32Array())
	return [
		fx.projectiles.nearest_target(at, 60.0, ProjectileManagerScript.ACTOR_LAYERS, null, null, team) == body,
		near.has(body),
		fx.projectiles.homing_point(us, at, Vector2.RIGHT, PI, ProjectileManagerScript.ACTOR_LAYERS, 60.0, 0, 7).is_finite(),
		fx.projectiles.has_foe_near(at, 60.0, ProjectileManagerScript.ACTOR_LAYERS, team),
	]


## How far a pull of foes beside it moves it.
func _pulled(body: Actor) -> float:
	var from: Vector2 = body.place()
	for n in 6:
		fx.combat.pull(fx.players[0].id, from + Vector2(40.0, 0.0), 80.0, 400.0, true)
		fx.run_all(1)
	return body.place().distance_to(from)


## Homing, a chain, a zap, a living spell and an AI on the wizards' side pass it over as they do a bush; a spell
## that comes its way hits it as ever.
func test_nothing_aims_at_it_till_it_wakes() -> void:
	var at := Vector2(500.0, 500.0)
	var body: Actor = _lying(at)
	fx.staffed_enemy([["bolt"]], Vector2(0.0, 900.0))
	fx.run_all(4)
	check(Fixture.ai(body).is_lying(), "it lies")
	check_equal(_aimed_at(body, at + Vector2(30.0, 0.0)), [false, false, false, false], "a bush")
	check_equal(_pulled(body), 0.0, "a pull of foes leaves it")
	check_equal(fx.combat._discharge_target(-1, null, at, fx.players[0].id), -1, "a discharge does not jump to it")
	check_equal(body.team(), ActorsScript.TEAM_ENEMIES, "its team is its own")
	var under: Array[Node2D] = []
	fx.projectiles.targets_in(at, 20.0, ProjectileManagerScript.ACTOR_LAYERS, under)
	check(under.has(body), "a hit finds it")
	body.damaged.emit(fx.players[0].id, 1.0, &"")
	fx.run_all(4)
	check(not Fixture.ai(body).is_lying(), "awake")
	check_equal(_aimed_at(body, at + Vector2(30.0, 0.0)), [true, true, true, true], "a foe")
	check(_pulled(body) > 0.0, "pulled")
	check_equal(fx.combat._discharge_target(-1, null, at, fx.players[0].id), body.id, "jumped to")


func test_a_shot_that_comes_its_way_hits_it_and_wakes_it() -> void:
	var body: Actor = _lying(Vector2(500.0, 500.0))
	fx.staffed_enemy([["bolt"]], Vector2(0.0, 900.0))
	var shooter: Actor = fx.wizard(1, Vector2(380.0, 500.0), null, null, [["bolt"], [], [], []])
	fx.run_all(4)
	check(Fixture.ai(body).is_lying(), "it lies")
	var middle: Vector2 = body.place() + body.body_offset
	fx.spells.call("cast_staff", shooter.id, 0, middle - Vector2(110.0, 0.0), Vector2.RIGHT, 1000.0)
	fx.run_all(90)
	check(body.health.health < body.health.max_health, "hit")
	check(not Fixture.ai(body).is_lying(), "awake")


## A bell's ring lands on whoever stands in it, seeking nobody; its props it leaves, as ever.
func test_a_bells_ring_finds_it() -> void:
	var at := Vector2(500.0, 500.0)
	var body: Actor = _lying(at)
	fx.staffed_enemy([["bolt"]], Vector2(0.0, 900.0))
	fx.run_all(4)
	var found: Array[Node2D] = []
	var centres := PackedVector2Array()
	var radii := PackedFloat32Array()
	for team: int in [ActorsScript.TEAM_WIZARDS, ActorsScript.NONE]:
		check_equal(fx.projectiles.bodies_near(at, 30.0, ProjectileManagerScript.ACTOR_LAYERS, team, found, centres, radii), 1, "in the ring")
		check(found == ([body] as Array[Node2D]) and centres[0].distance_to(at) < 30.0 and radii[0] > 0.0, "it")
	check_equal(fx.projectiles.bodies_near(at, 30.0, ProjectileManagerScript.ACTOR_LAYERS, ActorsScript.TEAM_ENEMIES, found, centres, radii), 0, "its own side's spares it")
	# One stands past where a foe wakes this one, a bell over them, struck from inside: only its ring gets there.
	Fixture.ai(body).brain.profile.wakes_within = 20.0
	var shooter: Actor = fx.wizard(1, at - Vector2(55.0, 0.0), null, null, [["bell"], [], [], []])
	fx.run_all(4)
	fx.spells.call("cast_staff", shooter.id, 0, shooter.place(), Vector2.RIGHT, 1000.0)
	var bells: CarrierBell = CarrierBell.of(fx.spells)
	for n in 240:
		if bells.bell_stands(0):
			break
		fx.run_all(1)
	check(bells.bell_count() == 1 and bells.bell_stands(0) and Fixture.ai(body).is_lying(), "the bell stands, it lies")
	bells._ring(0, bells._bl_slot[0], ProjectileManagerScript.STRUCK_INSIDE, shooter.place())
	fx.run_all(60)
	check(body.health.health < body.health.max_health, "rung")
	check(not Fixture.ai(body).is_lying(), "awake")


func test_another_who_drives_it_is_aimed_at() -> void:
	var body: Actor = _lying(Vector2(500.0, 500.0))
	fx.staffed_enemy([["bolt"]], Vector2(0.0, 900.0))
	fx.run_all(4)
	check_equal(fx.actors.aim_team_of(body.id), ActorsScript.TEAM_WORLD, "passed over")
	Fixture.ai(body).stopped(body)
	check_equal(fx.actors.aim_team_of(body.id), ActorsScript.TEAM_ENEMIES, "aimed at")
