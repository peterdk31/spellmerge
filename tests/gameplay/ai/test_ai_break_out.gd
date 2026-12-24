extends "res://tests/support/suite.gd"
## An AI shut in by a bell (content/spells/carriers/bell/) beats its way out from inside
## (gameplay/ai/behaviours/break_out.gd; asked for with the card, 2026-12-24), and leaves a bell alone
## that does not shut it in, or that its target is in with it.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

const AT := Vector2(200.0, 200.0)
const RADIUS: float = 26.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root)
	fx.projectiles.set_bounds(Rect2(0.0, 0.0, 800.0, 400.0))


func after_each() -> void:
	fx.free_all()


func _walk(body: Actor, count: int) -> void:
	for i in count:
		body.step(Fixture.STEP)
		body.move(Fixture.STEP)
		fx.combat.step(Fixture.STEP)
		fx.projectiles.step(Fixture.STEP)
		fx.spells.call("step", Fixture.STEP)
		fx.board.step(Fixture.STEP)


## A round wall as a bell's stands at `at`; its slot.
func _bell(at: Vector2) -> int:
	var slot: int = fx.projectiles.spawn(0, at, Vector2.ZERO, 30.0, RADIUS, 0, 0, 0, fx.projectiles.MOTION_STILL)
	check(fx.projectiles.set_round_solid(slot, SpellLimits.BELL_RIM), "a round wall stands")
	fx.projectiles.step(Fixture.STEP)
	return slot


func _runs(brain: AIBrain) -> String:
	return brain.behaviour.name() if brain.behaviour != null else ""


func test_shut_in_it_strikes_the_wall_from_inside() -> void:
	for card: StringName in [&"bolt", &"katana", &"beam"]:
		fx.players[0].set_local_place(AT + Vector2(120.0, 0.0))
		var body: Actor = fx.staffed_enemy([[card]], AT)
		var slot: int = _bell(AT)
		var struck: int = 0
		var steps: int = 0
		while struck == 0 and steps < int(3.0 / Fixture.STEP):
			_walk(body, 1)
			steps += 1
			struck = fx.projectiles.take_struck(slot)
		check_equal(struck, fx.projectiles.STRUCK_INSIDE, "%s: it strikes the bell from inside" % card)
		check(Fixture.ai(body).brain.shut_in > 0.0, "%s: knowing it is shut in" % card)
		fx.free_all()
		fx = Fixture.new(root)
		fx.projectiles.set_bounds(Rect2(0.0, 0.0, 800.0, 400.0))


func test_it_minds_no_bell_it_is_not_shut_in() -> void:
	fx.players[0].set_local_place(AT + Vector2(200.0, 0.0))
	var body: Actor = fx.staffed_enemy([[&"bolt"]], AT)
	_bell(AT + Vector2(80.0, 0.0))
	_walk(body, 30)
	var brain: AIBrain = Fixture.ai(body).brain
	check_equal(brain.shut_in, 0.0, "a bell in its way does not shut it in")
	check(_runs(brain) != "break_out", "it goes round, as round any wall (%s)" % _runs(brain))


func test_with_its_target_in_there_it_fights() -> void:
	fx.players[0].set_local_place(AT + Vector2(9.0, 0.0))
	var body: Actor = fx.staffed_enemy([[&"bolt"]], AT - Vector2(9.0, 0.0))
	_bell(AT)
	_walk(body, 2)
	var brain: AIBrain = Fixture.ai(body).brain
	check(brain.shut_in > 0.0, "it is shut in")
	check(_runs(brain) != "break_out", "with a foe to fight (%s)" % _runs(brain))


## Another bell on itself, or one onto its target from above, strikes no wall.
func test_a_bell_of_its_own_lets_it_out_of_none() -> void:
	for cards: Array in [[&"bell"], [&"homing", &"bell"]]:
		fx.players[0].set_local_place(AT + Vector2(70.0, 0.0))
		var body: Actor = fx.staffed_enemy([cards], AT)
		_bell(AT)
		_walk(body, 30)
		var brain: AIBrain = Fixture.ai(body).brain
		check(brain.shut_in > 0.0, "%s: it is shut in" % [cards])
		check(_runs(brain) != "break_out", "%s: nothing to strike it with (%s)" % [cards, _runs(brain)])
		fx.free_all()
		fx = Fixture.new(root)
		fx.projectiles.set_bounds(Rect2(0.0, 0.0, 800.0, 400.0))


## Under fire it covers itself with a bell; with nothing coming it casts none, however near its target is.
func test_it_covers_itself_with_a_bell_only_under_fire() -> void:
	for fire: bool in [false, true]:
		fx.players[0].set_local_place(AT + Vector2(20.0, 0.0))
		var body: Actor = fx.staffed_enemy([[&"bell"]], AT)
		var cast: bool = false
		for n in 120:
			if fire and n % 20 == 0:
				fx.projectiles.spawn(fx.players[0].id, body.place() + Vector2(90.0, 0.0), Vector2(-200.0, 0.0), 2.0, 4.0)
			_walk(body, 1)
			cast = cast or CarrierBell.of(fx.spells).bell_count() > 0
		check_equal(cast, fire, "a bell when shots come: %s" % fire)
		fx.free_all()
		fx = Fixture.new(root)
		fx.projectiles.set_bounds(Rect2(0.0, 0.0, 800.0, 400.0))
