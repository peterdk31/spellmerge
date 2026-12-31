extends "res://tests/support/suite.gd"
## The Shepherd, the one enemy that turns players into sheep (the owner, 2026-12-28), by its own data: it gathers wool
## for a second, throws a slow ball that may be walked out of, waits longer than a sheep lasts, holds its fire a moment
## after it has turned somebody, and its hook draws in whom it strikes. Several take turns.
const StaffKit := preload("res://tests/support/staff_kit.gd")
const AiFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const Fight := preload("res://gameplay/ai/behaviours/fight.gd")
const SHEPHERD: EnemyBase = preload("res://content/enemies/shepherd/shepherd.tres")
const SHEEP: PolymorphKind = preload("res://content/spells/carriers/polymorph/sheep.tres")
const TOUGH: float = 100000.0
## The hands its hook and its wool are on.
const HOOK: int = 0
const WOOL: int = 1

var _world: AiFixture


func before_each() -> void:
	_world = AiFixture.new(root)
	_wizard().health.max_health = TOUGH
	_wizard().health.health = TOUGH


func after_each() -> void:
	_world.free_all()


func _wizard() -> Actor:
	return _world.players[0]


func _shepherd(at: Vector2) -> Actor:
	var body: Actor = _world.enemy(SHEPHERD.scene, SHEPHERD, at)
	AiFixture.ai(body).profile = SHEPHERD.profile
	AiFixture.ai(body).started(body)
	body.health.max_health = TOUGH
	body.health.health = TOUGH
	return body


func test_it_belongs_to_no_place_and_holds_the_wool() -> void:
	check_equal(SHEPHERD.problems(), PackedStringArray(), "its data is sound")
	check(SHEPHERD.biomes.is_empty() and SHEPHERD.wanders != null, "it comes in any place, by its own rule")
	var body: Actor = _shepherd(Vector2(100.0, 60.0))
	check_equal(body.caster.cards_of(WOOL), [&"slow", &"faster", &"polymorph"] as Array[StringName], "its wool")
	check_equal(body.caster.levels_of(WOOL).count(CardLevels.FIRST), body.caster.levels_of(WOOL).size(), "its cards are of the first level: 3 seconds")
	check(body.caster.cards_of(HOOK).has(&"reel"), "its hook")


## Two throws apart by more than a sheep lasts, each after a second of wool, and never at once.
func test_its_throws_are_told_and_far_apart() -> void:
	_wizard().set_local_place(Vector2(230.0, 100.0))
	var body: Actor = _shepherd(Vector2(100.0, 100.0))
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
	var body: Actor = _shepherd(Vector2(100.0, 100.0))
	var speed: float = 1.0
	for id: StringName in SHEPHERD.staffs[WOOL].cards:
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


## Its wool and its hook are shots like any enemy's: broken in the air (the Singing Glass, `BreakShotsUse`), neither
## strikes, turns or draws in the one it flew at; left alone, both do.
func test_its_wool_and_its_hook_break_as_any_shot() -> void:
	for hand: int in [HOOK, WOOL]:
		check(_throw_lands(hand, false), "hand %d: left alone, it strikes" % hand)
		check(not _throw_lands(hand, true), "hand %d: broken, it does not" % hand)


## Whether the first throw of `hand` does anything to a wizard who stands in its way, `broken` in the air or not.
func _throw_lands(hand: int, broken: bool) -> bool:
	after_each()
	before_each()
	var stands := Vector2(200.0, 100.0)
	_wizard().set_local_place(stands)
	var body: Actor = _shepherd(Vector2(100.0, 100.0))
	var other: int = WOOL if hand == HOOK else HOOK
	for tick in roundi(30.0 / AiFixture.STEP):
		_world.run_all(1)
		_wizard().set_local_place(stands)
		body.caster.cancel_wind(other)
		if _world.projectiles.get_count() > 0:
			break
	check(_world.projectiles.get_count() > 0, "hand %d: a shot flies" % hand)
	if broken:
		_world.spells.break_shots(Rect2(-1000.0, -1000.0, 3000.0, 3000.0), _wizard().team(), null, stands)
		check_equal(_world.projectiles.get_count(), 0, "hand %d: gone at once" % hand)
	for tick in roundi(4.0 / AiFixture.STEP):
		# (Nothing more is thrown.)
		body.caster.cancel_winds()
		_world.run_all(1)
		if _wizard().is_polymorphed() or _wizard().health.health < TOUGH:
			return true
	return false


## What a wizard turns costs the wizard nothing, and a foe that turned a foe is not held either.
func test_only_a_foe_that_turned_a_player_rests() -> void:
	var body: Actor = _shepherd(Vector2(100.0, 100.0))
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


## A wizard who starts to walk aside as the wool begins is missed from near and far, one that something chilled too, and
## one frozen just then, who walks once thawed.
func test_a_chilled_wizard_walks_out_of_its_way() -> void:
	var frost: Resource = _world.registry.get_resource(&"spells", &"frost")
	var chilled: float = 1.0 - float(frost.get(&"status_strength")) / 100.0
	check(chilled < 1.0, "a chill slows")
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
	var body: Actor = _shepherd(stands)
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
	var compiled: CompiledStaff = StaffKit.foes_staff(_world.spells, SHEPHERD.staffs[WOOL].cards, SHEPHERD.staffs[WOOL].staff)
	var spell: CompiledSpell = compiled.casts[0].group.spells[0]
	check(spell.hit.turns_into != null, "the ball")
	check_equal(spell.homing_range, 0.0, "it homes on nobody")


## The wool in its hook goes as the ball leaves, grows back little by little, and is whole again before the next.
func test_its_hook_shows_its_wool() -> void:
	_wizard().set_local_place(Vector2(230.0, 100.0))
	var body: Actor = _shepherd(Vector2(100.0, 100.0))
	var wool := body.get_node(^"Sprite/Hook/Wool") as MomentPart
	_world.run_all(30)
	check(wool.visible and wool.scale.x > 0.99, "there from the start")
	var was: bool = false
	var emptied: bool = false
	var last: float = 0.0
	var most_step: float = 0.0
	for tick in roundi(40.0 / AiFixture.STEP):
		_world.run_all(1)
		_wizard().set_local_place(Vector2(230.0, 100.0))
		if _wizard().polymorph != null:
			_wizard().polymorph.drop()
		var winds: bool = body.caster.is_winding(WOOL)
		var size: float = wool.scale.x if wool.visible else 0.0
		if emptied:
			most_step = maxf(most_step, size - last)
			if winds and not was:
				check(size > 0.99, "whole before it winds up again (%.2f)" % size)
				check(most_step < 0.05, "and grown back with no jump (%.3f in a step)" % most_step)
				return
		elif not wool.visible and not winds:
			emptied = true
		last = size
		was = winds
	check(false, "its hook emptied and it threw again (emptied: %s)" % emptied)


## Struck by its hook, a wizard is drawn to its feet.
func test_its_hook_draws_in_whom_it_strikes() -> void:
	_wizard().set_local_place(Vector2(210.0, 100.0))
	var body: Actor = _shepherd(Vector2(100.0, 100.0))
	body.mover.speed = 0.0
	for tick in roundi(12.0 / AiFixture.STEP):
		_world.run_all(1)
		_wizard().tick_step(AiFixture.STEP)
		if _wizard().polymorph != null:
			_wizard().polymorph.drop()
		if _wizard().position.distance_to(body.position) < 60.0:
			return
	check(false, "never drawn in (%.0f px off)" % _wizard().position.distance_to(body.position))


## Three of them round one who stands still: only one gathers wool at a time, none while the wizard is a sheep, and the
## wizard is itself for longer between two turns than a throw is told.
func test_several_take_turns() -> void:
	_wizard().set_local_place(Vector2(200.0, 100.0))
	var flock: Array[Actor] = [_shepherd(Vector2(100.0, 40.0)), _shepherd(Vector2(100.0, 160.0)), _shepherd(Vector2(300.0, 100.0))]
	var was: bool = false
	var free: float = INF
	var turns: int = 0
	var sheep: int = 0
	var steps: int = roundi(60.0 / AiFixture.STEP)
	var began: PackedByteArray = [0, 0, 0]
	for tick in steps:
		_world.run_all(1)
		_wizard().tick_step(AiFixture.STEP)
		_wizard().set_local_place(Vector2(200.0, 100.0))
		var turned: bool = _wizard().is_polymorphed()
		var winding: int = 0
		for n in flock.size():
			var winds: bool = flock[n].caster.is_winding(WOOL)
			winding += int(winds)
			if winds and began[n] == 0:
				check(not was, "none begins while the wizard is a sheep")
			began[n] = int(winds)
		check(winding <= 1, "one at a time")
		if turned:
			sheep += 1
			if not was:
				turns += 1
				check(free >= 2.0, "itself for %.1f s in between" % free)
			free = 0.0
		else:
			free += AiFixture.STEP
		was = turned
	check(turns >= 4, "they do turn who never moves (%d times)" % turns)
	check(float(sheep) / float(steps) < 0.6, "%d%% of the time a sheep" % roundi(100.0 * float(sheep) / float(steps)))


## Two that planned their wool at the same moment, before either began: only the first to press winds it up.
func test_two_that_planned_together_do_not_throw_together() -> void:
	_wizard().set_local_place(Vector2(200.0, 100.0))
	var two: Array[Actor] = [_shepherd(Vector2(100.0, 40.0)), _shepherd(Vector2(100.0, 160.0))]
	var wound: bool = false
	for tick in roundi(20.0 / AiFixture.STEP):
		# Whatever each decided, it now plans its wool.
		for body in two:
			var brain: AIBrain = (body.controller as AIController).brain
			if brain.state == AIBrain.State.CHASE and brain.plan_target == null:
				brain.plan_staff = WOOL
		_world.run_all(1)
		var winding: int = two.reduce(func(sum: int, body: Actor) -> int: return sum + int(body.caster.is_winding(WOOL)), 0)
		check(winding <= 1, "one at a time")
		wound = wound or winding == 1
		if winding > 1:
			return
	check(wound, "and one does wind it up")
