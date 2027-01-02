extends "res://tests/support/suite.gd"
## The Brand Stave (docs/milestones/crypt-enemies.md): three slow shots side by side with a line of fire
## between them sweep across the room, and what the line crosses burns. Its answers: walk round its end, or
## let a pillar break the line. Then it stands slumped.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/brand_stave/brand_stave.tres")
const PILLAR: PropBase = preload("res://content/props/crypt_pillar/crypt_pillar.tres")
const PLENTY: float = 10000.0
const FAR: float = 170.0
## Seconds after the line leaves by which it has passed and its burn run out.
const LINE_LASTS: float = 3.4
## px aside of the aim: between the middle shot and the one beside it, out of both.
const GAP: float = 20.0

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)
	_world.players[0].health.max_health = PLENTY
	_world.players[0].health.health = PLENTY


func after_each() -> void:
	_world.free_all()


func _foe() -> Actor:
	return _world.enemy(FOE.scene, FOE, Vector2.ZERO, func(made: Actor) -> void: AiFixture.ai(made).profile = FOE.profile)


## The trick once: who stands at `at` is aimed at, and as the line leaves walks to `to`. What it lost by the
## time the line is long past.
func _sweep(at: Vector2, to: Vector2, pillar: Vector2 = Vector2.INF) -> float:
	after_each()
	before_each()
	var wizard: Actor = _world.players[0]
	wizard.set_local_place(at)
	var body: Actor = _foe()
	var stone: Actor = null
	if pillar.is_finite():
		stone = PropBody.make(PILLAR)
		stone.position = pillar
		_world.wire(stone)
		root.add_child(stone)
		stone.ticking = false
	var mind: AIController = AiFixture.ai(body)
	var here: Vector2 = at
	var told: bool = false
	var since: float = -1.0
	for i in int(8.0 / AiFixture.STEP):
		told = told or mind.is_telegraphing()
		if told and since < 0.0 and not mind.is_telegraphing():
			since = 0.0
		if since >= 0.0:
			since += AiFixture.STEP
			here = here.move_toward(to, 90.0 * AiFixture.STEP)
		wizard.set_place(here)
		_world.run_all(1)
		if stone != null:
			stone.step(AiFixture.STEP)
		# Long enough for the line to pass and its burn to run out, before the next one leaves.
		if since >= LINE_LASTS:
			break
	check(since > 0.0, "it cast")
	if stone != null:
		stone.free()
	return PLENTY - wizard.health.health


func test_it_is_switched_off_in_the_crypt_alone() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"crypt"] as Array[StringName], "it fights in the crypt alone")
	check_equal(FOE.min_depth, 32, "deeper than any map until the seven are turned on together")
	check_equal(FOE.most_in_room, 1, "one a room")
	check(FOE.staffs[0].staff.wind_up >= 1.0, "its line is told a second ahead (%.2f s)" % FOE.staffs[0].staff.wind_up)


## The middle one of its three is aimed: who stands still is hit by it and set alight.
func test_it_hits_who_stands_in_its_way() -> void:
	var lost: float = _sweep(Vector2(FAR, 0.0), Vector2(FAR, 0.0))
	check(lost >= 5.0, "the shot and its burn hurt (%.1f)" % lost)


## Between two of its shots there is no shot to be hit by: what burns there is the line.
func test_the_gaps_between_its_shots_burn_too() -> void:
	var lost: float = _sweep(Vector2(FAR, 0.0), Vector2(FAR, GAP))
	check(lost > 0.0, "standing between two shots (%.1f)" % lost)


func test_walking_round_its_end_is_the_answer() -> void:
	var lost: float = _sweep(Vector2(FAR, 0.0), Vector2(FAR, -110.0))
	check_equal(lost, 0.0, "a wizard who starts as it leaves walks round the end")


## Aimed at as before, the wizard steps into the gap between two shots; a pillar that stops one of the two
## takes the line between them with it.
func test_a_pillar_takes_its_part_of_the_line() -> void:
	var from := Vector2(FAR, 0.0)
	var gap := Vector2(FAR, GAP)
	var open: float = _sweep(from, gap)
	var shielded: float = _sweep(from, gap, Vector2(FAR * 0.5, 10.0))
	check(open > 0.0, "in the open the line burns there (%.1f)" % open)
	check_equal(shielded, 0.0, "the middle shot stopped by a pillar, nothing")


func test_it_stands_slumped_after_its_line() -> void:
	_world.players[0].set_local_place(Vector2(FAR, 0.0))
	var body: Actor = _foe()
	var opened: bool = false
	var since: Vector2 = Vector2.INF
	var moved: float = 0.0
	var long: float = 0.0
	var heard: Array[StringName] = []
	LookCues.clear()
	for i in int(6.0 / AiFixture.STEP):
		_world.run_all(1)
		LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: heard.append(cue))
		if body.combat.open_left(body.id) > 0.0:
			if not opened:
				since = body.position
			opened = true
			long += AiFixture.STEP
			moved = maxf(moved, body.position.distance_to(since))
		elif opened:
			break
	check(opened, "its weak moment comes")
	check(long >= 1.8, "and lasts (%.2f s)" % long)
	check_equal(heard.count(&"brand_stave_open"), 1, "and is heard once, as it begins")
	var cue := _world.registry.call("get_resource", &"cues", &"brand_stave_open") as CueBase
	check(cue != null and cue.problems().is_empty() and cue.sound == &"brand_stave_open", "by a sound cue of its own")
	check(moved < 2.0, "it stands still in it (%.1f px)" % moved)
	var plan: AttackPlan = FOE.profile.attack_plans[0]
	check_equal(plan.opening.takes, 1.5, "hits count half as much again")
