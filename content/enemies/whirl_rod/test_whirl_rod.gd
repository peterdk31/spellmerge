extends "res://tests/support/suite.gd"
## The Whirl Rod (docs/milestones/crypt-enemies.md): it throws the wheel off its head, which rolls at you and
## then along the wall. The answer is to step aside; after the throw it stands open.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FOE: EnemyBase = preload("res://content/enemies/whirl_rod/whirl_rod.tres")
const PLENTY: float = 10000.0
## Where the wizard stands, and where it steps as the wheel comes.
const AT := Vector2(110.0, 0.0)

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)
	_world.players[0].health.max_health = PLENTY
	_world.players[0].health.health = PLENTY


func after_each() -> void:
	_world.free_all()


func _foe(at: Vector2 = Vector2.ZERO) -> Actor:
	# Its own profile, and before it is added: the brain reads it then.
	return _world.enemy(FOE.scene, FOE, at, func(body: Actor) -> void: AiFixture.ai(body).profile = FOE.profile)


func _saws() -> int:
	var view := SawView.new()
	CarrierSaw.of(_world.spells).read_view(view)
	return view.discs


func test_it_is_the_crypts_and_not_met_yet() -> void:
	check_equal(FOE.problems(), PackedStringArray(), "its data is sound")
	check_equal(FOE.biomes, [&"crypt"] as Array[StringName], "it fights in the crypt alone")
	check_equal(FOE.min_depth, 32, "switched off until all seven are in")
	check(FOE.shows_lanes, "the lane its wheel rolls along is marked")
	check_equal(FOE.contact_damage, 0, "it hurts by its wheel alone")
	var opening: AttackOpening = FOE.profile.attack_plans[0].opening
	check(opening.seconds >= 2.0 and opening.takes > 1.0, "a weak moment worth taking")


## The trick: one wheel, which cuts who stands in its way, and then the rod stands open.
func test_its_wheel_cuts_who_stands_and_then_it_is_open() -> void:
	_world.players[0].set_local_place(AT)
	var body: Actor = _foe()
	var casts: Array[int] = [0]
	body.caster.cast_done.connect(func(_at: int, _origin: Vector2, _way: Vector2) -> void: casts[0] += 1)
	var open: int = 0
	var most: int = 0
	var hurt_open: float = 0.0
	for i in int(6.0 / AiFixture.STEP):
		_world.players[0].set_place(AT)
		_world.run_all(1)
		most = maxi(most, _saws())
		if AiFixture.ai(body).opens_by() == FOE.profile.attack_plans[0].opening.cue:
			if open == 0:
				var before: float = body.health.health
				_world.combat.hit(_world.players[0].id, body, 4.0)
				hurt_open = before - body.health.health
			open += 1
	check(casts[0] >= 1, "it throws")
	check_equal(most, 1, "one wheel, never a second while one rolls")
	check(_world.players[0].health.health < PLENTY, "who stands still is cut")
	check(open * AiFixture.STEP >= 2.0, "open %.1f s" % (open * AiFixture.STEP))
	check(hurt_open > 4.0, "and a hit counts for more then (%.1f of 4)" % hurt_open)


## The answer: who steps out of its lane once it stops aiming is not cut by its first roll out.
func test_who_steps_aside_is_missed() -> void:
	_world.players[0].set_local_place(AT)
	var body: Actor = _foe()
	var cast: Array[bool] = [false]
	body.caster.cast_done.connect(func(_at: int, _origin: Vector2, _way: Vector2) -> void: cast[0] = true)
	var since: int = 0
	var at: Vector2 = AT
	for i in int(5.0 / AiFixture.STEP):
		if cast[0]:
			since += 1
			# Aside at a wizard's walk, as the wheel leaves.
			at.y = minf(at.y + 90.0 * AiFixture.STEP, 60.0)
		_world.players[0].set_place(at)
		_world.run_all(1)
		if since * AiFixture.STEP >= 1.0:
			break
	check(cast[0], "it threw")
	check_equal(_world.players[0].health.health, PLENTY, "not cut")


## It winds up no second wheel until the first is gone, and its head is bare meanwhile.
func test_it_waits_for_its_wheel() -> void:
	_world.players[0].set_local_place(AT)
	var body: Actor = _foe()
	var wheel := body.get_node(^"Sprite/Wheel") as CanvasItem
	var throws: int = 0
	var early: int = 0
	var bare: int = 0
	var rolled: int = 0
	var was: int = 0
	var winding: bool = false
	for i in int(25.0 / AiFixture.STEP):
		_world.players[0].set_place(AT)
		_world.run_all(1)
		var saws: int = _saws()
		throws += 1 if saws > was else 0
		was = saws
		var winds: bool = body.seen.is_telegraphing()
		early += 1 if winds and not winding and saws > 0 else 0
		winding = winds
		# (Its head a moment after the throw, as the wheel has left it, and while the disc rolls whole.)
		rolled = rolled + 1 if saws > 0 else 0
		if rolled * AiFixture.STEP > 0.25 and rolled * AiFixture.STEP < 3.0:
			bare += 1 if wheel.visible else 0
	check(throws >= 4, "%d throws in 25 s" % throws)
	check_equal(early, 0, "it never winds up with its wheel still out")
	check_equal(bare, 0, "and its head is bare while the wheel rolls")


## Three in one room keep their own wheels: no more than one each.
func test_three_throw_one_wheel_each() -> void:
	_world.players[0].set_local_place(AT)
	for y: float in [-60.0, 0.0, 60.0]:
		_foe(Vector2(0.0, y))
	var most: int = 0
	for i in int(20.0 / AiFixture.STEP):
		_world.players[0].set_place(AT)
		_world.run_all(1)
		most = maxi(most, _saws())
	check(most >= 2 and most <= 3, "%d wheels at once at most" % most)


## The moment to strike is heard: its stance asks for the opening's cue, once an opening, and the cue has a sound.
func test_its_opening_is_heard() -> void:
	LookCues.clear()
	var wanted: StringName = FOE.profile.attack_plans[0].opening.cue
	var heard: Array[StringName] = []
	_world.players[0].set_local_place(AT)
	var body: Actor = _foe()
	var openings: int = 0
	var open: bool = false
	for i in int(9.0 / AiFixture.STEP):
		_world.players[0].set_place(AT)
		_world.run_all(1)
		LookCues.play(func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: heard.append(cue))
		var now: bool = AiFixture.ai(body).opens_by() != &""
		openings += 1 if now and not open else 0
		open = now
	LookCues.clear()
	check(openings >= 1, "it opens")
	check_equal(heard.count(wanted), openings, "a cue for each opening")
	var shown: CueBase = _world.registry.call("get_resource", &"cues", wanted) as CueBase
	check(shown != null and _world.registry.call("get_sound", shown.sound) != null, "its cue has a sound")
