extends "res://tests/support/suite.gd"
## The looks a body's gestures and phases bring (`BodyGesture`'s twirl and weight, `RibbonPart`, `SwungTrace`,
## `PhasedPart`): a twirl ends upright and is cut short in no jump, a ribbon hangs from its tie and no longer than
## it is, light is left only by what swings, and what a phase brings comes a little at a time.

const STEP: float = 1.0 / 60.0


func _hung(part: BodyPart) -> BodyPart:
	var over := own(Node2D.new()) as Node2D
	over.position = Vector2(200.0, 100.0)
	over.add_child(part)
	root.add_child(over)
	part.take_rest()
	return part


func _twirl() -> BodyGesture:
	var one := BodyGesture.new()
	one.twirls = 2.0
	one.twirl_at = 30.0
	one.slams = 0.2
	one.gathers = 0.1
	return one


func test_a_twirl_ends_upright_and_a_strike_is_felt() -> void:
	var body := BodyPose.new()
	body.aim = Vector2.RIGHT
	var one := _twirl()
	for i in 60:
		body.gesture(one, STEP, float(i + 1) / 60.0)
	check(absf(body.spun - 720.0) < 0.01, "both turns done (%s)" % body.spun)
	body.gesture(null, STEP)
	check(body.strikes and body.acting == one, "it strikes")
	body.gesture(null, STEP)
	check(not body.strikes, "once")
	check(is_zero_approx(body.spun), "upright (%s)" % body.spun)
	for i in 120:
		body.gesture(null, STEP)
	check(absf(body.pressed) < 0.01, "and stands as tall as it was")


func test_a_twirl_cut_short_comes_round() -> void:
	var body := BodyPose.new()
	body.aim = Vector2.LEFT
	for i in 20:
		body.gesture(_twirl(), STEP, float(i + 1) / 60.0)
	var last: float = body.spun
	check(last < 0.0, "it turns the way it aims")
	var most: float = 0.0
	for i in 60:
		body.gesture(null, STEP)
		most = maxf(most, absf(angle_difference(deg_to_rad(last), deg_to_rad(body.spun))))
		last = body.spun
	check(not body.strikes and body.spun == 0.0, "upright, having struck nothing")
	check(rad_to_deg(most) <= BodyPose.SPIN_HOME * STEP + 0.01, "in no jump (%s)" % rad_to_deg(most))


func test_a_twirl_goes_on_the_way_it_began() -> void:
	var body := BodyPose.new()
	body.aim = Vector2.RIGHT
	var last: float = 0.0
	var most: float = 0.0
	for i in 60:
		if i == 30:
			body.aim = Vector2.LEFT
		body.gesture(_twirl(), STEP, float(i + 1) / 60.0)
		most = maxf(most, absf(body.spun - last))
		last = body.spun
	check(most < 40.0 and last > 0.0, "nobody turns it back by crossing over it (%s in one step)" % most)


func test_a_stagger_late_in_a_wind_up_strikes_nothing() -> void:
	var body := BodyPose.new()
	body.aim = Vector2.RIGHT
	for i in 54:
		body.gesture(_twirl(), STEP, float(i + 1) / 60.0)
	body.daze = 0.1
	body.gesture(null, STEP)
	check(not body.strikes and body.acting == null, "nothing")
	body.daze = 0.0
	body.gesture(null, STEP)
	check(not body.strikes, "nor once it is over")


func test_it_reaches_for_what_comes_and_holds_still_before_it_strikes() -> void:
	var one := BodyGesture.new()
	one.reaches = 20.0
	one.reaches_for = 0.5
	one.rock = 8.0
	one.rocks = 3.0
	one.holds = 0.3
	var plain := one.duplicate() as BodyGesture
	plain.reaches = 0.0
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		var body := BodyPose.new()
		var other := BodyPose.new()
		body.aim = -way
		other.aim = -way
		var leaned: float = 0.0
		for i in 180:
			body.gesture(one, STEP, float(i + 1) / 180.0, way)
			other.gesture(plain, STEP, float(i + 1) / 180.0, way)
			if i < 90:
				leaned = maxf(leaned, (body.tipped - other.tipped) * way.x)
			if i == 178:
				check(absf(body.tipped) < 0.5, "still as it ends (%s)" % body.tipped)
		check(leaned > 10.0, "it leans to where it comes from, not to its aim (%s)" % leaned)


func test_no_light_on_what_is_not_there_yet() -> void:
	var part := PhasedPart.new()
	_hung(part)
	var trace := SwungTrace.new()
	part.add_child(trace)
	trace.take_rest()
	var body := BodyPose.new()
	body.acting = BodyGesture.new()
	for held: bool in [false, true]:
		if held:
			part.texture = ImageTexture.create_from_image(Image.create_empty(8, 8, false, Image.FORMAT_RGBA8))
			(part.get_parent() as Node2D).position.x += 40.0
		for i in 5:
			body.time += STEP
			(part.get_parent() as Node2D).position.x += 12.0
			trace.show_pose(body)
			if held and i == 0:
				check(not trace.is_bright(), "none from where it was before it came")
		check_equal(trace.is_bright(), held, "light once a phase brought it: %s" % held)


func test_a_ribbon_goes_down_with_what_it_hangs_from() -> void:
	var post := BodyPart.new()
	post.topples = 0.0
	post.texture = ImageTexture.create_from_image(Image.create_empty(8, 40, false, Image.FORMAT_RGBA8))
	var ribbon := RibbonPart.new()
	ribbon.goes_along = true
	post.add_child(ribbon)
	_hung(post)
	ribbon.show_pose(BodyPose.new())
	var going := own(post.depart()) as PartToppling
	check_equal(going.get_child_count(), 1, "it is taken along")
	check(going.get_child(0).get_signal_connection_list(&"draw").size() == 1, "and drawn")


func test_a_ribbon_hangs_from_its_tie_no_longer_than_it_is() -> void:
	var ribbon := RibbonPart.new()
	ribbon.length = 40.0
	_hung(ribbon)
	var body := BodyPose.new()
	var over := ribbon.get_parent() as Node2D
	for i in 300:
		body.time += STEP
		if i < 120:
			over.position.x += 3.0 * sin(float(i) * 0.3)
		ribbon.show_pose(body)
	var points: PackedVector2Array = ribbon.points()
	check(points[0].distance_to(ribbon.global_position) < 0.01, "tied")
	var far: float = points[0].distance_to(points[points.size() - 1])
	check(far < 44.0 and points[points.size() - 1].y > points[0].y + 30.0, "it hangs down again (%s)" % far)


func test_a_ribbon_flies_as_it_is_pulled_and_comes_to_rest() -> void:
	for long: float in [16.0, 24.0, 30.0]:
		var bent: Array[float] = []
		for flies: float in [0.0, 26.0]:
			var ribbon := RibbonPart.new()
			ribbon.length = long
			ribbon.flies = flies
			ribbon.phase = 0.4
			_hung(ribbon)
			var body := BodyPose.new()
			var most: float = 0.0
			for i in 60:
				body.time += STEP
				(ribbon.get_parent() as Node2D).position.x += 6.0
				ribbon.show_pose(body)
				most = maxf(most, _bend(ribbon.points()))
			bent.append(most)
			for i in 300:
				body.time += STEP
				ribbon.show_pose(body)
			var fastest: float = 0.0
			for i in 120:
				var before: Vector2 = ribbon.points()[-1]
				body.time += STEP
				ribbon.show_pose(body)
				fastest = maxf(fastest, before.distance_to(ribbon.points()[-1]) / STEP)
			check(fastest < 14.0, "%s px long: calm once its tie is still (%s px/s)" % [long, fastest])
		check(bent[1] > bent[0] + 1.0, "%s px long: it ripples as it is pulled (%s)" % [long, bent])


## How far a ribbon's points lie off the straight line between its ends, at most.
func _bend(points: PackedVector2Array) -> float:
	var most: float = 0.0
	for at in points:
		most = maxf(most, at.distance_to(Geometry2D.get_closest_point_to_segment(at, points[0], points[-1])))
	return most


func test_light_is_left_only_by_what_swings() -> void:
	var trace := SwungTrace.new()
	_hung(trace)
	var over := trace.get_parent() as Node2D
	var body := BodyPose.new()
	for i in 30:
		body.time += STEP
		over.position.x += 12.0
		trace.show_pose(body)
	check(not trace.is_bright(), "none as it only goes")
	body.acting = BodyGesture.new()
	for i in 5:
		body.time += STEP
		over.position.x += 12.0
		trace.show_pose(body)
	check(trace.is_bright(), "light as it swings")
	over.position.x += 300.0
	body.time += STEP
	trace.show_pose(body)
	check(not trace.is_bright(), "none across a blink")
	for i in 5:
		body.time += STEP
		over.position.x += 12.0
		trace.show_pose(body)
	check(trace.is_bright(), "and it swings on from there")
	for i in 30:
		body.time += STEP
		trace.show_pose(body)
	check(not trace.is_bright(), "and it goes out")


func test_what_a_phase_brings_comes_a_little_at_a_time() -> void:
	var art: Texture2D = ImageTexture.create_from_image(Image.create_empty(40, 10, false, Image.FORMAT_RGBA8))
	var look := PhaseLook.new()
	look.parts = {&"Bound": art} as Dictionary[StringName, Texture2D]
	for at_once: bool in [false, true]:
		var part := PhasedPart.new()
		part.name = "Bound"
		part.hframes = 4
		part.comes_in = Vector2(0.5, 1.0)
		_hung(part)
		var body := BodyPose.new()
		body.time = 3.0
		part.show_pose(body)
		check(part.texture == null, "nothing before it")
		part.take_phase(look, at_once)
		var frames: Array[int] = []
		for i in 90:
			part.show_pose(body)
			if frames.is_empty() or frames[-1] != part.frame:
				frames.append(part.frame)
			body.time += STEP
		check_equal(frames, ([3] if at_once else [0, 1, 2, 3]) as Array[int], "through its frames, or there at once after a snapshot")


## A blow that comes down on the floor (`BodyGesture.lands`): late in its fall when it says so (`lands_late`), a blow all
## the way down; and as it tugs at where it is stuck it comes up a little, and lies there again.
func test_a_blow_that_lands_falls_late_and_tugs() -> void:
	var half: Array[float] = []
	for late: float in [1.0, 3.0] as Array[float]:
		var one := BodyGesture.new()
		one.cue = &"falls"
		one.lands = 0.4
		one.lands_late = late
		one.follows = 1.0
		one.tugs = 2
		var body := BodyPose.new()
		body.aim = Vector2.RIGHT
		for i in 60:
			body.gesture(one, STEP, float(i + 1) / 60.0)
			if i == 44:
				half.append(body.landed)
				check(body.is_striking(), "a blow as it falls")
			elif i == 20:
				check(not body.is_striking(), "none as it winds up")
		check_equal(body.landed, 1.0, "it is down as the cast leaves")
		var least: float = 1.0
		var last: float = 1.0
		for i in 50:
			body.gesture(null, STEP)
			least = minf(least, body.landed)
			check(absf(body.landed - last) < 0.1, "no jump")
			last = body.landed
		check(least < 0.95 and least > 0.7, "it tugs, and stays stuck (%.2f)" % least)
	check(half[1] < half[0] * 0.6, "%.2f of the way there, %.2f evenly" % [half[1], half[0]])
