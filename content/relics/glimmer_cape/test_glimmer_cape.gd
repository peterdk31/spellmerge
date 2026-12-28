extends "res://tests/support/relic_rig.gd"
## Glimmer Cape (content/relics/glimmer_cape/; the owner, 2026-12-22: "a vanish", "Steer the glow"):
## used, its wearer fades out, its stick moves the glow where it will come back, and it recharges. How a
## body fades and its glow is steered is tests/gameplay/actor/test_steered_glow.gd.
const ID: StringName = &"glimmer_cape"
const STEP: float = 1.0 / 60.0

var _refused: Array[String] = []


func before_each() -> void:
	super()
	_refused.clear()
	_world.bus.inventory_refused.connect(func(_player: int, reason: String) -> void: _refused.append(reason))


## `count` steps of every wizard as the game steps it.
func _tick(count: int) -> void:
	for i in count:
		_world.frames.tick(STEP)
		for body in _world.wizards:
			body.tick_step(STEP)
		_world.projectiles.step(STEP)
		_world.combat.step(STEP)


func _use(body: Actor) -> void:
	_refused.clear()
	_world.bus.quick_use_requested.emit(0, body.inventory.quick_slot_of(ItemKinds.bag_of(ItemKinds.RELIC), ID))


func _left(body: Actor) -> float:
	return body.inventory.recharge_left(ItemKinds.bag_of(ItemKinds.RELIC), ID)


func test_it_is_an_active_relic_that_vanishes() -> void:
	var relic: RelicBase = _check_active_relic(ID)
	check(relic != null and relic.tier == LootTier.VERY_RARE, "a very rare relic")
	var vanish := relic.active_use.effect as VanishUse
	check(vanish != null and vanish.move.steer_speed > 0.0, "its glow is steered")
	check(vanish != null and vanish.move.glow_seconds >= 0.8 and vanish.move.glow_seconds <= 1.2, "for about a second")


func test_used_its_wearer_vanishes_and_comes_back_where_the_glow_is() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	_tick(1)
	_use(body)
	check(body.fade.is_fading() and _refused.is_empty() and _left(body) > 0.0, "it fades and recharges")
	_world.hold(0, &"move_right")
	_tick(40)
	check(body.is_gone(), "gone")
	var asked: float = _left(body)
	_use(body)
	check(_refused.size() == 1 and _left(body) == asked, "nothing is used by one that is gone")
	_tick(60)
	_world.release(0, &"move_right")
	check(body.is_present() and body.place().x > 150.0, "back where the glow went: %s" % body.place())


## The beam in its hand ends as it begins to come apart, its button held or not.
func test_its_beam_ends_as_it_vanishes() -> void:
	var body: Actor = _wizard([&"beam"], ID)
	_tick(1)
	_world.hold(0, &"staff_1")
	var burning: bool = false
	for i in 120:
		_tick_all()
		burning = _world.spells.in_hand(body.id) and not body.caster.is_winding(0)
		if burning:
			break
	check(burning, "its beam is out")
	_use(body)
	check_equal(body.fade.stage, FadeAway.Stage.OUT, "it begins to come apart")
	check(not _world.spells.in_hand(body.id), "and its beam is over")
	var back: int = 0
	while body.fade.is_fading() and back < 200:
		_tick_all()
		back += 1
		check(not _world.spells.in_hand(body.id), "none burns until it is whole (step %d)" % back)
	_world.release(0, &"staff_1")


## A step with the spells' own, for what a staff holds out.
func _tick_all() -> void:
	_world.spells.step(STEP)
	_tick(1)


func test_held_still_as_it_presses_nothing_is_spent() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	_tick(1)
	for i in 3:
		_world.combat.apply_status(-1, body, &"chill", 3.0, 50.0)
	_use(body)
	check_equal(_refused, [UseEffect.NOT_NOW] as Array[String], "frozen: refused")
	check(not body.fade.is_fading() and _left(body) == 0.0, "and it does not recharge")


func test_dropped_in_the_middle_it_comes_back_all_the_same() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	_tick(1)
	_use(body)
	_tick(30)
	check(body.is_gone() and body.inventory.take(ItemKinds.bag_of(ItemKinds.RELIC), ID), "let go while gone")
	_tick(90)
	check(body.is_present() and not body.fade.is_fading(), "back and whole")


## The things of the body it drives are what a wizard uses: possessing another, its own relic does nothing.
func test_possessing_another_body_it_does_not_vanish() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	var other: Actor = _wizard([&"bolt"], &"", 1, Vector2(60.0, 0.0))
	_tick(1)
	check(Possession.begin(body, other, 5.0) != null, "possessed")
	_world.bus.quick_use_requested.emit(0, 0)
	check(not body.fade.is_fading() and not other.fade.is_fading() and _left(body) == 0.0, "neither vanishes and nothing is spent")


## A sheep (`Polymorph`) uses no item, and none is spent; itself again, it does.
func test_a_sheep_uses_nothing() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	_tick(1)
	Polymorph.turn(body, load("res://content/spells/carriers/polymorph/sheep.tres") as PolymorphKind, 0.5)
	_tick(2)
	check_equal(ItemUses.refusal(body, ItemKinds.bag_of(ItemKinds.RELIC), ID), UseEffect.NOT_NOW, "not now")
	_use(body)
	check(_refused.size() == 1 and _left(body) == 0.0 and not body.fade.is_fading(), "refused, and nothing spent")
	_tick(40)
	_use(body)
	check(_refused.is_empty() and body.fade.is_fading(), "itself again, it vanishes")
