extends "res://tests/support/suite.gd"
## Lying in wait (`AIProfile.wakes_within`; docs/milestones/castle-gardens.md, the Topiary): still till a foe
## is near, it is hurt, or its team is gone; then it stands up, and stays up.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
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


func test_once_another_drove_it_it_lies_down_no_more() -> void:
	var body: Actor = _lying(Vector2.ZERO)
	fx.staffed_enemy([["bolt"]], Vector2(0.0, 300.0))
	fx.run_all(8)
	var mind: AIController = Fixture.ai(body)
	check(mind.is_lying(), "it lies")
	mind.stopped(body)
	mind.started(body)
	check(not mind.is_lying(), "it was found out")
