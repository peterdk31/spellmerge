extends "res://tests/support/suite.gd"
## The Root Stave (docs/milestones/crypt-enemies.md), by its own data and thinking as often as in the game: it digs in,
## comes after whoever it fights under the floor, strikes one who stands still, comes up short of one who walks away, and is
## stuck then.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STAVE: EnemyBase = preload("res://content/enemies/root_stave/root_stave.tres")
const BURROW: CarrierCard = preload("res://content/spells/carriers/burrow/burrow.tres")
const CUE: CueBase = preload("res://content/cues/root_stave_open.tres")
const STEP: float = 1.0 / 60.0
const TOUGH: float = 100000.0
const AT := Vector2(150.0, 150.0)
const ROOM := Rect2(0.0, 0.0, 640.0, 400.0)
## How fast a wizard walks (px/s).
const WALK: float = 90.0

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)
	AIController.think_every = AIController.THINK_EVERY
	_world.projectiles.set_bounds(ROOM)
	_wizard().health.max_health = TOUGH
	_wizard().health.health = TOUGH


func after_each() -> void:
	LookCues.clear()
	_world.free_all()


func _wizard() -> Actor:
	return _world.players[0]


func _stave(at: Vector2 = AT) -> Actor:
	var body: Actor = _world.enemy(STAVE.scene, STAVE, at)
	AiFixture.ai(body).profile = STAVE.profile
	AiFixture.ai(body).started(body)
	return body


func _brain(body: Actor) -> AIBrain:
	return AiFixture.ai(body).brain


func _is_open(body: Actor) -> bool:
	return _brain(body).state == AIBrain.State.OPEN


## One step of the world as the tick makes it, the wizard walking `walk` (px/s).
func _step(body: Actor, walk: Vector2 = Vector2.ZERO) -> void:
	_wizard().set_local_place(_wizard().place() + walk * STEP)
	body.step(STEP)
	body.move(STEP)
	_world.combat.step(STEP)
	_world.projectiles.step(STEP)
	_world.spells.call("step", STEP)
	_world.board.step(STEP)


## Steps until `until` holds, `most` seconds at most; the seconds it took, -1 for never.
func _till(body: Actor, until: Callable, most: float, walk: Vector2 = Vector2.ZERO) -> float:
	var took: float = 0.0
	while took < most:
		if until.call():
			return took
		_step(body, walk)
		took += STEP
	return -1.0


func _lost() -> float:
	return TOUGH - _wizard().health.health


func test_its_data_is_sound_and_its_weak_moment_is_seen_and_heard() -> void:
	check_equal(STAVE.problems(), PackedStringArray(), "it is sound")
	check_equal(STAVE.biomes, [&"crypt"] as Array[StringName], "the crypt's alone")
	check(STAVE.staffs[0].staff.wind_up >= 0.5, "time to read it")
	var opening: AttackOpening = STAVE.profile.attack_plans[0].opening
	check(opening.seconds >= 2.0 and opening.takes > 1.0, "time to hit it, and it hurts")
	var scene := own(STAVE.scene.instantiate()) as Node
	var acted: Array[StaffStance] = (scene.get_node(^"CreatureLook") as CreatureLook).stances.filter(func(stance: StaffStance) -> bool:
		return stance.when == StaffStance.When.OPEN and stance.cue == opening.cue)
	check_equal(acted.size(), 1, "its weak moment is acted")
	check_equal(acted[0].start_cue, CUE.id, "and its start is heard")
	check_equal(CUE.problems(), PackedStringArray(), "by a sound cue")


## Without `FadeAway.takes_intent` it let go of its button after a few steps and came up at once, where it dug in.
func test_it_comes_up_under_one_who_stands_still() -> void:
	_wizard().set_local_place(AT + Vector2(110.0, 0.0))
	var body: Actor = _stave()
	check(_till(body, body.is_gone, 8.0) >= 0.0, "it goes under")
	var from: Vector2 = body.place()
	var under: float = _till(body, func() -> bool: return not body.is_gone(), 4.0)
	check(under > 0.5, "it stays under till it is there (%.2f s)" % under)
	check(from.distance_to(body.place()) > 40.0, "and goes a good way (%.0f px)" % from.distance_to(body.place()))
	check(body.place().distance_to(_wizard().place()) <= BURROW.radius, "up at the wizard's feet (%.0f px)" % body.place().distance_to(_wizard().place()))
	_till(body, _is_open.bind(body), 2.0)
	check_equal(_lost(), float(BURROW.base_damage), "who is struck once")


func test_who_walks_away_is_not_struck() -> void:
	_wizard().set_local_place(AT + Vector2(90.0, 0.0))
	var body: Actor = _stave()
	check(_till(body, body.is_gone, 8.0) >= 0.0, "it goes under")
	var from: Vector2 = body.place()
	var under: float = _till(body, func() -> bool: return not body.is_gone(), 4.0, Vector2(WALK, 0.0))
	check(under > 1.0 and under < 2.5, "it follows as long as it can (%.2f s)" % under)
	var pace: float = from.distance_to(body.place()) / under
	check(pace < WALK * 0.9, "slower than a wizard walks (%.0f px/s)" % pace)
	check(_till(body, _is_open.bind(body), 2.0, Vector2(WALK, 0.0)) >= 0.0, "it is up, and stuck")
	check_equal(_lost(), 0.0, "short of the wizard")


func test_it_is_stuck_after_it_and_hurt_more() -> void:
	_wizard().set_local_place(AT + Vector2(60.0, 0.0))
	LookCues.clear()
	var body: Actor = _stave()
	check(_till(body, _is_open.bind(body), 10.0) >= 0.0, "it is stuck")
	check(not body.fade.is_fading(), "and whole again")
	var at: Vector2 = body.place()
	var opening: AttackOpening = STAVE.profile.attack_plans[0].opening
	var stuck: float = _till(body, func() -> bool: return not _is_open(body), 5.0)
	var heard: Array[StringName] = []
	LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: heard.append(cue))
	check_equal(heard.count(CUE.id), 1, "heard once, not at every tug (%s)" % [heard])
	check(absf(stuck - opening.seconds) < 0.1, "for its whole time (%.2f s)" % stuck)
	check(at.distance_to(body.place()) < 1.0, "where it stands")


## Steps till it has begun to dig in, still to be hit.
func _till_it_digs(body: Actor) -> void:
	check(_till(body, func() -> bool: return body.fade != null and body.fade.is_tunnelling(), 8.0) >= 0.0, "it digs in")
	check(not body.is_gone(), "still to be hit")


func test_frozen_as_it_digs_in_it_goes_on_once_it_thaws() -> void:
	_wizard().set_local_place(AT + Vector2(90.0, 0.0))
	var body: Actor = _stave()
	_till_it_digs(body)
	for i in 12:
		_world.combat.apply_status(_wizard().id, body, &"chill", 5.0, 0.5)
	check_equal(_world.combat.own_pace(body, body.id), 0.0, "it is frozen")
	for i in 30:
		_step(body)
	check(not body.is_gone() and body.fade.is_tunnelling(), "and held where it is, half in")
	check(_till(body, _is_open.bind(body), 8.0) >= 0.0, "then it goes under, comes up and is stuck")
	check_equal(_lost(), float(BURROW.base_damage), "its blow struck")


func test_killed_as_it_digs_in_it_strikes_nobody() -> void:
	_wizard().set_local_place(AT + Vector2(20.0, 0.0))
	var body: Actor = _stave()
	_till_it_digs(body)
	var ups: Array[StringName] = []
	_world.bus.caster_move_finished.connect(func(_caster: int, mode: StringName, _at: Vector2, _tag: int, _walled: bool) -> void: ups.append(mode))
	body.health.take(TOUGH)
	check(body.is_dying() or body.is_queued_for_deletion(), "it is down")
	# Longer than its whole way under.
	for i in 180:
		_world.combat.step(STEP)
		_world.projectiles.step(STEP)
		_world.spells.call("step", STEP)
		_world.board.step(STEP)
	check(ups.is_empty(), "it comes up nowhere")
	check_equal(_lost(), 0.0, "and strikes nobody")
