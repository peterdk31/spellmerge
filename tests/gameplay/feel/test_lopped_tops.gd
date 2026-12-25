extends "res://tests/support/suite.gd"
## The tops a blade cuts off props (gameplay/feel/lopped_tops.gd): a piece's top comes off where it stood, flies the
## way it was cut, lands and fades; a long one goes in blocks.
const LoppedTops := preload("res://gameplay/feel/lopped_tops.gd")
const HEDGE: PropBase = preload("res://content/props/hedge/hedge.tres")
const STEP: float = 1.0 / 60.0

var _tops: LoppedTops
var _cues: Array[StringName] = []


func before_each() -> void:
	_cues.clear()
	_tops = own(LoppedTops.new()) as LoppedTops
	_tops.play = func(cue: StringName, _at: Vector2, _way: Vector2, _size: float) -> void: _cues.append(cue)
	root.add_child(_tops)


func _picture() -> Texture2D:
	return HEDGE.look_of(&"tall").layers[0].texture


func test_it_flies_the_way_it_was_cut_lands_and_fades() -> void:
	var picture: Texture2D = _picture()
	var region := Rect2(Vector2.ZERO, picture.get_size() - Vector2(0.0, 18.0))
	_tops.on_cut(0, 7, Vector2.RIGHT)
	_tops.on_lopped(7, picture, region, Vector2(100.0, 70.0), 100.0)
	check_equal(_tops.count(), 1, "a short piece in one")
	var top := _tops.get_child(0) as Sprite2D
	check(top.global_position.distance_to(Vector2(100.0, 70.0)) < 1.0, "from where it stood")
	var highest: float = top.global_position.y
	var seconds: float = 0.0
	while _tops.count() > 0 and seconds < 6.0:
		_tops.step(STEP)
		seconds += STEP
		highest = minf(highest, top.global_position.y)
	check(highest < 60.0, "up (%.0f)" % highest)
	check(top.global_position.x > 115.0, "and along the cut (%.0f)" % top.global_position.x)
	check(is_equal_approx(top.global_position.y, 100.0), "down to its floor (%.0f)" % top.global_position.y)
	check(_cues.has(LoppedTops.SHEDS) and _cues.count(LoppedTops.LANDS) == 2, "it sheds, lands, and goes to pieces")
	check_equal(_tops.count(), 0, "and is gone (%.1f s)" % seconds)


func test_a_long_one_goes_in_blocks_and_never_more_than_there_are() -> void:
	var picture := own_texture(Vector2i(128, 52))
	_tops.on_lopped(1, picture, Rect2(Vector2.ZERO, picture.get_size()), Vector2(100.0, 70.0), 100.0)
	check_equal(_tops.count(), 3, "128 px in three")
	for i in 30:
		_tops.on_lopped(i, picture, Rect2(Vector2.ZERO, picture.get_size()), Vector2(100.0, 70.0), 100.0)
	check_equal(_tops.count(), LoppedTops.MOST, "the oldest give way")
	_tops.clear()
	check_equal(_tops.count(), 0, "a new room has none")


func own_texture(size: Vector2i) -> Texture2D:
	return ImageTexture.create_from_image(Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8))
