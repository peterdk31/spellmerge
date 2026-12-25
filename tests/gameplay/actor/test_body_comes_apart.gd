extends "res://tests/support/suite.gd"
## A body that tears in two (the Shears): what held it together springs out, lies on the floor and comes back once it is
## one again (`PinPart`), a line of light runs down it (`SeamPart`), and each half hops for its balance (`BodyPose.part`).
const STEP: float = 1.0 / 60.0
const CUE: StringName = &"strains"
const FEET := Vector2(300.0, 240.0)

var body: Node2D
var pose: BodyPose


func before_each() -> void:
	body = own(Node2D.new()) as Node2D
	body.position = FEET
	root.add_child(body)
	pose = BodyPose.new()
	LookCues.clear()


func _put(part: BodyPart) -> void:
	part.position = Vector2(0.0, -78.0)
	var on := Sprite2D.new()
	on.add_child(part)
	body.add_child(on)


func _pin() -> PinPart:
	var pin := PinPart.new()
	pin.texture = ImageTexture.create_from_image(Image.create_empty(22, 22, false, Image.FORMAT_RGBA8))
	pin.cue = CUE
	pin.springs_at = 0.4
	pin.lands_cue = &"clink"
	_put(pin)
	return pin


## `part` drawn for `seconds`, `share` through the gesture (0: in none).
func _show(part: BodyPart, seconds: float, share: float = 0.0) -> void:
	var one := BodyGesture.new()
	one.cue = CUE
	for tick in roundi(seconds / STEP):
		pose.time += STEP
		pose.acting = one if share > 0.0 else null
		pose.acted = share
		part.show_pose(pose)


func test_the_pin_springs_out_lies_and_comes_back() -> void:
	var pin: PinPart = _pin()
	_show(pin, 0.1)
	check(pin.is_home() and pin.visible, "in its hole")
	_show(pin, 0.1, 0.2)
	check(absf(pin.rotation) > 0.1, "it turns as the body strains")
	_show(pin, 0.3, 0.45)
	check(not pin.visible and pin.loose().visible, "out it flies")
	var highest: float = pin.loose().global_position.y
	check(highest < FEET.y - 40.0, "high through the air (%.0f px up)" % (FEET.y - highest))
	pose.halved = true
	_show(pin, 1.0)
	check_equal(pin.loose().global_position, FEET + pin.lands, "it lies where it came down")
	check_equal(LookCues.waiting(), 1, "with one clink")
	body.position += Vector2(90.0, 0.0)
	_show(pin, 5.0)
	check_equal(pin.loose().global_position, FEET + pin.lands, "and stays there, wherever its body goes")
	pose.halved = false
	_show(pin, pin.comes_back + PinPart.RETURNS + 0.1)
	check(pin.is_home() and pin.visible and not pin.loose().visible, "one again, it is back in its hole")


## A body taken up as two (a run resumed from a snapshot) has its pin on the floor at once.
func test_a_body_already_in_two_has_it_on_the_floor() -> void:
	var pin: PinPart = _pin()
	pose.halved = true
	_show(pin, STEP)
	check(not pin.visible and pin.loose().global_position == FEET + pin.lands, "it lies there")
	check_equal(LookCues.waiting(), 0, "with no clink")


## Regression: it vanished at once with a body that died in two.
func test_it_stays_a_while_as_its_body_dies() -> void:
	var pin: PinPart = _pin()
	check(not pin.is_elsewhere(), "in its hole it goes with its body")
	pose.halved = true
	_show(pin, STEP)
	check(pin.is_elsewhere(), "off it, it leaves something though it is not drawn there")
	var going := own(pin.depart()) as PartLeaving
	root.add_child(going)
	check(going.step(STEP) and going.global_position == FEET + pin.lands, "it lies on where it lay")
	check(going.step(PartLying.LIES) and going.self_modulate.a > 0.9, "for a while")
	check(not going.step(PartLying.FADES), "and has faded")


## Regression: a snapshot from before the split left it on the floor.
func test_a_body_given_its_state_back_has_it_where_it_belongs() -> void:
	var pin: PinPart = _pin()
	pose.halved = true
	_show(pin, STEP)
	pose.halved = false
	pin.brought_already()
	_show(pin, STEP)
	check(pin.is_home() and pin.visible and not pin.loose().visible, "whole again, in its hole")


func test_the_seam_runs_down_and_is_gone_as_they_part() -> void:
	var seam := SeamPart.new()
	seam.cue = CUE
	_put(seam)
	_show(seam, STEP, seam.runs.x * 0.5)
	check_equal(seam.torn(), 0.0, "none yet")
	_show(seam, STEP, (seam.runs.x + seam.runs.y) * 0.5)
	check(seam.torn() > 0.2 and seam.torn() < 0.8, "half way down (%.2f)" % seam.torn())
	_show(seam, STEP, seam.runs.y)
	check_equal(seam.torn(), 1.0, "down to its foot, and it stays")
	_show(seam, SeamPart.GOES + STEP * 2.0)
	check_equal(seam.torn(), 0.0, "gone as they part")
	check(not seam.has_picture(), "it leaves nothing")


func test_each_half_hops_for_its_balance() -> void:
	check_equal([pose.hopped(), pose.teetered()], [0.0, 0.0], "whole it stands")
	pose.part(true)
	var highest: Array[float] = [0.0, 0.0]
	for tick in roundi(BodyPose.BALANCED / STEP):
		pose.parted = tick * STEP
		var half: int = 0 if pose.parted < BodyPose.BALANCED * 0.5 else 1
		highest[half] = maxf(highest[half], pose.hopped())
	check(highest[0] > 15.0 and highest[1] < highest[0] * 0.7, "lower and lower: %s" % [highest])
	pose.parted = 0.1
	var whole_way: float = pose.teetered()
	pose.halved = true
	check(signf(pose.teetered()) == -signf(whole_way), "the two the opposite ways")
	pose.parted = BodyPose.BALANCED
	check_equal([pose.hopped(), pose.teetered()], [0.0, 0.0], "then it has it")
	pose.part(false)
	check_equal(pose.hopped(), 0.0, "one again, none")
