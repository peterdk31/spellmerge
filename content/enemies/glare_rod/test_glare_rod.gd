extends "res://tests/support/suite.gd"
## The Glare Rod (docs/milestones/crypt-enemies.md), by its own data: a beam that turns after you, slower than you walk,
## and through its own friends; then its stone is dim and it can be struck. Its line on the floor is of a colour of its own.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/glare_rod/glare_rod.tres")
const MITE: EnemyBase = preload("res://content/enemies/crypt_mite/crypt_mite.tres")
const STEP: float = 1.0 / 60.0
const TOUGH: float = 100000.0
const AT := Vector2(150.0, 150.0)
## How far from it a wizard stands, as far as it keeps (`AIProfile.stands_off`), and how fast one walks.
const FAR: float = 150.0
const WALK: float = 90.0
## What a whole beam may do to who stands still in it: no more than the crypt's other blows, and worth a step aside.
const LEAST: float = 8.0
const MOST: float = 14.0

var _world: AiFixture
var _hits: int = 0


func before_each() -> void:
	_world = AiFixture.new(root)
	_wizard().set_local_place(AT + Vector2(FAR, 0.0))
	_wizard().health.max_health = TOUGH
	_wizard().health.health = TOUGH
	_hits = 0
	_world.bus.hit_landed.connect(func(_by: int, to: Node, _amount: float, _at: Vector2, _kind: StringName, _tag: int, _card: StringName) -> void: _hits += int(to == _wizard()))
	LookCues.clear()


func after_each() -> void:
	LookCues.clear()
	_world.free_all()


func _wizard() -> Actor:
	return _world.players[0]


func _foe() -> Actor:
	var body: Actor = _world.enemy(FOE.scene, FOE, AT)
	AiFixture.ai(body).profile = FOE.profile
	AiFixture.ai(body).started(body)
	return body


func _mite(at: Vector2) -> Actor:
	var body: Actor = _world.enemy(MITE.scene, MITE, at)
	body.drive(null)
	return body


## One tick of the world, the wizard walking along `way`.
func _run(way: Vector2 = Vector2.ZERO) -> void:
	_wizard().set_local_place(_wizard().position + way * WALK * STEP)
	for body in _world.enemies:
		if is_instance_valid(body) and body.is_inside_tree():
			body.step(STEP)
			body.move(STEP)
	_world.combat.step(STEP)
	_world.projectiles.step(STEP)
	_world.spells.call("step", STEP)
	_world.board.step(STEP)
	if _world.feel != null:
		_world.feel.call("step", STEP)


## Runs till `until` holds, `most` seconds at most, the wizard standing still; whether it came to hold.
func _till(until: Callable, most: float) -> bool:
	for i in int(most / STEP):
		if until.call():
			return true
		_run()
	return until.call()


func _is_open(body: Actor) -> bool:
	return AiFixture.ai(body).brain.state == AIBrain.State.OPEN


func _burns() -> bool:
	return CarrierBeam.of(_world.spells as SpellRuntime).beam_count() > 0


func _lost() -> float:
	return TOUGH - _wizard().health.health


## The wizard walks along `way(body)` from the moment its line stands still till its beam is over; what that cost.
func _walked(way: Callable) -> float:
	var body: Actor = _foe()
	check(_till(body.seen.is_telegraphing, 8.0), "it takes aim")
	check(_till(func() -> bool: return body.seen.telegraph_progress() > 1.0 - FOE.profile.aim_lock / FOE.staffs[0].staff.wind_up, 2.0), "its line stands still")
	check_equal(_lost(), 0.0, "and it has hurt nobody yet")
	for i in int(3.0 / STEP):
		if _is_open(body):
			break
		_run(way.call(i * STEP) as Vector2)
	check(_is_open(body), "its beam is over")
	return _lost()


func test_it_is_the_crypts_alone_and_sound() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"crypt"] as Array[StringName], "it fights in the crypt")
	check_equal(FOE.most_in_room, 1, "one in a room")


func test_a_whole_beam_hurts_who_stands_still_but_not_too_much() -> void:
	var cost: float = _walked(func(_time: float) -> Vector2: return Vector2.ZERO)
	check(cost >= LEAST and cost <= MOST, "%.1f of a whole beam" % cost)
	check(_hits >= 8, "in many small hits (%d)" % _hits)


func test_walking_on_one_way_gets_out_of_it() -> void:
	check_equal(_walked(func(_time: float) -> Vector2: return Vector2.DOWN), 0.0, "once its line stands still, walk on and it never reaches you")


func test_turning_back_walks_into_it() -> void:
	check(_walked(func(time: float) -> Vector2: return Vector2.DOWN if time < 0.7 else Vector2.UP) > 0.0, "it has turned after you")


func test_it_turns_after_who_walks() -> void:
	var body: Actor = _foe()
	check(_till(_burns, 8.0), "it burns")
	var first: float = body.seen.aim.angle()
	for i in 45:
		_run(Vector2.DOWN)
	var turned: float = rad_to_deg(angle_difference(first, body.seen.aim.angle()))
	check(turned > 6.0, "after them (%.1f degrees)" % turned)
	check(turned <= FOE.profile.attack_plans[0].drags * 0.75 + 1.0, "no faster than it is dragged")
	check(deg_to_rad(FOE.profile.attack_plans[0].drags) * FAR < WALK * 0.6, "which is far slower than a wizard walks there")


## (One that walks nowhere is pushed aside by it, so it is struck only as the beam comes on.)
func test_it_burns_through_its_friends() -> void:
	var mites: Array[Actor] = [_mite(AT + Vector2(50.0, 0.0)), _mite(AT + Vector2(90.0, 0.0))]
	_foe()
	check(_till(_burns, 8.0), "it burns")
	for i in 3:
		_run()
	for mite in mites:
		check(mite.health.health < MITE.max_health, "a friend in the way is burnt (%.2f)" % mite.health.health)
	check(_lost() > 0.0, "and it reaches the wizard behind both")


func test_its_weak_moment_comes_and_is_heard() -> void:
	var body: Actor = _foe()
	check(_till(_burns, 8.0), "it burns")
	check(not _is_open(body), "not open yet")
	LookCues.clear()
	check(_till(_is_open.bind(body), 2.0), "then it is open")
	var opening: AttackOpening = FOE.profile.attack_plans[0].opening
	check(body.combat.open_left(body.id) > opening.seconds - 0.1, "for a while")
	var health: float = body.health.health
	_world.combat.hit(0, body, 2.0)
	check(is_equal_approx(health - body.health.health, 2.0 * opening.takes), "a hit counts for more (%.1f of 2)" % (health - body.health.health))
	_run()
	var heard: Array[StringName] = []
	LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: heard.append(cue))
	check_equal(heard.count(&"glare_rod_open"), 1, "heard as it begins (%s)" % [heard])
	var cue: CueBase = _world.registry.call("get_resource", &"cues", &"glare_rod_open") as CueBase
	check(cue != null and _world.registry.call("get_sound", cue.sound) != null, "its cue has a sound")
	for i in int((opening.seconds - 0.2) / STEP):
		_run()
	LookCues.play(func(more: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: heard.append(more))
	check_equal(heard.count(&"glare_rod_open"), 1, "once")
	check(_is_open(body) and not _burns(), "and it does nothing all the while")


## Beside another's line (the Whirl Rod's) it is told apart by its colour; it shows whatever the setting says.
func test_its_line_has_a_colour_of_its_own() -> void:
	var body: Actor = _foe()
	_world.with_feel().call(&"set_enemy_telegraphs", false)
	check(_till(body.seen.is_telegraphing, 8.0), "it takes aim")
	for i in 20:
		_run()
	var line: Sprite2D = _world.lanes().call("sprite_of", body.id) as Sprite2D
	check(line != null and line.visible, "its line is on the floor")
	if line == null:
		return
	var own: Color = (line.material as ShaderMaterial).get_shader_parameter(&"ramp_base")
	check(own.s > 0.6, "gold, as its stone and its beam (%s)" % own)
	var plain: CueBase = _world.registry.call("get_resource", &"cues", &"wind") as CueBase
	check(not plain.parts.any(func(part: Dictionary) -> bool: return part.has("color")), "where every other lane is in its cast's tint")
