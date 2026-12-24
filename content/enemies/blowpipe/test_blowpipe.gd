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


## Its aim is a line on the floor to step out of, though "Enemy attack warnings" is off as it is from the start.
func test_its_aiming_line_always_shows() -> void:
	_world.players[0].set_local_place(Vector2(140.0, 0.0))
	var body: Actor = _foe()
	_world.with_feel().call(&"set_enemy_telegraphs", false)
	for i in 120:
		_world.run_all(1)
		if AiFixture.ai(body).is_telegraphing():
			break
	check(AiFixture.ai(body).is_telegraphing(), "it takes aim")
	# With Feel stepped, so the line runs out along the floor as in play.
	_world.run(body, 8)
	var line: Sprite2D = _world.lanes().call("sprite_of", body.id) as Sprite2D
	check(line != null and line.visible, "its line is on the floor")
	if line != null:
		check(line.region_rect.size.x > 140.0, "and runs past its mark (%.0f px)" % line.region_rect.size.x)
		check(absf(angle_difference(line.global_rotation, (_world.players[0].global_position - body.global_position).angle())) < 0.2, "along its aim (%.2f)" % line.global_rotation)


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
	var hits: Array[float] = []
	_world.bus.hit_landed.connect(func(_by: int, _to: Node, amount: float, _at: Vector2, _kind: StringName, _tag: int, _card: StringName) -> void: hits.append(amount))
	var fastest: float = 0.0
	var together: int = 0
	for i in 128:
		_lost(AiFixture.STEP)
		together = maxi(together, int(_world.projectiles.get_count()))
		for slot in _world.projectiles.get_high():
			if _world.projectiles.is_alive(slot):
				fastest = maxf(fastest, _world.projectiles.get_velocity_of(slot).length())
	check_equal(together, 1, "one dart at a time")
	check(fastest >= 300.0, "faster than any other foe's bolt (%.0f px/s)" % fastest)
	check(hits.size() >= 2 and hits.min() >= 8.0, "each worth dodging (%s)" % [hits])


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
	check(_lost(10.0) >= 16.0, "burnt down, they come")
	# Behind it the foe holds its fire; grown back in front of a dart already blown, it stops that too.
	_world.projectiles.clear()
	for i in 200:
		_world.run_all(1)
		if _world.projectiles.get_count() == 1:
			break
	check_equal(_world.projectiles.get_count(), 1, "a dart is on its way")
	for thicket in wall:
		thicket.state_triggers.enter(&"thick")
	check_equal(_lost(1.0), 0.0, "stopped on its way")
	check_equal(_world.projectiles.get_count(), 0, "and gone")
	for thicket in wall:
		thicket.free()
