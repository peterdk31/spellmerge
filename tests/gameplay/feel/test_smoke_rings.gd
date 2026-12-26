extends "res://tests/support/suite.gd"
## The balls of smoke on the edge of a void ring thrown as a clod (gameplay/feel/smoke_rings.gd): each goes as far as its
## part of the ring does, small as it sets out, and is gone where a wall or a body stopped that.
const RingsScript := preload("res://gameplay/feel/smoke_rings.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")


## A ring `radius` px out, stopped 10 px out to the right.
func _ring(radius: float) -> PulseView:
	var view := PulseView.new()
	view.hold(1)
	view.rings = 1
	view.radius[0] = radius
	view.look[0] = RingsScript.SMOKE
	for k in PulseView.SEGMENTS:
		view.stop[k] = 10.0 if Vector2.RIGHT.rotated(TAU * float(k) / float(PulseView.SEGMENTS)).x > 0.5 else INF
	return view


func test_only_a_clod_with_void_in_it_is_smoke() -> void:
	check(RingsScript.is_smoke(RingsScript.SMOKE), "a clod with void")
	check(not RingsScript.is_smoke(ProjectilesScript.LOOK_CLOD), "earth is not")
	check(not RingsScript.is_smoke(RingsScript.SMOKE & ~ProjectilesScript.LOOK_CLOD), "nor is a void ring of any other staff")


func test_its_balls_grow_as_they_set_out() -> void:
	check(RingsScript.size_of(_ring(4.0), 0, Vector2.LEFT) < RingsScript.size_of(_ring(20.0), 0, Vector2.LEFT), "bigger farther out")
	check_equal(RingsScript.size_of(_ring(RingsScript.WHOLE_AT), 0, Vector2.LEFT), 1.0, "whole there")


func test_a_ball_goes_no_farther_than_its_part_of_the_ring() -> void:
	check_equal(RingsScript.size_of(_ring(60.0), 0, Vector2.LEFT), 1.0, "whole on the open side")
	var stops: float = RingsScript.size_of(_ring(14.0), 0, Vector2.RIGHT)
	check(stops > 0.0 and stops < RingsScript.size_of(_ring(14.0), 0, Vector2.LEFT), "it shrinks where that was stopped, not at once")
	check_equal(RingsScript.size_of(_ring(10.0 + RingsScript.GONE), 0, Vector2.RIGHT), 0.0, "and is gone")
