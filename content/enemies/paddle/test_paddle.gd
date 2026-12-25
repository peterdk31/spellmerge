extends "res://tests/support/suite.gd"
## The Paddle (BJ3, docs/milestones/third-place.md): an oar that splashes a cone of water and swats whoever
## comes close. Its choice: stay dry, or let it soak the floor for your lightning.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/paddle/paddle.tres")
const CoverScript := preload("res://gameplay/cover/cover.gd")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")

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


## A hammer strikes only under its head: its landing has to reach whoever stands right against it, too.
func test_its_swat_hits_whoever_is_close_and_its_splash_the_rest() -> void:
	for gap: float in [18.0, 28.0, 40.0, 52.0]:
		_world.free_all()
		_world = AiFixture.new(root)
		_world.players[0].health.max_health = 10000.0
		_world.players[0].health.health = 10000.0
		_world.players[0].set_local_place(Vector2(gap, 0.0))
		_foe().mover.speed = 0.0
		var swats: Array[float] = []
		var splashes: Array[float] = []
		_world.bus.hit_landed.connect(func(_by: int, _to: Node, amount: float, _at: Vector2, _kind: StringName, _tag: int, _card: StringName) -> void: (swats if amount > 5.0 else splashes).append(amount))
		for i in 240:
			_world.players[0].set_place(Vector2(gap, 0.0))
			_world.run_all(1)
		check(splashes.size() >= 5, "%.0f px off it splashes (%d)" % [gap, splashes.size()])
		check(swats.size() >= 2 if gap < 50.0 else swats.is_empty(), "%.0f px off, swats that hit: %d" % [gap, swats.size()])


func test_who_stands_in_its_splash_is_soaked() -> void:
	_world.players[0].set_local_place(Vector2(60.0, 0.0))
	_foe()
	var soaked: bool = false
	for i in 120:
		_world.run_all(1)
		soaked = soaked or _world.combat.has_status(_world.players[0], &"soak")
	check(soaked, "wet, and so struck harder by lightning")


## The choice in numbers: lightning into its puddle strikes the foe that stands in it, far from where it
## landed; on a dry floor it strikes nobody. And the wizard who stayed in it is struck as well.
func test_its_puddle_carries_your_lightning() -> void:
	var foe_struck: bool = false
	var struck: Dictionary[bool, Array] = {}
	for wet: bool in [false, true]:
		_world.free_all()
		_world = AiFixture.new(root)
		var cover: CoverScript = _floor()
		_world.players[0].set_local_place(Vector2(170.0, 111.0))
		var body: Actor = _foe(Vector2(100.0, 111.0))
		var strikes: Array[Node] = []
		_world.bus.floor_strike_requested.connect(func(_by: int, target: Node, _element: StringName, _damage: float, _tag: int) -> void: strikes.append(target))
		if wet:
			for i in 60:
				_world.run_all(1)
				cover.step(AiFixture.STEP)
		var other: Actor = _world.imp(Vector2(152.0, 111.0))
		_world.bus.floor_touched.emit(_world.players[0].id, &"lightning", body.place() + Vector2(20.0, -4.0), 3.0, 0)
		for i in 10:
			cover.step(AiFixture.STEP)
		struck[wet] = strikes
		foe_struck = strikes.has(other)
	check_equal(struck[false].size(), 0, "a dry floor carries nothing")
	check(struck[true].has(_world.players[0]), "its water does: who stayed in it is struck")
	check(foe_struck, "and so is the foe in it")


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
