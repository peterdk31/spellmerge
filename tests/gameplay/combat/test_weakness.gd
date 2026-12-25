extends "res://tests/support/suite.gd"
## A foe weak to an element (`EnemyBase.weak_to`, the Topiary's fire: docs/milestones/castle-gardens.md):
## a spell's hit with that element does `weak_takes` times its harm, any other hit its own.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


## What one shot of `element` takes off a foe weak to `weak`.
func _lost(weak: StringName, element: StringName) -> float:
	var data: EnemyBase = AiFixture.staffed([["bolt"]])
	data.max_health = 1000.0
	data.weak_to = weak
	data.weak_takes = 2.0
	var body := data.scene.instantiate() as Actor
	body.data = data
	_world.add(body, Vector2(200.0, 200.0))
	_world.shoot(body, element)
	var lost: float = body.health.max_health - body.health.health
	_world.free_all()
	_world = Fixture.new(root)
	return lost


func test_only_its_own_element_does_more() -> void:
	var plain: float = _lost(&"", &"fire")
	check(plain > 0.0, "a shot hurts it")
	check_equal(_lost(&"fire", &"fire"), plain * 2.0, "fire, double")
	check_equal(_lost(&"fire", &"frost"), _lost(&"", &"frost"), "frost, as ever")
	check_equal(_lost(&"fire", &""), _lost(&"", &""), "and a plain one")
