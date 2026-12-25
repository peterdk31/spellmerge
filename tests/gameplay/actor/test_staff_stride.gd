extends "res://tests/support/suite.gd"
## A big staff's walk (`StaffStride`): its foot stands where it was set down, and nothing jumps.

const STEP: float = 1.0 / 60.0
const SPEED: float = 40.0
## A body's height (px).
const TALL: float = 140.0


func _manner() -> StaffManner:
	var manner := StaffManner.new()
	manner.stride = 18.0
	manner.hop = 6.0
	manner.hop_squash = 0.05
	return manner


## Walks `stride` along `legs` (a way and how many ticks), and checks its foot at each.
func _walks(legs: Array[Array], least: int = 2) -> StaffStride:
	var stride := StaffStride.new(_manner())
	var at := Vector2(300.0, 200.0)
	stride.step(STEP, at, Vector2.ZERO)
	var steps: int = 0
	for leg in legs:
		var velocity: Vector2 = leg[0] * SPEED
		for tick: int in leg[1]:
			var stood: bool = not stride.is_stepping()
			var foot: Vector2 = at + stride.foot
			var lifted: float = stride.lifted
			var gives: float = stride.gives
			at += velocity * STEP
			stride.step(STEP, at, velocity)
			if stood and not stride.is_stepping():
				check((at + stride.foot).distance_to(foot) < 0.01, "a foot on the floor stays there")
				check(stride.lifted == 0.0, "and on the floor")
			elif stood:
				steps += 1
			check((at + stride.foot).distance_to(foot) < 5.0, "its foot never jumps (%.1f px)" % (at + stride.foot).distance_to(foot))
			check(absf(stride.lifted - lifted) < 1.5 and absf(stride.gives - gives) < 0.03, "nor is it up or its body lower at once")
			check(stride.foot.length() < 20.0, "it keeps under its body")
	check(steps >= least, "it took steps (%d)" % steps)
	return stride


func test_a_foot_on_the_floor_never_slides() -> void:
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2(0.6, 0.8)]:
		_walks([[way, 120]])


func test_it_turns_stops_and_stands_straight() -> void:
	var stride: StaffStride = _walks([[Vector2.RIGHT, 95], [Vector2.LEFT, 70], [Vector2.DOWN, 50], [Vector2.ZERO, 90]])
	check(stride.foot.length() <= StaffStride.UNDER and not stride.is_stepping(), "stood still its foot is under it")
	check(absf(stride.gives) < 0.002 and absf(stride.leans(TALL)) < 0.01, "and it stands straight")


## Stopped or turned round at any moment of a step, late in it too.
func test_no_moment_of_a_step_is_a_bad_one_to_turn_at() -> void:
	for after in range(20, 66):
		_walks([[Vector2.RIGHT, after], [Vector2.LEFT, 60]])
		_walks([[Vector2.DOWN, after], [Vector2.ZERO, 60]], 1)


## Its head goes along evenly while its foot stands: it leans over the foot by as much as it is past it.
func test_its_head_stays_over_its_body() -> void:
	var stride := StaffStride.new(_manner())
	for tick in 200:
		var at := Vector2(tick * SPEED * STEP, 0.0)
		stride.step(STEP, at, Vector2.RIGHT * SPEED)
		var head: Vector2 = stride.foot + Vector2(0.0, -TALL).rotated(stride.leans(TALL))
		check(absf(head.x) < 0.3, "its head is over its body (%.1f px)" % head.x)


func test_set_down_elsewhere_it_takes_its_foot_along() -> void:
	var stride := StaffStride.new(_manner())
	stride.step(STEP, Vector2.ZERO, Vector2.ZERO)
	stride.step(STEP, Vector2(400.0, 0.0), Vector2.ZERO)
	check(stride.foot == Vector2.ZERO, "its foot is not left behind")
