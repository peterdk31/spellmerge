extends "res://tests/support/suite.gd"
## The Rime Crook as the elite that turns players into sheep (the owner, 2026-12-27: "Yes, a few elites"), by its own
## data: only an elite that holds its `elite_staff` does; it gathers wool for a second, throws a slow ball that may be
## walked out of, waits longer than a sheep lasts, and holds its fire a moment after it has turned somebody.
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const Fight := preload("res://gameplay/ai/behaviours/fight.gd")
const CROOK: EnemyBase = preload("res://content/enemies/rime_crook/rime_crook.tres")
const SHEEP: PolymorphKind = preload("res://content/spells/carriers/polymorph/sheep.tres")
const TOUGH: float = 100000.0
## The hand its wool is on: after its own two staffs.
const WOOL: int = 2

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)
	_wizard().health.max_health = TOUGH
	_wizard().health.health = TOUGH


func after_each() -> void:
	_world.free_all()


func _wizard() -> Actor:
	return _world.players[0]


func _crook(at: Vector2, holds: bool = true) -> Actor:
	var body: Actor = _world.enemy(CROOK.scene, CROOK, at, func(made: Actor) -> void:
		made.elite_card = &"bigger"
		made.has_elite_staff = holds)
	AiFixture.ai(body).profile = CROOK.profile
	AiFixture.ai(body).started(body)
	body.health.max_health = TOUGH
	body.health.health = TOUGH
	return body


func test_only_an_elite_given_it_holds_the_wool() -> void:
	check_equal(CROOK.problems(), PackedStringArray(), "its data is sound")
	var with: Actor = _crook(Vector2(100.0, 60.0))
	var without: Actor = _crook(Vector2(100.0, 140.0), false)
	check_equal(with.caster.cards_of(WOOL), [&"slow", &"faster", &"polymorph"] as Array[StringName], "after its own two")
	check(not without.caster.has_staff(WOOL), "an elite without it has its own two")
	check_equal(with.caster.levels_of(WOOL).count(CardLevels.FIRST), with.caster.levels_of(WOOL).size(), "its cards are of the first level: 3 seconds")
	check_equal(with.caster.cards_of(0)[0], &"bigger", "its elite card is on its own first staff still")


## Two throws apart by more than a sheep lasts, each after a second of wool, and never at once.
func test_its_throws_are_told_and_far_apart() -> void:
	_wizard().set_local_place(Vector2(230.0, 100.0))
	var body: Actor = _crook(Vector2(100.0, 100.0))
	var begins: Array[float] = []
	var leaves: Array[float] = []
	var was: bool = false
	for tick in roundi(60.0 / AiFixture.STEP):
		_world.run_all(1)
		_wizard().set_local_place(Vector2(230.0, 100.0))
		if _wizard().polymorph != null:
			_wizard().polymorph.drop()
		var winds: bool = body.caster.is_winding(WOOL)
		if winds != was:
			(begins if winds else leaves).append(float(tick) * AiFixture.STEP)
		was = winds
	check(leaves.size() >= 3, "it throws, and again (%d in a minute)" % leaves.size())
	check(begins[0] >= 2.5 and begins[0] < 6.0, "not as the fight begins, and soon after (%.1f s)" % begins[0])
	check(leaves[0] - begins[0] >= 1.0, "a second and more of wool first (%.2f s)" % (leaves[0] - begins[0]))
	for n in range(1, leaves.size()):
		check(leaves[n] - leaves[n - 1] > 9.0, "three times what a sheep lasts between two throws (%.1f s)" % (leaves[n] - leaves[n - 1]))


func test_its_ball_is_slower_than_a_wizard_and_turns_who_stands() -> void:
	_wizard().set_local_place(Vector2(200.0, 100.0))
	var body: Actor = _crook(Vector2(100.0, 100.0))
	var speed: float = 1.0
	for id: StringName in CROOK.elite_staff.cards:
		var card: Resource = _world.registry.get_resource(&"spells", id)
		speed *= (card as CarrierCard).speed if card is CarrierCard else (card as ModifierBase).speed_mult
	check(speed < _wizard().mover.speed, "its ball flies slower (%.0f) than a wizard walks (%.0f)" % [speed, _wizard().mover.speed])
	var turned: bool = false
	for tick in roundi(30.0 / AiFixture.STEP):
		_world.run_all(1)
		_wizard().set_local_place(Vector2(200.0, 100.0))
		if _wizard().is_polymorphed():
			turned = true
			check(absf(_wizard().polymorph.seconds - 3.0) < 0.1, "for 3 seconds (%.2f)" % _wizard().polymorph.seconds)
			break
	check(turned, "who stands still is turned")
	check(body.caster.rests() and body.holds_casts(), "and the one that did it holds its fire")
	for tick in roundi(1.25 / AiFixture.STEP):
		_world.run_all(1)
		check(not body.caster.is_casting(), "winding up nothing")
	_world.run_all(roundi(0.5 / AiFixture.STEP))
	check(not body.caster.rests(), "a moment only")


## What a wizard turns costs the wizard nothing, and a foe that turned a foe is not held either.
func test_only_a_foe_that_turned_a_player_rests() -> void:
	var body: Actor = _crook(Vector2(100.0, 100.0))
	Polymorph.spare(body, _wizard(), SHEEP)
	check(not _wizard().caster.rests(), "a wizard that turned a foe casts on")
	Polymorph.spare(body, body, SHEEP)
	check(not body.caster.rests(), "nor a foe among foes")
	Polymorph.spare(_wizard(), body, SHEEP)
	check(body.caster.rests(), "a foe that turned a wizard rests")


## Its wool goes before a cast that only hurts, but not at one that is a sheep already.
func test_it_would_rather_turn_who_is_no_sheep_yet() -> void:
	var most: float = Fight.READY + 0.35
	check(Fight.turning_worth(Fight.READY, _wizard()) > most, "before the hardest hit")
	Polymorph.turn(_wizard(), SHEEP, 3.0)
	check(Fight.turning_worth(Fight.READY, _wizard()) < Fight.READY, "after the lightest, at a sheep")


## It chills, too: a wizard who starts to walk aside as the wool begins is missed from near and far, at its own chill
## and at twice that, and one frozen just then, who walks once thawed.
func test_a_chilled_wizard_walks_out_of_its_way() -> void:
	var frost: Resource = _world.registry.get_resource(&"spells", &"frost")
	var chilled: float = 1.0 - float(frost.get(&"status_strength")) / 100.0
	check(chilled < 1.0, "it chills")
	for far: float in [30.0, 80.0, 160.0]:
		check(not _hits_a_walker(far, chilled, 0.0), "chilled, %.0f px off" % far)
		check(not _hits_a_walker(far, 0.2, 0.0), "chilled to the bone, %.0f px off" % far)
		check(not _hits_a_walker(far, 1.0, CombatScript.FREEZE_TIME), "frozen, %.0f px off" % far)


## Whether its throw turns a wizard `far` px off who walks aside at `pace` of their own from `after` seconds into the wool.
func _hits_a_walker(far: float, pace: float, after: float) -> bool:
	after_each()
	before_each()
	var stands := Vector2(100.0, 300.0)
	var from: Vector2 = stands + Vector2(far, 0.0)
	var body: Actor = _crook(stands)
	var began: int = -1
	for tick in roundi(20.0 / AiFixture.STEP):
		_world.run_all(1)
		body.set_local_place(stands)
		if began < 0:
			_wizard().set_local_place(from)
			if _wizard().polymorph != null:
				_wizard().polymorph.drop()
			if body.caster.is_winding(WOOL):
				began = tick
			continue
		if _wizard().is_polymorphed():
			return true
		var gone: float = float(tick - began) * AiFixture.STEP
		if gone > 5.5:
			return false
		_wizard().velocity = Vector2(0.0, _wizard().mover.speed * pace) if gone >= after else Vector2.ZERO
		_wizard().set_local_place(_wizard().position + _wizard().velocity * AiFixture.STEP)
	check(false, "it threw nothing")
	return true


## Its ball flies straight: it follows nobody.
func test_its_ball_does_not_home() -> void:
	var compiled := _world.spells.compile_staff(CROOK.elite_staff.cards, CROOK.elite_staff.staff) as CompiledStaff
	var spell: CompiledSpell = compiled.casts[0].group.spells[0]
	check(spell.hit.turns_into != null, "the ball")
	check_equal(spell.homing_range, 0.0, "it homes on nobody")
