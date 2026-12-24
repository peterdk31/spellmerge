extends "res://tests/support/suite.gd"
## The Palm Crook (BJ4, docs/milestones/third-place.md): it hauls its coconut back and slams it on the sand a
## step before it, where it bursts in a ring. Its choice: step in, not back.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/palm_crook/palm_crook.tres")
const PLENTY: float = 10000.0

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()


## It, by its own profile, at the middle, held where it stands.
func _foe() -> Actor:
	var body: Actor = _world.enemy(FOE.scene, FOE, Vector2.ZERO)
	AiFixture.ai(body).profile = FOE.profile
	body.mover.speed = 0.0
	return body


func test_it_is_the_beachs_alone_and_told() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"shore"] as Array[StringName], "it fights on the beach, in no ordinary run")
	check(FOE.staffs[0].staff.wind_up >= 0.9, "a heavy swing, told long before (%.2f s)" % FOE.staffs[0].staff.wind_up)
	check(FOE.shows_lanes, "and where it comes down is always marked")


## Its coconut bursts past where it lands, so a ring is marked there, not a strip that ends short of it: all the
## burst does in its first half second is inside it, and it is where the coconut comes down.
func test_the_ring_it_bursts_in_is_marked() -> void:
	_world.with_feel()
	var foe: Actor = _foe()
	var ring := Vector3.ZERO
	var slams: CarrierHammer = CarrierHammer.of(_world.spells)
	var struck: Vector2 = Vector2.INF
	for i in 300:
		_world.players[0].set_place(Vector2(42.0, 0.0))
		_world.run_all(1)
		var seen: Vector3 = _world.lanes().call("ring_of", foe.id)
		if seen.z > 0.0 and not struck.is_finite() and _world.spells.call("is_winding", foe.id, 0):
			ring = seen
		if not struck.is_finite() and slams.slam_on(0):
			struck = slams.slam_impact(0)
	check(ring.z > 25.0 and ring.z < 60.0, "a ring %.0f px wide" % ring.z)
	check(struck.is_finite() and struck.distance_to(Vector2(ring.x, ring.y)) < 8.0, "round where it comes down: %s, struck %s" % [ring, struck])


## Left to walk as it does, it still catches a wizard who stands and does nothing.
func test_walking_it_strikes_who_stands_still() -> void:
	var wizard: Actor = _world.players[0]
	wizard.health.max_health = PLENTY
	wizard.health.health = PLENTY
	var foe: Actor = _world.enemy(FOE.scene, FOE, Vector2(-90.0, 0.0))
	AiFixture.ai(foe).profile = FOE.profile
	for i in 600:
		wizard.set_place(Vector2.ZERO)
		_world.run_all(1)
	var lost: float = PLENTY - wizard.health.health
	check(lost > 15.0, "10 s beside it cost %.1f, it stands %.0f px off" % [lost, foe.global_position.length()])


## The choice in numbers: what one swing costs a wizard who stands `gap` px off.
func test_who_steps_in_is_safer_than_who_stands_under_it() -> void:
	var close: float = _lost_a_swing(18.0)
	var under: float = _lost_a_swing(42.0)
	check(under > 0.0 and close < under / 4.0, "a swing costs %.1f right against it, %.1f where it lands" % [close, under])


func _lost_a_swing(gap: float) -> float:
	_world.free_all()
	_world = AiFixture.new(root)
	var wizard: Actor = _world.players[0]
	wizard.health.max_health = PLENTY
	wizard.health.health = PLENTY
	var swings: Array[int] = [0]
	_foe().caster.cast_done.connect(func(_at: int, _origin: Vector2, _way: Vector2) -> void: swings[0] += 1)
	for i in 300:
		wizard.set_place(Vector2(gap, 0.0))
		_world.run_all(1)
	check(swings[0] >= 2, "%.0f px off it swings (%d)" % [gap, swings[0]])
	return (PLENTY - wizard.health.health) / maxf(float(swings[0]), 1.0)


## Winding up, its trunk bends its head back from its aim, each length further than the one below; as the swing
## leaves it whips over, its fronds behind it, and all of it settles.
func test_its_trunk_bends_and_its_fronds_whip_and_settle() -> void:
	for side: float in [-1.0, 1.0]:
		var look := _foe().get_node(^"CreatureLook") as CreatureLook
		var way := Vector2(side, 0.0)
		_pose(look, 120, -1.0, way)
		var rest: float = _head_turn(look)
		_pose(look, 90, 1.0, way)
		var wound: float = _head_turn(look) - rest
		check(wound * side < -0.5, "bent back by %.2f rad" % wound)
		var frond := look.sprite.find_child("FrondTop", true, false) as StaffPart
		var before: float = frond.rotation
		look.motion().release(way)
		var most: float = 0.0
		var past: float = -INF
		for i in 40:
			_pose(look, 1, -1.0, way)
			most = maxf(most, absf(frond.rotation - before))
			past = maxf(past, (_head_turn(look) - rest) * side)
		check(past > 0.1, "it whips over, past where it stood (%.2f rad)" % past)
		check(most > 0.3, "its fronds are thrown (%.2f rad)" % most)
		_pose(look, 240, -1.0, way)
		check(absf(frond.rotation) < 0.2, "and settle (%.2f rad)" % frond.rotation)


## How far its head is turned by its trunk's lengths together.
func _head_turn(look: CreatureLook) -> float:
	var turn: float = 0.0
	for named: String in ["Trunk", "Neck", "Nut"]:
		turn += (look.sprite.find_child(named, true, false) as StaffPart).rotation
	return turn


func _pose(look: CreatureLook, frames: int, progress: float, way: Vector2) -> void:
	var body: BodyPose = look.body()
	body.aim = way
	for i in frames:
		look.motion().step(1.0 / 60.0, Vector2.ZERO, way, progress, false, true, false, false)
		for part in look.parts():
			part.show_pose(body)
