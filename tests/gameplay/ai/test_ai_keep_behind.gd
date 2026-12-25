extends "res://tests/support/suite.gd"
## Keeping behind a teammate (gameplay/ai/behaviours/keep_behind.gd): a body whose staffs only mend
## stands past a teammate that fights, on the side away from the wizard, and goes by the most hurt one;
## with none that fights left it walks to the wizard, so menders alone never back away for good.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const KeepBehind := preload("res://gameplay/ai/behaviours/keep_behind.gd")

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)
	fx.players[0].set_local_place(Vector2(200.0, 0.0))


func after_each() -> void:
	fx.free_all()


func _running(body: Actor) -> String:
	var brain: AIBrain = Fixture.ai(body).brain
	return brain.behaviour.name() if brain.behaviour != null else ""


## A fighter that stands where it is, with health to spare.
func _fighter(at: Vector2) -> Actor:
	var body: Actor = fx.staffed_enemy([["bolt"]], at)
	body.mover.speed = 0.0
	return body


func test_a_mender_stands_behind_a_fighter() -> void:
	var fighter: Actor = _fighter(Vector2(60.0, 0.0))
	var mender: Actor = fx.staffed_enemy([["mend", "bolt"]], Vector2(90.0, 70.0))
	fx.run_all(120)
	var spot: Vector2 = fighter.position + Vector2(-KeepBehind.BEHIND, 0.0)
	check(mender.position.distance_to(spot) <= KeepBehind.SETTLE + 6.0, "past it from the wizard: %s for %s" % [mender.position, spot])
	check_equal(_running(mender), "keep behind", "and stays there")
	var stood: Vector2 = mender.position
	fx.run_all(16)
	check(mender.position.distance_to(stood) < 1.0, "standing still")


func test_it_goes_to_the_most_hurt_fighter_first() -> void:
	_fighter(Vector2(60.0, 0.0))
	var hurt: Actor = _fighter(Vector2(60.0, 420.0))
	hurt.health.reset(hurt.health.max_health * 0.4)
	var mender: Actor = fx.staffed_enemy([["mend", "bolt"]], Vector2(0.0, 0.0))
	var least: float = mender.position.distance_to(hurt.position)
	fx.run_all(48)
	check(mender.position.distance_to(hurt.position) < least - 60.0 or AIBrain.health_of(hurt) > 0.4, "from %.0f px to %.0f" % [least, mender.position.distance_to(hurt.position)])


func test_menders_alone_come_to_the_wizard() -> void:
	var menders: Array[Actor] = [fx.staffed_enemy([["mend", "bolt"]], Vector2(0.0, -20.0)), fx.staffed_enemy([["mend", "bolt"]], Vector2(0.0, 20.0))]
	fx.run_all(120)
	for mender in menders:
		check(mender.position.distance_to(fx.players[0].position) < 80.0, "it does not back away: %s" % mender.position)


func test_a_body_that_can_hurt_keeps_its_range_instead() -> void:
	_fighter(Vector2(60.0, 0.0))
	var both: Actor = fx.staffed_enemy([["mend", "bolt"], ["bolt"]], Vector2(0.0, 40.0))
	for i in 60:
		fx.run_all(1)
		check(_running(both) != "keep behind", "a staff that harms gives it a range of its own")
