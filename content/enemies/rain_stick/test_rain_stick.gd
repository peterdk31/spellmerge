extends "res://tests/support/suite.gd"
## The Rain Stick (BJ3, docs/milestones/third-place.md): it rattles, a ring shows where its throw will land,
## and rain falls there. Its choice: break it first, or burn your way again, as its rain regrows the
## thickets.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/rain_stick/rain_stick.tres")
const CoverScript := preload("res://gameplay/cover/cover.gd")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")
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


func test_its_rain_falls_on_the_ring_not_on_itself() -> void:
	_world.players[0].health.max_health = 10000.0
	_world.players[0].health.health = 10000.0
	_world.players[0].set_local_place(Vector2(80.0, 0.0))
	var body: Actor = _foe()
	var wet: Array[Vector2] = []
	_world.bus.floor_touched.connect(func(_actor: int, element: StringName, at: Vector2, _radius: float, _tag: int) -> void:
		if element == &"water":
			wet.append(at))
	_world.run_all(160)
	check(wet.size() >= 6, "it rains (%d drops)" % wet.size())
	for at in wet:
		check(at.distance_to(_world.players[0].place()) < 64.0, "by its target: %s" % at)
	check_equal(body.health.health, body.health.max_health, "it is not rained on itself")
	check(_world.players[0].health.health < 10000.0, "and it hurts who stays")


## The choice in numbers: a thicket burnt down near you is a wall again in seconds under its rain, not
## in some twenty, as it is left alone or with only the throw's own splash on you.
func test_its_rain_regrows_a_burnt_thicket() -> void:
	var alone: float = _regrown([])
	var splash: float = _regrown([&"homing", &"water", &"lob"])
	var rain: float = _regrown(FOE.staffs[0].cards)
	check(alone > 20.0 and splash > 20.0, "without rain it takes its time (%.1f s, %.1f s)" % [alone, splash])
	check(rain < 10.0, "rained on, it is back in %.1f s" % rain)


## The seconds a burnt thicket 44 px behind the wizard takes to stand again, with a foe of `cards` in the
## fight (none: no foe).
func _regrown(cards: Array[StringName]) -> float:
	_world.free_all()
	_world = AiFixture.new(root)
	_world.players[0].health.max_health = 10000.0
	_world.players[0].health.health = 10000.0
	var cover: CoverScript = _floor()
	_world.players[0].set_local_place(Vector2(176.0, 112.0))
	var thicket: Actor = PropBody.make(THICKET)
	thicket.position = Vector2(220.0, 110.0)
	_world.wire(thicket)
	root.add_child(thicket)
	thicket.state_triggers.enter(&"burnt")
	if not cards.is_empty():
		var data := FOE.duplicate(true) as EnemyBase
		data.staffs[0].cards.assign(cards)
		var body: Actor = _world.enemy(data.scene, data, Vector2(100.0, 112.0))
		AiFixture.ai(body).profile = data.profile
	var took: float = 0.0
	while thicket.state_triggers.state_id() != &"thick" and took < 30.0:
		_world.run_all(1)
		cover.step(AiFixture.STEP)
		thicket.step(AiFixture.STEP)
		took += AiFixture.STEP
	thicket.free()
	return took


## The game's own floor under the fight, for its water.
func _floor() -> CoverScript:
	var layout := own(Node2D.new()) as Node2D
	var field := CoverField.new()
	field.kind = FLOOR.id
	field.offset_right = 480.0
	field.offset_bottom = 240.0
	layout.add_child(field)
	var cover := own(CoverScript.new()) as CoverScript
	cover.events = _world.bus
	cover.actors = _world.actors
	cover.registry = _world.registry
	cover.projectiles = _world.projectiles
	cover.sim = Sim.seeded(7)
	cover.use_kinds([FLOOR] as Array[CoverKind])
	root.add_child(cover)
	_world.bus.room_built.emit(&"none", 0, layout)
	_world.bus.room_entered.emit(&"none", 0)
	return cover
