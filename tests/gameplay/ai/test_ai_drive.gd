extends "res://tests/support/suite.gd"
## A body that drives its target out of corners (`AIProfile.drives_in`, `AIDrive`): between its attacks it goes round it, to
## the side away from the middle of its room, and never through it. A small enemy made here, in a small world.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const ROOM := Rect2(0.0, 0.0, 480.0, 320.0)
const OFF: float = 48.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(ROOM)


func after_each() -> void:
	fx.free_all()


func _enemy(at: Vector2) -> Actor:
	var blow := AttackPlan.new()
	blow.staffs = PackedInt32Array([0])
	blow.seconds = 0.5
	var profile: AIProfile = Fixture.exact().duplicate() as AIProfile
	profile.attack_plans = [blow] as Array[AttackPlan]
	profile.attack_order = PackedInt32Array([0])
	# Never within the test: it only walks.
	profile.attack_first = 10.0
	profile.stands_off = OFF
	profile.stays_in = Rect2(0.05, 0.05, 0.9, 0.9)
	profile.drives_in = true
	check_equal(profile.place_problems(100.0), PackedStringArray(), "a sound place")
	var data: EnemyBase = Fixture.staffed([])
	data.staffs.append(Fixture.staff_entry([&"bolt"], 1000.0, 1000.0, 0.2))
	data.move_speed = 120.0
	data.contact_damage = 0
	data.profile = profile
	var body: Actor = fx.imp(at, data)
	Fixture.ai(body).profile = profile
	Fixture.ai(body).brain.profile = profile
	return body


func test_it_comes_round_to_the_wall_side_and_never_through() -> void:
	var player: Actor = fx.players[0]
	# To the left of the middle: the wall side is the left.
	player.set_local_place(Vector2(130.0, 160.0))
	var body: Actor = _enemy(Vector2(260.0, 168.0))
	var nearest: float = INF
	for i in 360:
		fx.run_all(1)
		nearest = minf(nearest, body.place().distance_to(player.place()))
	check(nearest > OFF - 12.0, "never through its target (%.0f px)" % nearest)
	check(body.place().x < player.place().x - OFF * 0.8, "it stands on the wall side, %s of %s" % [body.place(), player.place()])


func test_in_a_corner_it_leaves_the_way_out() -> void:
	var player: Actor = fx.players[0]
	player.set_local_place(Vector2(30.0, 290.0))
	var body: Actor = _enemy(Vector2(240.0, 160.0))
	for i in 360:
		fx.run_all(1)
	var way: Vector2 = body.place() - player.place()
	check(ROOM.has_point(body.place()), "in its room")
	check(absf(way.angle_to(ROOM.get_center() - player.place())) > 0.45, "not between them and the middle: %s of %s" % [body.place(), player.place()])


func test_it_needs_somewhere_to_stand() -> void:
	var profile := AIProfile.new()
	profile.drives_in = true
	check_equal(profile.place_problems(100.0).size(), 1, "no stands_off")
