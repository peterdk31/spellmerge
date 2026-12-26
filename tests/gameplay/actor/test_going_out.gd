extends "res://tests/support/suite.gd"
## How a bowed body with a cap goes when it dies (`GoingOut`, the Snuffer): its cap sinks over its head, its shaft bows
## till that is on the floor, and it stays lying there, dented, after the rest is gone; with no jump, on either side.
const STEP: float = 1.0 / 60.0
const FEET := Vector2(300.0, 240.0)
## The farthest its cap goes in a frame as it falls (px).
const MOST_A_FRAME: float = 24.0

var going: GoingOut
var body: Node2D
var dent: Texture2D


func _begin(aim: Vector2) -> void:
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
	head.add_child(cap)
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
