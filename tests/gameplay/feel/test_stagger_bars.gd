extends "res://tests/support/suite.gd"
## The stagger meters in the world (gameplay/feel/stagger_bars.gd; gameplay/combat/README.md,
## "Stagger"): a bar under a body whose meter fills, fading in over frames and easing to the meter
## (docs/STYLE.md, "Smooth"), fading out once the meter drained, then gone; none for a told meter
## (a wizard's: its panel shows it); the daze over a dazed body's head, fading in and out.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const EventsScript := preload("res://core/events/events.gd")
const StaggerBarsScript := preload("res://gameplay/feel/stagger_bars.gd")

## A frame of the drawing, in seconds.
const FRAME: float = 1.0 / 60.0

var _world: Fixture
var _bars: StaggerBarsScript


func before_each() -> void:
	_world = Fixture.new(root)
	_bars = own(StaggerBarsScript.new()) as StaggerBarsScript
	_bars.combat = _world.combat
	root.add_child(_bars)


func after_each() -> void:
	_world.free_all()


func _imp(at: Vector2) -> Actor:
	return _world.actor(at, [&"health", &"hurtbox"], Fixture.Scripted.new())


func test_a_bar_fades_in_eases_and_fades_out() -> void:
	var imp: Actor = _imp(Vector2(50.0, 50.0))
	_bars.step(FRAME)
	check_equal(_bars.count, 0, "an empty meter shows nothing")
	_world.combat.hit(EventsScript.NO_PLAYER, imp, 6.0)
	_bars.step(FRAME)
	check_equal(_bars.count, 1, "a filled meter shows a bar")
	var alpha: float = _bars.bar_alpha_of(imp.id)
	check(alpha > 0.0 and alpha < 1.0, "it fades in, not in one frame: %s" % alpha)
	var fill: float = _bars.fill_of(imp.id)
	check(fill > 0.0 and fill < _world.combat.stagger.share_of(imp.id), "its fill eases to the meter: %s" % fill)
	for i in 30:
		_bars.step(FRAME)
	check(_bars.bar_alpha_of(imp.id) > 0.95, "then it is whole")
	check(absf(_bars.fill_of(imp.id) - _world.combat.stagger.share_of(imp.id)) < 0.01, "at the meter")
	_world.run(64)
	check_equal(_world.combat.stagger.fill_of(imp.id), 0.0, "the meter drained")
	_bars.step(FRAME)
	check(_bars.count == 1 and _bars.bar_alpha_of(imp.id) > 0.5, "the bar fades out over frames")
	for i in 60:
		_bars.step(FRAME)
	check_equal(_bars.count, 0, "then it is gone")


func test_a_wizards_meter_has_no_bar_in_the_world() -> void:
	var controller := Fixture.Scripted.new()
	controller.team = ActorsScript.TEAM_WIZARDS
	controller.seat = 0
	var wizard: Actor = _world.actor(Vector2(20.0, 20.0), [&"health", &"hurtbox"], controller)
	_world.combat.hit(EventsScript.NO_PLAYER, wizard, 3.0)
	for i in 10:
		_bars.step(FRAME)
	check_equal(_bars.bar_alpha_of(wizard.id), 0.0, "its corner panel shows it, not the world")


func test_a_daze_fades_in_over_the_head_and_out_as_it_ends() -> void:
	var imp: Actor = _imp(Vector2(80.0, 80.0))
	# A body that dazes, as a boss's kind of meter.
	_world.combat.stagger.open(imp.id, &"boss", true, 50.0)
	_world.combat.stagger.fill(imp.id, _world.combat.stagger.whole_of(imp.id))
	check(_world.combat.stagger.is_dazed(imp.id), "it is dazed")
	_bars.step(FRAME)
	var daze: float = _bars.daze_alpha_of(imp.id)
	check(daze > 0.0 and daze < 1.0, "its daze fades in: %s" % daze)
	for i in 30:
		_bars.step(FRAME)
	check(_bars.daze_alpha_of(imp.id) > 0.95, "then shows whole")
	# Over all of it that is drawn: a staff stands far over what is hit of it.
	var low: float = _bars.daze_height_of(imp.id)
	imp.take_drawn(imp.seen.hurt_top() + 20.0, null)
	_bars.step(FRAME)
	check_equal(_bars.daze_height_of(imp.id), low - 20.0, "over the head of a tall body")
	_world.run(ceili(_rules().daze_seconds / Fixture.STEP) + 1)
	check(not _world.combat.stagger.is_dazed(imp.id), "the daze ended")
	_bars.step(FRAME)
	check(_bars.daze_alpha_of(imp.id) > 0.5, "and fades out over frames")
	for i in 60:
		_bars.step(FRAME)
	check_equal(_bars.count, 0, "then it is gone")


static func _rules() -> StaggerRules:
	return CombatStagger.RULES
