extends "res://tests/support/suite.gd"
## The Parasol (content/enemies/README.md): it flies at you shut, stands up and shakes, and bursts open as a ring of storm
## goes that shoves whoever is by it. Its choice: get out of its ring while it shakes, or be thrown.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/parasol/parasol.tres")
const PACE: float = 60.0

var _world: AiFixture = null


func before_each() -> void:
	_world = AiFixture.new(root)


func after_each() -> void:
	_world.free_all()


func test_it_is_the_beachs_alone_and_hovers() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"shore"] as Array[StringName], "it fights on the beach, in no ordinary run")
	check(FOE.relics.has(&"trailing_hem"), "it hovers, by its relic")


func test_its_gust_shoves_who_stays_and_misses_who_leaves() -> void:
	var stayed: Vector3 = _one_gust(false)
	check(stayed.x > 0.0, "it hits who stays (%.0f)" % stayed.x)
	check(stayed.y > 100.0, "and shoves them (%.0f px a second)" % stayed.y)
	check(stayed.z >= 0.8, "told by its wind-up for %.2f s before" % stayed.z)
	var left: Vector3 = _one_gust(true)
	check_equal(left.x, 0.0, "who walks off as it shakes is out of its ring")


## One gust at a wizard by it, who walks off as it winds up (`leaves`) or not: the health it cost, how hard
## it shoved them and how long its wind-up showed before.
func _one_gust(leaves: bool) -> Vector3:
	_world.free_all()
	_world = AiFixture.new(root)
	var wizard: Actor = _world.players[0]
	wizard.health.max_health = 1000.0
	wizard.health.health = 1000.0
	var data := FOE.duplicate(true) as EnemyBase
	# One cast alone.
	data.staffs[0].staff.cooldown = 60.0
	var foe: Actor = _world.enemy(data.scene, data, wizard.place() - Vector2(40.0, 0.0))
	AiFixture.ai(foe).profile = data.profile
	foe.mover.speed = 0.0
	var told: float = 0.0
	var shoved: float = 0.0
	for i in 80:
		_world.run_all(1)
		shoved = maxf(shoved, (_world.combat.knockback_of(wizard.id) as Vector2).length())
		if foe.seen.is_telegraphing():
			told += AiFixture.STEP
			if leaves:
				wizard.set_place(wizard.place() + Vector2(PACE * AiFixture.STEP, 0.0))
	return Vector3(1000.0 - wizard.health.health, shoved, told)
