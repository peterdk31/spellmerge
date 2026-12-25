extends "res://tests/support/suite.gd"
## The weathercock's body (`VaneBody`, `VaneGesture`): what a gesture flings round its shaft comes to rest looking
## where it aims, turning a little each frame and never in one jump; and charges that something brings are not seen
## before it does.

const STEP: float = 1.0 / 60.0
const SECONDS: float = 1.8
## A whole turn takes six frames at the least, or it is only a flicker.
const MOST_A_FRAME: float = TAU / 6.0

var vane: VaneBody
var body: BodyPose


func before_each() -> void:
	vane = own(VaneBody.new()) as VaneBody
	root.add_child(vane)
	body = BodyPose.new()
	body.aim = Vector2.LEFT
	vane.show_pose(body)


## Plays `gesture`'s wind-up; `seen` is called after each frame.
func _play(gesture: VaneGesture, seen: Callable) -> void:
	for i in roundi(SECONDS / STEP):
		body.time += STEP
		body.acting = gesture
		body.acted = float(i + 1) * STEP / SECONDS
		vane.show_pose(body)
		seen.call()


func test_flung_round_it_comes_to_rest_on_its_aim() -> void:
	var gesture := VaneGesture.new()
	gesture.whirls = 2
	gesture.whirls_for = 0.4
	for aim: Vector2 in [Vector2.LEFT, Vector2.RIGHT] as Array[Vector2]:
		body.aim = aim
		var from: float = vane._round
		var last: Array[float] = [from, 0.0]
		_play(gesture, func() -> void:
			last[1] = maxf(last[1], absf(vane._round - last[0]))
			last[0] = vane._round)
		check(vane._round - from > TAU, "it went round: %.1f" % (vane._round - from))
		check(last[1] < MOST_A_FRAME, "%.2f in a frame at the most" % last[1])
		check(vane.across() * -aim.x > 0.85, "it looks along %s: %.2f" % [aim, vane.across()])
		body.acting = null
		body.acted = 0.0
		for i in 30:
			body.time += STEP
			vane.show_pose(body)
		check(vane.across() * -aim.x > 0.85, "and still does once let go: %.2f" % vane.across())


func test_charges_rise_as_they_are_brought() -> void:
	var gesture := VaneGesture.new()
	gesture.charges_at = 0.6
	body.charges = 2
	var early: Array[float] = [0.0]
	_play(gesture, func() -> void:
		if body.acted < gesture.charges_at:
			early[0] = maxf(early[0], vane.charged(1)))
	check_equal(early[0], 0.0, "none before")
	check(vane.charged(1) > 0.8 and vane.charged(2) > 0.8, "both after: %.2f, %.2f" % [vane.charged(1), vane.charged(2)])
