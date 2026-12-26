extends "res://tests/support/suite.gd"
## How a bowed body with a cap goes when it dies (`GoingOut`, the Snuffer): its cap sinks over its head, its shaft bows
## till that is on the floor, and it stays lying there, dented, after the rest is gone; with no jump, on either side.
const STEP: float = 1.0 / 60.0
const FEET := Vector2(300.0, 240.0)
## The farthest its cap goes in a frame as it falls (px).
const MOST_A_FRAME: float = 24.0
const FLAME := Vector2(390.0, 200.0)

var going: GoingOut
var body: Node2D
var dent: Texture2D
var light: Node2D


func _begin(aim: Vector2, stage: int = Snuffing.Stage.NONE) -> void:
	LookCues.clear()
	dent = _art()
	body = own(Node2D.new()) as Node2D
	body.position = FEET
	root.add_child(body)
	var foot := BowedBody.new()
	foot.texture = _art()
	foot.breathes = 0.0
	foot.goes_out = true
	foot.smokes_cue = &"smokes"
	foot.falls_cue = &"falls"
	body.add_child(foot)
	var over: Node2D = foot
	for n in 3:
		var length := BowedPart.new()
		length.name = "Post%d" % n
		length.texture = _art()
		length.bends = 0.33
		length.position = Vector2(0.0, -30.0)
		over.add_child(length)
		over = length
	var head := BowedPart.new()
	head.name = "Head"
	head.texture = _art()
	head.carries_face = true
	head.position = Vector2(-20.0, -10.0)
	over.add_child(head)
	var cap := CapPart.new()
	cap.name = "Cap"
	cap.texture = _art()
	cap.position = Vector2(0.0, -30.0)
	cap.sinks = Vector2(0.0, 20.0)
	cap.dented = dent
	var bare := BowedPart.new()
	bare.name = "Bare"
	bare.texture = _art()
	bare.bares = true
	head.add_child(bare)
	head.add_child(cap)
	light = own(Node2D.new()) as Node2D
	light.position = FLAME
	root.add_child(light)
	LightSpot.mark(light, 80.0)
	var pose := BodyPose.new()
	pose.aim = aim
	var parts: Array[BodyPart] = [foot]
	foot.goes_along = true
	for one: Node in foot.find_children("*", "", true, false):
		if one is BodyPart:
			(one as BodyPart).goes_along = true
			parts.append(one as BodyPart)
	for i in 90:
		pose.time += STEP
		if i >= 40 and stage != Snuffing.Stage.NONE:
			pose.snuff_at = FLAME
			pose.snuff_stage = stage if i >= 70 else Snuffing.Stage.LOWERS
			pose.snuff_share = 0.6 if i >= 70 else (i - 40) / 30.0
		for part: BodyPart in parts:
			part.show_pose(pose)
	going = own(foot.depart()) as GoingOut
	going.feet = FEET.y
	# (Where its body's look puts it.)
	root.add_child(going)
	going.global_transform = foot.global_transform


static func _art() -> Texture2D:
	return ImageTexture.create_from_image(Image.create_empty(16, 16, false, Image.FORMAT_RGBA8))


func _cap() -> Sprite2D:
	return going.find_child("Cap", true, false) as Sprite2D


func test_it_goes_out_and_its_cap_lies_on_the_floor() -> void:
	for aim: Vector2 in [Vector2.LEFT, Vector2.RIGHT] as Array[Vector2]:
		_begin(aim)
		var cap: Sprite2D = _cap()
		check(cap != null, "its cap is a part of what is left")
		going.step(STEP)
		var last: Vector2 = cap.global_position
		var high: float = last.y
		var most: float = 0.0
		var down_at: float = -1.0
		var lives: float = STEP
		while going.step(STEP) and lives < 20.0:
			lives += STEP
			most = maxf(most, cap.global_position.distance_to(last))
			last = cap.global_position
			if down_at < 0.0 and cap.texture == dent:
				down_at = lives
		check(high < FEET.y - 60.0, "aiming %s: it was up there" % aim)
		check(absf(last.y - (FEET.y - GoingOut.CAP_OVER)) < 8.0, "aiming %s: it lies on the floor (%.0f)" % [aim, last.y - FEET.y])
		check(signf(last.x - FEET.x) == signf(aim.x), "aiming %s: on the side it looked at (%.0f)" % [aim, last.x - FEET.x])
		check(most < MOST_A_FRAME, "aiming %s: never a jump (%.0f px in a frame)" % [aim, most])
		check(absf(down_at - GoingOut.BOWS.y) < 0.05, "aiming %s: dented as it lands (%.2f s)" % [aim, down_at])
		check(lives > GoingOut.BOWS.y + GoingOut.CAP_LIES, "aiming %s: it stays a while (%.1f s)" % [aim, lives])


## Struck down with its cap off its head, that comes back to it from where it was, and it goes as ever; what stood bare in
## its place is gone by then, and the light under it grows whole again, neither in a jump.
func test_with_its_cap_off_that_comes_home_first() -> void:
	for stage: int in [Snuffing.Stage.LOWERS, Snuffing.Stage.COVERS, Snuffing.Stage.RAISES] as Array[int]:
		_begin(Vector2.RIGHT, stage)
		var cap: Sprite2D = _cap()
		var bare := going.find_child("Bare", true, false) as Sprite2D
		check(bare != null and bare.visible, "stage %d: its head is bare" % stage)
		var from: Vector2 = cap.global_position
		check(stage == Snuffing.Stage.RAISES or from.distance_to(FLAME) < 40.0, "stage %d: its cap is off" % stage)
		var last: Vector2 = from
		var most: float = 0.0
		var dims: float = LightSpot.reach_of(light)
		var jump: float = 0.0
		var lives: float = 0.0
		while going.step(STEP) and lives < 20.0:
			lives += STEP
			most = maxf(most, cap.global_position.distance_to(last))
			last = cap.global_position
			jump = maxf(jump, absf(LightSpot.reach_of(light) - dims))
			dims = LightSpot.reach_of(light)
			if absf(lives - GoingOut.SINKS.y) < STEP * 0.6:
				check(not bare.visible, "stage %d: nothing bare as it is home" % stage)
		check(most < MOST_A_FRAME, "stage %d: never a jump (%.0f px in a frame)" % [stage, most])
		check(absf(last.y - (FEET.y - GoingOut.CAP_OVER)) < 8.0 and last.x > FEET.x + 30.0, "stage %d: it lies by its body (%s)" % [stage, last - FEET])
		check_equal(LightSpot.reach_of(light), 80.0, "stage %d: the light is whole" % stage)
		check(jump < 8.0, "stage %d: and grew (%.1f px in a frame)" % [stage, jump])
