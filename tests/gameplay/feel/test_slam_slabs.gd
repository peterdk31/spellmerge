extends "res://tests/support/suite.gd"
## The floor breaking up under a heavy landing and the smear of its fall (gameplay/feel/slam_slabs.gd): the slabs jump, lie and
## sink back in no jump, none breaks out of a pit, and nothing is made while it draws.
const SlabsScript := preload("res://gameplay/feel/slam_slabs.gd")
const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
const STEP: float = 1.0 / 60.0

var _slabs: SlabsScript = null


func before_each() -> void:
	_slabs = own(SlabsScript.new()) as SlabsScript
	root.add_child(_slabs)


func _land(at: Vector2) -> void:
	var context := CueContextScript.new()
	context.at = at
	context.size = 11.0
	_slabs.play_slabs({"reach": 2.9, "high": 14.0}, context)
	_slabs.play_smear({"seconds": 0.17}, context)


## Every point of what is drawn now, with its paint.
func _drawn() -> Array:
	_slabs._draw()
	_slabs._draw_smears()
	return [_slabs._points.duplicate(), _slabs._paint.duplicate(), _slabs._strip.duplicate()]


func test_the_slabs_jump_and_sink_back_with_no_jump_cut() -> void:
	_land(Vector2(100.0, 100.0))
	_slabs.step(STEP)
	var most: float = 0.0
	var before: Array = _drawn()
	var all: float = SlabsScript.UP + SlabsScript.LIES + SlabsScript.SINKS
	for n in int(all / STEP) + 4:
		_slabs.step(STEP)
		var now: Array = _drawn()
		for at in (now[0] as PackedVector2Array).size():
			var left: float = minf((before[1] as PackedColorArray)[at].a, (now[1] as PackedColorArray)[at].a)
			if left > 0.05:
				most = maxf(most, ((now[0] as PackedVector2Array)[at]).distance_to((before[0] as PackedVector2Array)[at]))
		before = now
	check(most > 0.5 and most < 6.0, "they move, at most %.1f px a frame" % most)
	for paint in before[1] as PackedColorArray:
		if paint.a > 0.0:
			check(false, "every slab is gone at the end")
			break
	check(not _slabs._drawn and not _slabs._smeared, "and nothing more is drawn")


func test_no_slab_breaks_out_of_a_pit() -> void:
	var grid := RoomGrid.new()
	grid.size_to(Rect2(-256.0, -256.0, 512.0, 512.0))
	grid.add_place(Rect2(-256.0, -256.0, 512.0, 512.0))
	grid.add_hole(Rect2(0.0, -128.0, 128.0, 256.0))
	_slabs.grid = grid
	_land(Vector2(-4.0, 0.0))
	var out: int = 0
	for row in SlabsScript.SLABS:
		var at: Vector2 = Vector2(-4.0, 0.0) + _slabs._middle[row] / Vector2(1.0, SlabsScript.FLAT)
		check_equal(_slabs._out[row] == 1, not grid.is_hole(at), "a slab at %s" % at)
		out += _slabs._out[row]
	check(out > 0 and out < SlabsScript.SLABS, "only those on the floor (%d)" % out)


func test_it_draws_from_the_same_arrays_and_keeps_to_its_most() -> void:
	for n in SlabsScript.MOST + 5:
		_land(Vector2(float(n) * 40.0, 0.0))
	var sizes: Array = [_slabs._points.size(), _slabs._paint.size(), _slabs._strip.size(), _slabs._corner.size()]
	for n in 10:
		_slabs.step(STEP)
		_drawn()
	check_equal([_slabs._points.size(), _slabs._paint.size(), _slabs._strip.size(), _slabs._corner.size()], sizes, "the arrays made once")
