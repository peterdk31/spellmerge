extends "res://tests/support/suite.gd"
## The spawn motion `fade` (gameplay/feel/spawn_motions/fade.gd; the owner, 2026-12-04): a continuous,
## eased fade-in. Clear through the mark, whole at the end, rising, and never a jump: no frame at 60 fps
## changes the alpha by more than a quarter. It is a continuous motion, so the style's check asks
## no stepped frames of it (`SpawnStyle.MOTION_FRAMES`).
const Fade := preload("res://gameplay/feel/spawn_motions/fade.gd")


func _style() -> SpawnStyle:
	var style: SpawnStyle = root.get_node("Registry").call("get_resource", SpawnStyle.FOLDER, &"fade") as SpawnStyle
	check(style != null and style.motion == &"fade", "content/spawn_styles/fade is there")
	return style


func test_it_is_clear_then_whole_and_never_jumps() -> void:
	var style: SpawnStyle = _style()
	check_equal(Fade.alpha(0.0, style), 0.0, "clear at the start")
	check_equal(Fade.alpha(style.mark_end, style), 0.0, "clear through the mark")
	check_equal(Fade.alpha(1.0, style), 1.0, "whole at the end")
	var frames: int = ceili(style.seconds * SpawnStyle.CHECK_FPS)
	var last: float = 0.0
	var biggest: float = 0.0
	for at in range(1, frames + 1):
		var a: float = Fade.alpha(float(at) / float(frames), style)
		check(a >= last, "it only rises (frame %d)" % at)
		biggest = maxf(biggest, a - last)
		last = a
	check(biggest <= 0.25, "no frame changes it by more than a quarter: %.3f" % biggest)
	check(biggest > 0.0, "and it changes")


func test_it_is_continuous_and_needs_no_stepped_frames() -> void:
	var motion := Fade.new()
	check(motion.continuous(), "continuous")
	check_equal(motion.least_frames(), SpawnStyle.MOTION_FRAMES[&"fade"], "its least frames are the style's check's")
	check_equal(_style().problems().size(), 0, "and the style has no problems")
