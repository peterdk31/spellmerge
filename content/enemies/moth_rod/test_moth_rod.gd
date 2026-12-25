extends "res://tests/support/suite.gd"
## The Moth Rod (content/enemies/README.md): it flies lying level, its frost drifts out slowly, hangs still a
## moment, turns to whoever is nearest and comes on. Its choice: step aside twice, the second time after it
## has turned.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/moth_rod/moth_rod.tres")
const PACE: float = 60.0

var _world: AiFixture = null


func before_each() -> void:
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()


func test_it_is_the_graveyards_and_hovers() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"graveyard"] as Array[StringName], "it fights in the graveyard")
	check(FOE.relics.has(&"trailing_hem"), "it hovers, by its relic")
	check(FOE.staffs[0].staff.wind_up >= 0.6, "it is told long enough to read")


func test_who_stands_is_hit_by_a_shot_that_took_its_time() -> void:
	var took: Vector2 = _one_shot(func(_left: float) -> Vector2: return Vector2.ZERO)
	check(took.x > 0.0, "it hits who stands (%.0f)" % took.x)
	check(took.y > 1.0, "a second and more after it left (%.1f s)" % took.y)


func test_stepping_aside_once_is_not_enough_and_twice_is() -> void:
	# Half a second of steps aside as it leaves: out of its line.
	var once: Vector2 = _one_shot(func(left: float) -> Vector2: return Vector2.UP if left < 0.6 else Vector2.ZERO)
	check(once.x > 0.0, "it turned to where they stand now (%.0f)" % once.x)
	var on: Vector2 = _one_shot(func(left: float) -> Vector2: return Vector2.UP if left < 0.6 or left > 1.2 else Vector2.ZERO)
	check_equal(on.x, 0.0, "who moves on once it has turned is missed")


## One shot at a wizard who goes `walk` (seconds since the shot left -> the way): the health it cost and the
## seconds from the shot's leaving to its hit.
func _one_shot(walk: Callable) -> Vector2:
	_world.free_all()
	_world = AiFixture.new(root)
	var wizard: Actor = _world.players[0]
	wizard.health.max_health = 1000.0
	wizard.health.health = 1000.0
	var data := FOE.duplicate(true) as EnemyBase
	# One cast alone.
	data.staffs[0].staff.cooldown = 60.0
	var foe: Actor = _world.enemy(data.scene, data, wizard.place() - Vector2(140.0, 0.0))
	AiFixture.ai(foe).profile = data.profile
	foe.mover.speed = 0.0
	var pressed: Array[int] = []
	foe.caster.cast_done.connect(func(_at: int, _from: Vector2, _way: Vector2) -> void: pressed.append(1))
	var since: float = -1.0
	var hit_at: float = 0.0
	for i in 160:
		_world.run_all(1)
		if since < 0.0 and not pressed.is_empty() and not foe.seen.is_telegraphing() and not foe.caster.is_winding(0):
			since = 0.0
		if since < 0.0:
			continue
		since += AiFixture.STEP
		wizard.set_place(wizard.place() + (walk.call(since) as Vector2) * PACE * AiFixture.STEP)
		if hit_at == 0.0 and wizard.health.health < 1000.0:
			hit_at = since
	check(since >= 0.0, "it cast")
	return Vector2(1000.0 - wizard.health.health, hit_at)
