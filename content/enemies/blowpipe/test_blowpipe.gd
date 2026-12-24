extends "res://tests/support/suite.gd"
## The Blowpipe (BJ3, docs/milestones/third-place.md): a bamboo tube at the back that takes aim, then blows
## one fast dart. Its choice: leave a thicket standing between you.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/blowpipe/blowpipe.tres")
const THICKET: PropBase = preload("res://content/props/thicket/thicket.tres")

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()


## It, by its own profile, at `at`.
func _foe(at: Vector2 = Vector2.ZERO) -> Actor:
	var body: Actor = _world.enemy(FOE.scene, FOE, at)
	AiFixture.ai(body).profile = FOE.profile
	return body


func test_it_is_the_beachs_alone_and_sound() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"shore"] as Array[StringName], "it fights on the beach, in no ordinary run")
	for entry in FOE.staffs:
		check(entry.staff.wind_up >= 0.6, "%s is told long enough to read (%.2f s)" % [entry.staff.display_name, entry.staff.wind_up])


## What `seconds` in its sights cost a wizard who stands still.
func _lost(seconds: float) -> float:
	var health: Health = _world.players[0].health
	health.max_health = 10000.0
	health.health = 10000.0
	_world.run_all(int(seconds / AiFixture.STEP))
	return 10000.0 - health.health


func test_its_one_dart_is_fast_and_hits_hard() -> void:
	_world.players[0].set_local_place(Vector2(140.0, 0.0))
	_foe()
	var lost: float = 0.0
	var fastest: float = 0.0
	var together: int = 0
	for i in 16:
		lost += _lost(0.5)
		together = maxi(together, int(_world.projectiles.get_count()))
		for slot in _world.projectiles.get_high():
			if _world.projectiles.is_alive(slot):
				fastest = maxf(fastest, _world.projectiles.get_velocity_of(slot).length())
	check_equal(together, 1, "one dart at a time")
	check(fastest >= 300.0, "faster than any other foe's bolt (%.0f px/s)" % fastest)
	check(lost >= 11.0, "two darts at least, each worth dodging (%.1f)" % lost)


## The choice in numbers: a wall of thicket keeps every dart off; burnt down, they come.
func test_a_thicket_between_keeps_its_darts_off() -> void:
	_world.players[0].set_local_place(Vector2(140.0, 0.0))
	var body: Actor = _foe()
	body.mover.speed = 0.0
	var wall: Array[Actor] = []
	for i in 9:
		var thicket: Actor = PropBody.make(THICKET)
		thicket.position = Vector2(70.0, -112.0 + 32.0 * i)
		_world.wire(thicket)
		root.add_child(thicket)
		wall.append(thicket)
	check_equal(_lost(10.0), 0.0, "behind it, nothing")
	for thicket in wall:
		thicket.state_triggers.enter(&"burnt")
	check(_lost(10.0) >= 16.0, "burnt down, it sees you")
	for thicket in wall:
		thicket.free()
