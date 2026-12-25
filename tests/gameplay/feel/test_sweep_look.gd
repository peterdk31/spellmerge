extends "res://tests/support/suite.gd"
## A sweeping body's strokes and dust (gameplay/feel/sweep_look.gd): one stroke behind each of its own moves,
## as long as the move and as wide as the body sweeps; dust along the way, one puff a slam; hot ones while it
## burns; gone in time.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const SweepLookScript := preload("res://gameplay/feel/sweep_look.gd")
const STEP: float = 1.0 / 60.0

var _world: Fixture
var _look: SweepLookScript
var _body: Actor
var _sweep: BodySweep
var _cues: Array[StringName] = []


func before_each() -> void:
	_world = Fixture.new(root)
	_look = own(SweepLookScript.new()) as SweepLookScript
	root.add_child(_look)
	_cues.clear()
	_look.play_cue = func(cue: StringName, _actor: int, _at: Vector2, _way: Vector2, _size: float) -> void: _cues.append(cue)
	_body = _world.players[0]
	_sweep = BodySweep.new()
	_sweep.half_width = 30.0
	_sweep.every = 20.0
	_sweep.dust_cue = &"cold"
	_sweep.puff_cue = &"puff"
	_sweep.hot_dust_cue = &"hot"
	_sweep.hot_puff_cue = &"hot_puff"
	_body.add_child(_sweep)


func after_each() -> void:
	_world.free_all()


## The body dashes `ticks` ticks, the look stepped after each.
func _dash(ticks: int) -> float:
	var from: Vector2 = BodyView.drawn_of(_body)
	_body.mover.call("_on_caster_move_requested", _body.id, &"dash", Vector2(300.0 * ticks * STEP, 0.0), ticks * STEP, SpellTag.make(_body.id, 0, 0, 1))
	for tick in ticks:
		_world.run(_body, 1)
		_look.step(STEP)
	return BodyView.drawn_of(_body).distance_to(from)


func test_a_move_leaves_a_stroke_and_its_dust() -> void:
	_look.step(STEP)
	check(_look.lying() == 0, "standing it leaves none")
	var gone: float = _dash(24)
	check(gone > 40.0, "it moved (%.0f)" % gone)
	check(_look.lying() == 1, "one stroke for one move (%d)" % _look.lying())
	check(absf(_look.newest().x - gone) < 12.0 and _look.newest().y == 30.0, "as long as it and as wide as it sweeps (%s for %.0f)" % [_look.newest(), gone])
	check(_cues.count(&"cold") >= 2 and _cues.count(&"hot") == 0, "dust rolls before it (%s)" % [_cues])


func test_it_wears_off_and_a_burning_one_is_hot() -> void:
	_sweep.heat = 1.0
	_dash(20)
	check(_cues.count(&"hot") >= 1 and _cues.count(&"cold") == 0, "its dust is hot (%s)" % [_cues])
	for tick in roundi((SweepLookScript.LIES + SweepLookScript.WEARS + 0.5) / STEP):
		_world.run(_body, 1)
		_look.step(STEP)
	check(_look.lying() == 0 and not _look.visible, "gone in time")


## Regression (2026-12-23): a stroke drawn over the next Sweep's lane hid part of the warning.
func test_a_move_s_lane_lies_over_a_stroke() -> void:
	var feel: Node = _world.with_feel()
	var strokes: Node = feel.get("_sweeps")
	var lanes: Node = _world.lanes()
	check((strokes as CanvasItem).z_index == int(lanes.get("floor_z")), "both lie on the floor")
	check(strokes.get_index() < lanes.get_index(), "and the lane is drawn later")


func test_a_slam_puffs_once_and_a_new_room_has_none() -> void:
	_look.step(STEP)
	_sweep.came_down()
	_look.step(STEP)
	_look.step(STEP)
	check(_cues.size() == 1 and _cues[0] == &"puff", "one puff a slam (%s)" % [_cues])
	_dash(12)
	_look.clear()
	check(_look.lying() == 0, "a new room's floor is clean")


func test_one_that_strokes_none_leaves_its_dust_alone() -> void:
	_sweep.strokes = false
	_look.step(STEP)
	_dash(24)
	check(_look.lying() == 0, "no stroke lies behind it")
	check(_cues.count(&"cold") >= 3, "its dust rolls all the same (%d)" % _cues.count(&"cold"))
