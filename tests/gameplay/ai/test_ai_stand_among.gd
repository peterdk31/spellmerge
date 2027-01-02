extends "res://tests/support/suite.gd"
## Standing among its friends before it casts (gameplay/ai/behaviours/stand_among.gd), for any body whose profile asks
## for it (`AIProfile.stands_among`): beside a teammate, out of every friend's line of fire and with none in its own; not
## for ever, and with no friend to stand by it fights on as any other.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const StandAmong := preload("res://gameplay/ai/behaviours/stand_among.gd")
const WIZARD := Vector2(200.0, 0.0)

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)
	fx.players[0].set_local_place(WIZARD)
	fx.players[0].health.max_health = 100000.0
	fx.players[0].health.health = 100000.0


func after_each() -> void:
	fx.free_all()


## A friend that stays where it is and shoots.
func _friend(at: Vector2) -> Actor:
	var body: Actor = fx.staffed_enemy([["bolt"]], at)
	body.mover.speed = 0.0
	body.health.max_health = 100000.0
	body.health.health = 100000.0
	return body


## One that stands among its friends, looking `seconds` for a place.
func _seeker(at: Vector2, seconds: float = 6.0) -> Actor:
	var profile := Fixture.exact().duplicate() as AIProfile
	profile.stands_among = seconds
	return fx.staffed_enemy([["bolt"]], at, profile)


func _running(body: Actor) -> String:
	var brain: AIBrain = Fixture.ai(body).brain
	return brain.behaviour.name() if brain.behaviour != null else ""


## How far `at` is off the line from `from` to the wizard.
func _off_line(at: Vector2, from: Vector2) -> float:
	return Geometry2D.get_closest_point_to_segment(at, from, WIZARD).distance_to(at)


## Where the body stood at each of its casts.
func _casts_of(body: Actor) -> Array[Vector2]:
	var stood: Array[Vector2] = []
	body.caster.cast_done.connect(func(_staff: int, _from: Vector2, _way: Vector2) -> void: stood.append(body.position))
	return stood


func test_it_casts_from_beside_a_friend() -> void:
	var friend: Actor = _friend(Vector2(60.0, 0.0))
	var body: Actor = _seeker(Vector2(70.0, 110.0))
	var stood: Array[Vector2] = _casts_of(body)
	fx.run_all(120)
	check(not stood.is_empty(), "it casts")
	var wide: float = friend.hurtbox.outer_radius() + body.hurtbox.outer_radius()
	for at: Vector2 in stood:
		check(at.distance_to(friend.position) <= wide + StandAmong.GAP + StandAmong.SLACK + 1.0, "beside its friend: %s" % at)
		check(_off_line(at, friend.position) >= body.hurtbox.outer_radius(), "out of its friend's line of fire: %s" % at)
		check(_off_line(friend.position, at) >= friend.hurtbox.outer_radius(), "its friend out of its own: %s" % at)


func test_it_stands_before_a_friend_too_far_off_to_cast_from() -> void:
	# (A bolt reaches less far than this.)
	var friend: Actor = _friend(Vector2(-60.0, 0.0))
	var body: Actor = _seeker(Vector2(-20.0, 90.0))
	fx.run_all(96)
	var brain: AIBrain = Fixture.ai(body).brain
	check(friend.position.distance_to(WIZARD) > brain.band_max, "its friend stands out of its own reach")
	check(body.position.distance_to(WIZARD) <= brain.band_max, "it stands within it: %s" % body.position)
	check(body.position.distance_to(friend.position) < 110.0, "as near its friend as that lets it: %s" % body.position)
	check(_off_line(body.position, friend.position) >= body.hurtbox.outer_radius(), "out of its line of fire")


func test_it_stays_in_nobodys_line_of_fire_among_several() -> void:
	var friends: Array[Actor] = [_friend(Vector2(60.0, 0.0)), _friend(Vector2(40.0, 50.0)), _friend(Vector2(50.0, -50.0))]
	# It begins in the middle one's line.
	var body: Actor = _seeker(Vector2(110.0, 0.0))
	fx.run_all(96)
	var still: Vector2 = body.position
	fx.run_all(32)
	check(body.position.distance_to(still) < 1.0, "it has found its place, and stays")
	for friend in friends:
		check(_off_line(body.position, friend.position) >= body.hurtbox.outer_radius(), "out of the line of the one at %s: %s" % [friend.position, body.position])


func test_with_no_friend_it_fights_as_any_other() -> void:
	var body: Actor = _seeker(Vector2(0.0, 60.0))
	var stood: Array[Vector2] = _casts_of(body)
	fx.run_all(60)
	var ended: Vector2 = body.position
	var casts: int = stood.size()
	after_each()
	before_each()
	var plain: Actor = _seeker(Vector2(0.0, 60.0), 0.0)
	var plain_stood: Array[Vector2] = _casts_of(plain)
	fx.run_all(60)
	check(casts > 0, "it casts")
	check_equal(casts, plain_stood.size(), "as often as one that never looks for friends")
	check_equal(ended, plain.position, "from the same places")


func test_it_fights_on_once_its_last_friend_is_gone() -> void:
	var friend: Actor = _friend(Vector2(60.0, 0.0))
	# Too far off to have come.
	var body: Actor = _seeker(Vector2(60.0, 400.0))
	fx.run_all(4)
	check_equal(_running(body), "stand among", "on its way to its friend")
	fx.enemies.erase(friend)
	friend.free()
	fx.run_all(8)
	check(_running(body) != "stand among", "nobody to stand by: %s" % _running(body))
	var stood: Array[Vector2] = _casts_of(body)
	fx.run_all(200)
	check(not stood.is_empty(), "and it goes on fighting")


func test_it_does_not_look_for_ever() -> void:
	_friend(Vector2(60.0, 0.0))
	var body: Actor = _seeker(Vector2(70.0, 90.0), 2.0)
	# It cannot get there.
	body.mover.speed = 0.0
	var stood: Array[Vector2] = _casts_of(body)
	fx.run_all(24)
	check_equal(stood.size(), 0, "it looks first")
	fx.run_all(40)
	check(not stood.is_empty(), "then it casts as it stands")


func test_two_of_them_do_not_walk_after_each_other() -> void:
	var one: Actor = _seeker(Vector2(0.0, 60.0))
	var two: Actor = _seeker(Vector2(0.0, -60.0))
	fx.run_all(20)
	check(_running(one) != "stand among" and _running(two) != "stand among", "neither is the other's friend to stand by: %s, %s" % [_running(one), _running(two)])


func test_no_profile_asks_for_it_by_itself() -> void:
	check_equal(AIProfile.new().stands_among, 0.0, "off but where an enemy's data says so")
