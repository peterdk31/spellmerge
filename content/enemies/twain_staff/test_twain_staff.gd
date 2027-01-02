extends "res://tests/support/suite.gd"
## The Twain Staff (docs/milestones/crypt-enemies.md), by its own data: it goes among its friends, warns for 0.9 s with
## its line on the floor, and trades places with whom its spark strikes, so the wizard stands where it stood; who steps
## aside is not moved; and then it whirls, open to harm.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const TWAIN: EnemyBase = preload("res://content/enemies/twain_staff/twain_staff.tres")
const TOUGH: float = 100000.0
const AT := Vector2(120.0, 0.0)

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)
	_wizard().set_local_place(AT)
	_tough(_wizard())


func after_each() -> void:
	_world.free_all()
	LookCues.clear()


func _wizard() -> Actor:
	return _world.players[0]


func _tough(body: Actor) -> void:
	body.health.max_health = TOUGH
	body.health.health = TOUGH


func _twain(at: Vector2) -> Actor:
	var body: Actor = _world.enemy(TWAIN.scene, TWAIN, at)
	AiFixture.ai(body).profile = TWAIN.profile
	AiFixture.ai(body).started(body)
	_tough(body)
	return body


## One that stands still and hurts nobody in the time of a test.
func _friend(at: Vector2) -> Actor:
	var body: Actor = _world.staffed_enemy([["bolt"]], at)
	body.mover.speed = 0.0
	_tough(body)
	return body


func _state(body: Actor) -> AIBrain.State:
	return AiFixture.ai(body).brain.state


## Steps until `done`, at most `seconds`; whether it came. `each` runs before every step.
func _until(done: Callable, seconds: float, each: Callable = Callable()) -> bool:
	for tick in roundi(seconds / AiFixture.STEP):
		if done.call():
			return true
		if each.is_valid():
			each.call()
		_world.run_all(1)
	return done.call()


func test_its_data_is_sound() -> void:
	check_equal(TWAIN.problems(), PackedStringArray(), "no problems")
	check(TWAIN.biomes.has(&"crypt"), "of the crypt")
	check(TWAIN.most_in_room == 1, "one a room")
	check(TWAIN.profile.stands_among > 0.0, "it stands among its friends")


func test_it_warns_then_trades_places() -> void:
	_world.with_feel()
	var body: Actor = _twain(Vector2.ZERO)
	var moved: Array = []
	_world.bus.target_move_requested.connect(func(actor: int, target: Node, to: Vector2) -> void:
		if actor == body.id:
			moved.append([target, to]))
	check(_until(func() -> bool: return body.caster.is_winding(0), 4.0), "it winds up")
	var from: Vector2 = body.position
	_world.feel.call("step", AiFixture.STEP)
	check(_world.lanes().call("sprite_of", body.id) != null, "its line is on the floor")
	check(absf(float(_world.lanes().call("reach_of", body.id)) - 150.0) < 1.0, "as long as its spark flies")
	var warned: float = 0.0
	while body.caster.is_winding(0) and warned < 3.0:
		_world.run_all(1)
		warned += AiFixture.STEP
	check(warned >= 0.85, "for 0.9 s (%.2f)" % warned)
	check(_until(func() -> bool: return not moved.is_empty(), 1.0), "its spark strikes")
	if moved.is_empty():
		return
	check_equal(moved[0][0], _wizard(), "the wizard is moved")
	check((moved[0][1] as Vector2).distance_to(from + body.body_offset) < 2.0, "to where it stood: %s for %s" % [moved[0][1], from])


func test_who_steps_aside_is_not_moved() -> void:
	var body: Actor = _twain(Vector2.ZERO)
	var moved: Array[Node] = []
	_world.bus.target_move_requested.connect(func(_actor: int, target: Node, _to: Vector2) -> void: moved.append(target))
	check(_until(func() -> bool: return body.caster.is_winding(0) and body.caster.wind_left(0) <= TWAIN.profile.aim_lock, 5.0), "its aim is fixed")
	# A wizard walks 90 a second: what is left of the wind-up and the spark's flight are enough.
	_until(func() -> bool: return _state(body) == AIBrain.State.OPEN, 2.0, func() -> void:
		_wizard().set_local_place(_wizard().position + Vector2(0.0, 90.0 * AiFixture.STEP)))
	check_equal(_state(body), AIBrain.State.OPEN, "its cast is over")
	check(moved.is_empty(), "and nobody was moved")


func test_its_weak_moment_comes_and_is_heard() -> void:
	LookCues.clear()
	var body: Actor = _twain(Vector2.ZERO)
	check(_until(func() -> bool: return _state(body) == AIBrain.State.OPEN, 6.0), "its weak moment comes")
	check_equal(AiFixture.ai(body).opens_by(), &"twain_staff_open", "acted by its own gesture")
	check(_world.registry.get_resource(&"cues", &"twain_staff_open") != null, "whose cue there is")
	var heard: Array[StringName] = []
	_world.run_all(roundi(1.2 / AiFixture.STEP))
	LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: heard.append(cue))
	check_equal(heard.count(&"twain_staff_open"), 1, "heard once as it begins (%s)" % [heard])


func test_it_stands_still_while_it_is_open() -> void:
	var body: Actor = _twain(Vector2.ZERO)
	check(_until(func() -> bool: return _state(body) == AIBrain.State.OPEN, 6.0), "its weak moment comes")
	var before: float = body.health.health
	var ticks: int = 0
	var stood: Vector2 = body.position
	while _state(body) == AIBrain.State.OPEN and ticks < 100:
		_world.run_all(1)
		ticks += 1
	check(absf(ticks * AiFixture.STEP - 1.9) < 0.2, "for 1.9 s (%.2f)" % (ticks * AiFixture.STEP))
	check(body.position.distance_to(stood) < 1.0 and body.health.health <= before, "standing where it landed")


## The trap: it sets its wind-up off from beside its friends, so that is where the wizard ends up.
func test_it_casts_from_among_its_friends() -> void:
	var friends: Array[Actor] = [_friend(Vector2(0.0, 0.0)), _friend(Vector2(-20.0, 60.0))]
	var body: Actor = _twain(Vector2(0.0, -110.0))
	check(_until(func() -> bool: return body.caster.is_winding(0), 8.0), "it winds up")
	var nearest: float = INF
	for friend in friends:
		nearest = minf(nearest, body.position.distance_to(friend.position))
	check(nearest < 55.0, "beside a friend: %.0f px" % nearest)
	check(body.position.distance_to(_wizard().position) <= 150.0, "within its spark's reach")
	var moved: Array[Vector2] = []
	_world.bus.target_move_requested.connect(func(_actor: int, _target: Node, to: Vector2) -> void: moved.append(to))
	check(_until(func() -> bool: return not moved.is_empty(), 3.0), "its spark strikes")
	for to in moved:
		check(to.distance_to(friends[0].position) < 75.0 or to.distance_to(friends[1].position) < 75.0, "and the wizard lands beside them: %s" % to)


func test_with_no_friend_it_casts_at_once() -> void:
	var body: Actor = _twain(Vector2.ZERO)
	check(_until(func() -> bool: return body.caster.is_winding(0), 1.5), "nothing holds it back")
