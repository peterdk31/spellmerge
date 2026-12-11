extends "res://tests/support/suite.gd"
## The pocket worlds' portals as the view draws them (open-world OW13; gameplay/feel/pocket_portal_looks.gd):
## from the bus alone (`pocket_portals_shown`); Smooth (docs/STYLE.md) and the plan's "at least 3
## stepped frames": a portal opens over its frames and closes over them backwards, never in one jump; a
## portal held by a fight dims and readies through its shades; a restore (`again`) draws it as it
## stands.

const LooksScript := preload("res://gameplay/feel/pocket_portal_looks.gd")
const EventsScript := preload("res://core/events/events.gd")

const ENTRY: Vector2 = Vector2(100.0, 80.0)
const WAY_OUT: Vector2 = Vector2(900.0, 1200.0)

var _bus: EventsScript = null
var _looks: LooksScript = null


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = LooksScript.new()
	root.add_child(own(_looks))
	_looks.set_process(false)
	_looks.bind(_bus)


## Pocket `source` open with its entrance and one way out, each ready as `ready` says.
func _tell_one(source: int, ready: PackedByteArray = PackedByteArray([1, 1]), again: bool = false) -> void:
	_bus.pocket_portals_shown.emit(PackedInt32Array([source]), PackedVector2Array([ENTRY, WAY_OUT]), PackedInt32Array([2]), ready, again)


func _tell_none(again: bool = false) -> void:
	_bus.pocket_portals_shown.emit(PackedInt32Array(), PackedVector2Array(), PackedInt32Array(), PackedByteArray(), again)


## Each frame of portal 0 as it steps until still (at most `most` steps).
func _frames(most: int = 40) -> Array[int]:
	var out: Array[int] = []
	while _looks.is_moving() and out.size() < most:
		_looks.advance()
		out.append(_looks.frame_of(0))
	return out


func test_a_portal_opens_over_stepped_frames() -> void:
	_tell_one(-1)
	check_equal(_looks.portals(), 2, "its entrance and its way out")
	check_equal(_looks.frame_of(0), 0, "first drawn shut")
	check_equal(_looks.middle_of(0), ENTRY, "the entrance where it stands")
	var frames: Array[int] = _frames()
	check(frames.size() >= 3, "it opens over at least 3 stepped frames: %s" % [frames])
	for at in frames.size():
		check_equal(frames[at], at + 1, "a step a frame, never a jump")
	check_equal(_looks.frame_of(0), LooksScript.OPEN_FRAMES, "open")


func test_a_portal_closes_over_the_same_frames_backwards_then_goes() -> void:
	_tell_one(-1)
	_frames()
	_tell_none()
	check_equal(_looks.portals(), 2, "still drawn as it closes")
	var frames: Array[int] = []
	while _looks.is_moving() and frames.size() < 40:
		_looks.advance()
		frames.append(_looks.frame_of(0))
	check(frames.size() >= 3, "it closes over at least 3 stepped frames: %s" % [frames])
	check_equal(_looks.portals(), 0, "then it goes")


func test_a_held_portal_dims_and_readies_through_its_shades() -> void:
	_tell_one(-1, PackedByteArray([1, 0]))
	_frames()
	check_equal(_looks.shade_of(1), 0, "the way out of a sealed room is held, dimmed")
	_tell_one(-1, PackedByteArray([1, 1]))
	var shades: Array[int] = []
	while _looks.is_moving() and shades.size() < 40:
		_looks.advance()
		shades.append(_looks.shade_of(1))
	check_equal(shades, [1, 2, 3] as Array[int], "its fight over, it readies a shade a frame")


func test_a_restore_draws_the_portals_as_they_stand() -> void:
	_tell_one(-1)
	_frames()
	_tell_one(-2, PackedByteArray([1, 1]), true)
	check_equal(_looks.portals(), 2, "the restored pocket's portals alone (the one gone dropped at once)")
	check_equal(_looks.frame_of(0), LooksScript.OPEN_FRAMES, "open at once, never played in again")
	check(not _looks.is_moving(), "nothing to play")
	_tell_none(true)
	check_equal(_looks.portals(), 0, "none open after a restore: none drawn")
