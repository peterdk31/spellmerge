extends "res://tests/support/suite.gd"
## The look of a wizard steered under the ground (`BurrowLook`, `BurrowTrail`, `SinkLook`; the owner, 2026-12-24): drawn
## from its state, its earth goes where it goes and settles after it, and nothing of it is left once it is up.

const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const FadeLookScript := preload("res://gameplay/feel/fade_look.gd")
const TrailScript := preload("res://gameplay/feel/burrow_trail.gd")
const ROOM := Rect2(0.0, 0.0, 640.0, 400.0)
const STEP: float = 1.0 / 60.0

var _world: Fixture
var _look: FadeLookScript


func before_each() -> void:
	_world = Fixture.new(root, true)
	_world.projectiles.set_bounds(ROOM)
	_look = FadeLookScript.new()
	root.add_child(_look)


func after_each() -> void:
	_look.free()
	_world.free_all()


func _wizard() -> Actor:
	var body: Actor = _world.wizard(0, Vector2(100.0, 200.0))
	_tick(body)
	return body


func _ask(body: Actor) -> void:
	_world.bus.caster_move_requested.emit(body.caster_number(), &"burrow", Vector2(240.0, 0.0), 1.6, SpellTag.make(body.caster_number(), 0, 0, 0))


func _tick(body: Actor) -> void:
	_world.frames.tick(STEP)
	body.tick_step(STEP)
	_world.projectiles.step(STEP)
	_world.combat.step(STEP)
	_look.step(body.actors, null, STEP)


func test_its_earth_goes_with_it_and_settles() -> void:
	var body: Actor = _wizard()
	_world.hold(0, &"move_right")
	_ask(body)
	var most: float = 0.0
	var heaves: int = 0
	var before: float = 0.0
	var crest: float = 0.0
	for i in 110:
		_tick(body)
		var goer: Object = _look.burrows.call(&"_goer_of", body)
		if goer == null:
			continue
		var earth: BrokenEarth = goer.get(&"earth")
		if i > 0:
			check(absf(earth.amount() - before) < 0.2, "never a jump in how high it stands (step %d: %s, %s)" % [i, before, earth.amount()])
			check(absf(earth.crest - crest) < 0.2, "nor in how light its crest is (step %d: %s, %s)" % [i, crest, earth.crest])
		before = earth.amount()
		crest = earth.crest
		if body.is_gone():
			check_equal(earth.crest, 1.0, "its crest is light all its way")
			check(earth.global_position.distance_to(body.place()) < 1.0, "over where it is (step %d)" % i)
			most = maxf(most, earth.amount())
			var trail: TrailScript = goer.get(&"trail")
			heaves = maxi(heaves, trail.heaves())
	check(most > 0.7, "a heap to be seen: %s" % most)
	check(heaves > 12, "a ridge behind it: %d" % heaves)
	for i in 120:
		_tick(body)
	check(not _look.burrows.is_drawn() and _look.sinks.drawn() == 0, "all of it settled")
	check_equal(body.clip_children, CanvasItem.CLIP_CHILDREN_DISABLED, "and it is drawn whole again")


func test_one_first_seen_under_the_ground_is_drawn_there() -> void:
	var body: Actor = _wizard()
	_ask(body)
	for i in 40:
		_world.frames.tick(STEP)
		body.tick_step(STEP)
	check(body.is_gone(), "under")
	_look.step(body.actors, null, STEP)
	check(_look.burrows.is_drawn(), "its heap shows")
	check_equal(_look.sinks.drawn(), 1, "and the staff is not drawn over it")


func test_a_heave_rises_and_lies_down_with_no_jump() -> void:
	var before: float = 0.0
	for i in 90:
		var high: float = TrailScript.height_at(i * STEP)
		check(absf(high - before) < 0.3, "step %d: %s after %s" % [i, high, before])
		before = high
	check_equal(before, 0.0, "and is gone")
