extends "res://tests/support/suite.gd"
## An AI with a slam (a Hammer) knows where its blow comes down (`CastSense.strikes_at`; gameplay/ai/README.md):
## it stands where that is its target, and swings at nobody who stands nearer than the blow lands.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const PLENTY: float = 100000.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 1)


func after_each() -> void:
	fx.free_all()


## A foe with a Hammer and a pressing profile, `distance` px off a wizard with plenty of health.
func _foe(distance: float, cards: Array = [&"hammer"]) -> Actor:
	fx.players[0].health.max_health = PLENTY
	fx.players[0].health.health = PLENTY
	fx.players[0].set_local_place(Vector2(distance, 0.0))
	return fx.staffed_enemy([cards], Vector2.ZERO, preload("res://content/enemies/profiles/bearer.tres"))


## Its swings in `frames` steps at a wizard who stands still, and how many of them struck (x, y); with `held`,
## the wizard keeps that far off it wherever it goes.
func _swings(foe: Actor, frames: int, held: float = 0.0) -> Vector2i:
	var wizard: Actor = fx.players[0]
	var made: Array[int] = [0]
	foe.caster.cast_done.connect(func(_at: int, _origin: Vector2, _way: Vector2) -> void: made[0] += 1)
	var struck: int = 0
	var before: float = wizard.health.health
	for i in frames:
		if held > 0.0:
			wizard.set_place(foe.place() + Vector2(held, 0.0))
		fx.run_all(1)
		if wizard.health.health < before:
			struck += 1
		before = wizard.health.health
	return Vector2i(made[0], struck)


func test_it_stands_where_its_blow_lands_on_its_target() -> void:
	for distance: float in [6.0, 20.0, 120.0]:
		fx.free_all()
		fx = Fixture.new(root, 1)
		var swings: Vector2i = _swings(_foe(distance), 900)
		check(swings.x >= 3, "from %.0f px it swings (%d)" % [distance, swings.x])
		check(swings.y >= swings.x - 1, "and strikes who stands still: %d of %d" % [swings.y, swings.x])


func test_it_swings_at_nobody_nearer_than_its_blow_lands() -> void:
	check_equal(_swings(_foe(12.0), 600, 12.0).x, 0, "12 px off, its blow would come down behind them")


## One whose burst reaches back to its feet swings at who is that near, and does not back away from them.
func test_a_burst_that_reaches_who_is_near_is_swung() -> void:
	var foe: Actor = _foe(12.0, [&"on_expire", &"hammer", &"nova", &"slow", &"bolt"])
	check(_swings(foe, 600, 12.0).x >= 3, "it swings")
	check((Fixture.ai(foe).brain as AIBrain).band_min < 12.0, "and stays (%s)" % (Fixture.ai(foe).brain as AIBrain).band_min)


## A blow that carries something to where it lands is judged by the same rule.
func test_what_it_carries_does_not_make_it_reach_nearer() -> void:
	var foe: Actor = _foe(12.0, [&"on_expire", &"hammer", &"rune"])
	check_equal(_swings(foe, 600, 12.0).x, 0, "12 px off, both would come down behind them")
