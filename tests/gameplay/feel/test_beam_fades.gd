extends "res://tests/support/suite.gd"
## Live beams that end early or change their infusions, drawn without a jump (gameplay/feel/
## beam_fades.gd; the owner, 2026-12-22): a beam never goes in one frame, and its new look runs down it
## from its staff.
const FRAME: float = 1.0 / 60.0
const LIFE: float = 1.0

var _fades: BeamFades
var _view: BeamView
var _plain: CompiledSpell
var _fire: CompiledSpell
var _frost: CompiledSpell


func before_each() -> void:
	_fades = BeamFades.new()
	_view = BeamView.new()
	_view.hold_own()
	_view.hold(3, 4)
	_view.fade_share = 0.25
	_plain = _spell([])
	_fire = _spell([&"fire"])
	_frost = _spell([&"frost"])


func _spell(elements: Array[StringName]) -> CompiledSpell:
	var spell := CompiledSpell.new()
	spell.element_ids = elements
	spell.radius = 6.0
	return spell


## Row `at` is a new beam, born `born`, along a path of two legs, 100 and 50 pixels, drawn 120 far.
func _light(at: int, born: int, spell: CompiledSpell = _plain, life: float = LIFE) -> void:
	_view.on[at] = 1
	_view.born[at] = born
	_view.spell[at] = spell
	_view.caster[at] = 7
	_view.life[at] = life
	_view.span[at] = life
	_view.count[at] = 3
	_view.reach[at] = 120.0
	var first: int = at * _view.stride
	_view.points[first] = Vector2(0.0, 20.0 * at)
	_view.points[first + 1] = Vector2(100.0, 20.0 * at)
	_view.points[first + 2] = Vector2(100.0, 50.0 + 20.0 * at)


## A frame of `seconds`: the live rows to draw.
func _frame(seconds: float = FRAME) -> BeamView:
	_view.clock += seconds
	for at in _view.rows:
		if _view.on[at] != 0:
			_view.life[at] -= seconds
			if _view.life[at] <= 0.0:
				_view.on[at] = 0
	return _fades.step(_view, seconds)


## The rows drawn besides: [spell, fade, reach, first point] each.
func _extra() -> Array:
	var rows: Array = []
	for at in _fades.extra.rows:
		if _fades.extra.on[at] != 0:
			rows.append([_fades.extra.spell[at], _fades.extra.fade(at), _fades.extra.reach[at], _fades.extra.points[at * _fades.extra.stride]])
	return rows


func test_a_beam_ended_early_dies_out_over_frames_where_it_was() -> void:
	_light(0, 1)
	_light(1, 2)
	check(_frame() == _view and not _fades.busy(), "live beams are drawn as they are")
	_frame()
	_view.on[0] = 0
	_frame()
	var rows: Array = _extra()
	check_equal(rows.size(), 1, "the one that ended, no other")
	check_equal([rows[0][0], rows[0][2], rows[0][3]], [_plain, 120.0, Vector2.ZERO], "as it was, where it was")
	check(is_equal_approx(rows[0][1], 1.0), "whole on its first frame: %s" % rows[0][1])
	var last: float = 1.0
	var frames: int = 0
	while _fades.busy() and frames < 100:
		_frame()
		frames += 1
		var now: float = _extra()[0][1] if _fades.busy() else 0.0
		check(now < last and last - now < 0.1, "a little less each frame: %s after %s" % [now, last])
		last = now
	check(absf(frames * FRAME - BeamFades.DIE_SECONDS) <= 2.0 * FRAME, "gone after DIE_SECONDS: %d frames" % frames)
	check(not _fades.at_rest(), "the other beam still shines")
	_view.on[1] = 0
	_frame()
	check(not _fades.at_rest(), "it dies out too")
	_frame(BeamFades.DIE_SECONDS)
	_frame()
	check(_fades.at_rest(), "nothing of a beam left")


func test_one_whose_life_ran_out_is_not_drawn_again() -> void:
	for step: float in [FRAME, 0.05, 0.2]:
		_light(0, _view.born[0] + 1, _plain, 0.5)
		for at in 40:
			_frame(step)
			check(not _fades.busy(), "frames of %s s: nothing besides" % step)
			if _view.on[0] == 0:
				break
		check_equal(_view.on[0], 0, "it is over")


## One that was dissolving already goes on from there; one whose row a new beam took at once dies out too.
func test_it_goes_on_from_how_whole_it_was_and_a_new_beam_in_its_row_is_another() -> void:
	_light(0, 1)
	_frame()
	_frame(LIFE - 0.125 - FRAME)
	check(is_equal_approx(_view.fade(0), 0.5), "half gone")
	_light(0, 2, _fire)
	_frame()
	check(absf(_extra()[0][1] - 0.5) < 0.05, "it dies out from there: %s" % _extra()[0][1])
	check_equal([_extra()[0][0], _view.spell[0]], [_plain, _fire], "the old one beside the new")
	_view.on[0] = 0
	_frame()
	check_equal(_extra().size(), 2, "and that one too, before the first is gone")


func test_all_of_them_at_once_and_with_longer_paths() -> void:
	for at in 3:
		_light(at, at)
	_frame()
	_view.on.fill(0)
	_frame()
	check_equal(_extra().size(), 3, "each dies out")
	_view.hold_own()
	_view.hold(6, 9)
	for at in 6:
		_light(at, 10 + at)
	_frame()
	var one: Array = _extra()[1]
	check_equal(one[3], Vector2(0.0, 20.0), "the first still where they were")
	_view.on.fill(0)
	_frame()
	check_equal(_extra().size(), 9, "and the longer ones with them")


## Its new look runs from its staff to its end, its old one ahead of it; the whole beam shows at each frame.
func test_a_new_look_runs_down_it() -> void:
	_light(0, 1)
	_frame()
	_view.spell[0] = _fire
	var last: float = -1.0
	var frames: int = 0
	for frame in 60:
		var drawn: BeamView = _frame()
		if drawn == _view:
			break
		frames += 1
		check(drawn.reach[0] > last and drawn.reach[0] - maxf(last, 0.0) < 20.0, "a little further: %s" % drawn.reach[0])
		last = drawn.reach[0]
		var rows: Array = _extra()
		check_equal([rows.size(), rows[0][0], drawn.spell[0]], [1, _plain, _fire], "the old one ahead of the new")
		check(is_equal_approx(rows[0][2] + drawn.reach[0], 120.0), "the whole of it")
		check(is_equal_approx(rows[0][1], _view.fade(0)), "as whole as the beam")
		check((rows[0][3] as Vector2).is_equal_approx(Vector2(minf(last, 100.0), maxf(last - 100.0, 0.0))), "from where the new one ends: %s" % rows[0][3])
	check(absf(frames * FRAME - BeamFades.CHANGE_SECONDS) <= 2.0 * FRAME, "in CHANGE_SECONDS: %d frames" % frames)
	check(not _fades.busy(), "then it is itself")
	check_equal(_view.reach[0], 120.0, "the rows read are not written")


## Changed again meanwhile, and ended meanwhile: nothing jumps.
func test_a_change_in_a_change_and_an_end_in_it() -> void:
	_light(0, 1)
	_frame()
	_view.spell[0] = _fire
	for frame in 10:
		_frame()
	_view.spell[0] = _frost
	for frame in 5:
		_frame()
	var drawn: BeamView = _frame()
	var rows: Array = _extra()
	check_equal([rows.size(), rows[0][0], rows[1][0], drawn.spell[0]], [2, _plain, _fire, _frost], "each behind the one before")
	check(is_equal_approx(rows[0][2] + rows[1][2] + drawn.reach[0], 120.0), "the whole of it")
	_view.on[0] = 0
	_frame()
	rows = _extra()
	check_equal(rows.size(), 3, "it dies out in the looks it had")
	check(is_equal_approx(rows[0][2] + rows[1][2] + rows[2][2], 120.0), "still the whole of it")
	for frame in 60:
		_frame()
	check(not _fades.busy(), "and is gone")


func test_no_view_and_the_same_infusions_show_nothing_new() -> void:
	_light(0, 1, _fire)
	_frame()
	_view.spell[0] = _spell([&"fire"])
	check(_frame() == _view and not _fades.busy(), "the same infusions are no change")
	check(_fades.step(null, FRAME) == null and not _fades.busy(), "no runtime, no beams")


## Growth is by age: a dying beam stays as wide as it was, whatever its fade.
func test_a_growing_beam_stays_as_wide() -> void:
	_plain.behaviours.resize(ModifierBase.Behaviour.size())
	_plain.behaviours[ModifierBase.Behaviour.GROWTH] = 2.0
	_light(0, 1)
	_frame(0.4)
	var wide: float = _view.growth(0)
	check(wide > 1.2, "it grew: %s" % wide)
	_view.on[0] = 0
	for frame in 10:
		_frame()
		check(absf(_fades.extra.growth(0) - wide) < 0.01, "as wide: %s" % _fades.extra.growth(0))


func test_a_new_world_has_nothing_of_the_last_one() -> void:
	_light(0, 1)
	_light(1, 2)
	_frame()
	_view.on[0] = 0
	_view.spell[1] = _fire
	_frame()
	check(_fades.busy(), "one dies out and one changes")
	_fades.clear()
	check(not _fades.busy(), "nothing is left")
	_view.on[1] = 0
	_frame()
	check_equal(_extra(), [], "nor comes back")


## A beam past a flower bed (docs/CARRIERS.md, "Flower beds"): its own look to the bed, the lent one from
## there on, with no gap, and the same when it ends early.
func test_a_beam_past_a_flower_bed_is_drawn_in_its_parts() -> void:
	_light(0, 1)
	_view.parts[0] = 1
	_view.part_from[0] = 70.0
	_view.part_spell[0] = _fire
	var shown: BeamView = _frame()
	check_equal(shown.reach[0], 70.0, "its own row stops at the bed")
	var rows: Array = _extra()
	check_equal(rows.size(), 1, "one more row")
	check_equal([rows[0][0], rows[0][2], rows[0][3]], [_fire, 50.0, Vector2(70.0, 0.0)], "the lent look from the bed to its end")
	_view.on[0] = 0
	_frame()
	rows = _extra()
	check_equal(rows.map(func(row: Array) -> Array: return [row[0], row[2]]), [[_plain, 70.0], [_fire, 50.0]], "ended early: both parts die out where they were")
