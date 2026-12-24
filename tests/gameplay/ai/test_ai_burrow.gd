extends "res://tests/support/suite.gd"
## An enemy with a Burrow card (the owner, 2026-12-24: enemies use the player's cards): it goes under toward its target,
## comes up under it and strikes, and one whose target burrows goes on after the moving earth.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 1)


func after_each() -> void:
	fx.free_all()


func test_it_comes_up_under_its_target() -> void:
	fx.players[0].set_local_place(Vector2(120.0, 0.0))
	var digger: Actor = fx.staffed_enemy([[&"burrow"]])
	var ups: Array[float] = []
	var casts: Array[bool] = []
	fx.bus.caster_move_finished.connect(func(caster: int, mode: StringName, at: Vector2, _tag: int, _walled: bool) -> void:
		if caster == digger.caster_number() and mode == &"burrow":
			ups.append(at.distance_to(fx.players[0].place())))
	digger.caster.cast_done.connect(func(_at: int, _origin: Vector2, _direction: Vector2) -> void: casts.append(digger.is_gone()))
	var under: int = 0
	for i in 500:
		fx.run(digger, 1)
		under += int(digger.is_gone())
		if not ups.is_empty() and not digger.fade.is_fading():
			break
	check(not ups.is_empty() and under > 5, "it burrowed (%d steps under)" % under)
	check(not ups.is_empty() and ups[0] < 34.0, "and came up near enough to strike: %s" % [ups])
	check(not casts.has(true), "it cast nothing below")


func test_it_waits_for_its_rest_between_two() -> void:
	fx.players[0].set_local_place(Vector2(120.0, 0.0))
	var digger: Actor = fx.staffed_enemy([[&"burrow"], [&"burrow"]])
	# One that never pauses after a cast, as the bots play.
	Fixture.ai(digger).brain.profile = preload("res://bench/bots/bot_profile.tres")
	var asked: Array[float] = []
	fx.bus.caster_move_requested.connect(func(caster: int, mode: StringName, _offset: Vector2, _seconds: float, _tag: int) -> void:
		if caster == digger.caster_number() and mode == &"burrow":
			asked.append(digger.fade.tired if digger.fade != null else 0.0))
	for i in 500:
		fx.run(digger, 1)
	check(asked.size() >= 2, "it burrows more than once: %d" % asked.size())
	check(asked.all(func(tired: float) -> bool: return tired <= 0.0), "never while it rests: %s" % [asked])


func test_it_goes_on_after_one_that_burrows() -> void:
	var prey: Actor = fx.players[0]
	prey.set_local_place(Vector2(120.0, 0.0))
	var hunter: Actor = fx.staffed_enemy([[&"bolt"]])
	fx.run(hunter, 60)
	check_equal(Fixture.ai(hunter).brain.target, prey, "it is after the wizard")
	fx.bus.caster_move_requested.emit(prey.caster_number(), &"burrow", Vector2(240.0, 0.0), 1.6, SpellTag.make(prey.caster_number(), 0, 0, 0))
	for i in 12:
		prey.tick_step(Fixture.STEP)
		fx.run(hunter, 1)
	check(prey.is_gone(), "the wizard is under")
	check_equal(Fixture.ai(hunter).brain.target, prey, "and it still knows where")
