extends "res://tests/support/suite.gd"
## The Reel card's lines (gameplay/feel/reel_lines.gd): one on each body on its way in, from it to its caster, in
## the spell's colour, fading in and out over frames; attached to Combat's view or detached.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ReelLinesScript := preload("res://gameplay/feel/reel_lines.gd")
const FRAME: float = 1.0 / 60.0

var _world: Fixture
var _lines: ReelLinesScript


func before_each() -> void:
	_world = Fixture.new(root)
	_lines = own(ReelLinesScript.new()) as ReelLinesScript
	_lines.combat = _world.combat
	_lines.bind(_world.combat.events)
	root.add_child(_lines)


func after_each() -> void:
	_world.free_all()


func _body(at: Vector2) -> Actor:
	return _world.actor(at, [&"health", &"hurtbox", &"mover"], Fixture.Scripted.new())


func test_a_line_comes_with_the_draw_and_fades_after_it() -> void:
	var caster: Actor = _body(Vector2(50.0, 50.0))
	var foe: Actor = _body(Vector2(250.0, 50.0))
	_lines.step(FRAME)
	check_equal(_lines.count, 0, "nobody is drawn in")
	_world.combat.events.reel_requested.emit(caster.id, foe, 1.0, Color.RED, 0)
	check(_world.combat.reels.holds(foe.id), "on its way")
	_lines.step(FRAME)
	var first: float = _lines.alpha_of(foe.id)
	check(_lines.count == 1 and first > 0.0 and first < 1.0, "its line fades in: %s" % first)
	check_equal(_lines._color[foe.id], Color.RED, "in the spell's colour")
	var ends: PackedVector2Array = _lines.ends_of(foe.id)
	check(ends[0].x > 200.0 and ends[1].x < 100.0, "from the body to its caster: %s" % ends)
	for i in 30:
		_lines.step(FRAME)
	check(_lines.alpha_of(foe.id) > 0.95, "then it is whole")
	_world.combat._drop_reel(foe.id)
	_lines.step(FRAME)
	check(_lines.count == 1 and _lines.alpha_of(foe.id) > 0.5, "let go, it fades over frames")
	for i in 40:
		_lines.step(FRAME)
	check_equal(_lines.count, 0, "then it is gone")


func test_another_caster_takes_the_line_over_without_a_jump() -> void:
	var first: Actor = _body(Vector2(50.0, 50.0))
	var second: Actor = _body(Vector2(250.0, 250.0))
	var foe: Actor = _body(Vector2(250.0, 50.0))
	_world.combat.events.reel_requested.emit(first.id, foe, 1.0, Color.RED, 0)
	for i in 30:
		_lines.step(FRAME)
	var before: Vector2 = _lines.ends_of(foe.id)[1]
	_world.combat.events.reel_requested.emit(second.id, foe, 1.0, Color.BLUE, 0)
	check_equal(_world.combat.reels.count, 1, "one body on its way still")
	_lines.step(FRAME)
	var after: Vector2 = _lines.ends_of(foe.id)[1]
	check(after != before and after.distance_to(before) < 100.0, "its far end slides over: %s to %s" % [before, after])
	check(_lines._color[foe.id].r > 0.5, "and its colour turns")
	for i in 60:
		_lines.step(FRAME)
	check(_lines.ends_of(foe.id)[1].distance_to(second.muzzle_position()) < 2.0, "to the staff that draws it now")
	check(_lines._color[foe.id].is_equal_approx(Color.BLUE), "in its colour")
	_world.combat.unregister_actor(second)
	check(_world.combat.reels.count == 0 and not _world.combat.reels.holds(foe.id), "a caster that is gone lets go")


func test_a_body_that_hooks_draws_its_own_line() -> void:
	var caster: Actor = _body(Vector2(50.0, 50.0))
	var foe: Actor = _body(Vector2(250.0, 50.0))
	caster.hooks = own(Hooks.new()) as Hooks
	caster.hooks.states[1] = Hooks.State.TOWS
	caster.hooks.who[1] = foe.id
	_world.combat.events.reel_requested.emit(caster.id, foe, 1.0, Color.RED, 0)
	_lines.step(FRAME)
	check_equal(_lines.count, 0, "its hook holds the foe: no second line")
	caster.hooks.states[1] = Hooks.State.NONE
	_lines.step(FRAME)
	check_equal(_lines.count, 1, "off the hook, the card's line shows")


func test_a_plain_spells_line_takes_its_casters_ramp() -> void:
	var caster: Actor = _body(Vector2(50.0, 50.0))
	var foe: Actor = _body(Vector2(250.0, 50.0))
	_lines.ramp_of = func(_actor: int) -> int: return 0
	_world.combat.events.reel_requested.emit(caster.id, foe, 1.0, Color.WHITE, 0)
	_lines.step(FRAME)
	check_equal(_lines._color[foe.id], ReelLinesScript.ProjectileManagerScript.ramp_light(0), "as its shots are drawn")


func test_a_detached_view_shows_the_same() -> void:
	var caster: Actor = _body(Vector2(50.0, 50.0))
	var foe: Actor = _body(Vector2(250.0, 50.0))
	var view: CombatView = _world.combat.view
	_world.combat.events.reel_requested.emit(caster.id, foe, 1.0, Color.RED, 0)
	view.detach()
	var found := PackedInt32Array()
	found.resize(Fixture.ActorsScript.ACTORS)
	check(view.reeled(found) == 1 and found[0] == foe.id and view.reeler_of(foe.id) == caster.id, "the copy holds it")
	_world.combat._drop_reel(foe.id)
	check_equal(view.reeled(found), 1, "until the next copy")
	view.copy_from(_world.combat)
	check_equal(view.reeled(found), 0, "which has let it go")
	view.attach()
