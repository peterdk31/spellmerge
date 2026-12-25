extends "res://tests/support/suite.gd"
## The parts of a body with several limbs bound together: the limb (`LeanPart`, `PartLean`), its head
## (`HeadPart`), that head's eyes (`EyesPart`), the cord (`CordPart`), and a toppling body of such parts.
const STEP: float = 1.0 / 60.0
const PICTURE: Texture2D = preload("res://content/bosses/bound_three/flare_staff/staff@2x.svg")

var _limb: LeanPart
var _head: HeadPart
var _eyes: EyesPart
var _pose: BodyPose


func before_each() -> void:
	_limb = own(LeanPart.new()) as LeanPart
	_limb.texture = PICTURE
	_limb.region_enabled = true
	_limb.region_rect = Rect2(0.0, 30.0, 40.0, 66.0)
	_limb.leans = [_lean(&"mine", true, Vector2(40.0, -20.0), Vector2(80.0, -60.0)), _lean(&"other", false, Vector2(-30.0, 30.0), Vector2(-30.0, 30.0))] as Array[PartLean]
	_head = HeadPart.new()
	_head.texture = PICTURE
	_head.region_enabled = true
	_head.region_rect = Rect2(0.0, 0.0, 40.0, 32.0)
	_limb.add_child(_head)
	_eyes = EyesPart.new()
	_eyes.texture = PICTURE
	_eyes.hframes = 2
	_head.add_child(_eyes)
	root.add_child(_limb)
	for part: BodyPart in [_limb, _head, _eyes]:
		part.take_rest()
	_pose = BodyPose.new()
	_pose.aim = Vector2.RIGHT


func _lean(cue: StringName, mine: bool, wind: Vector2, strike: Vector2) -> PartLean:
	var one := PartLean.new()
	one.cue = cue
	one.own = mine
	one.wind = wind
	one.strike = strike
	return one


func _cast(cue: StringName) -> void:
	_pose.acting = BodyGesture.new()
	_pose.acting.cue = cue


## The farthest it turned in one step.
func _show(ticks: int) -> float:
	var most: float = 0.0
	for tick in ticks:
		_pose.time += STEP
		var was: float = _limb.turned
		for part: BodyPart in [_limb, _head, _eyes]:
			part.show_pose(_pose)
		most = maxf(most, absf(_limb.turned - was))
	return most


func test_it_leans_out_in_its_own_cast_by_the_side_aimed_at() -> void:
	for side: float in [1.0, -1.0]:
		_limb.forget_phases()
		_pose.aim = Vector2(side, 0.0)
		_pose.struck = 0.0
		_cast(&"mine")
		_pose.acted = 1.0
		_show(120)
		_near(_limb.turned, 40.0 if side > 0.0 else -20.0, 1.0, "wound up, aiming %s" % side)
		check(_eyes.frame == 1, "its head's eyes narrow: it is its turn")
		_pose.struck = 1.0
		_show(120)
		_near(_limb.turned, 80.0 if side > 0.0 else -60.0, 1.0, "struck, aiming %s" % side)


## A limb that strikes `along_aim` lies along it, whichever way that is, there as its cast leaves.
func test_a_strike_along_the_aim_lies_along_it() -> void:
	var one: PartLean = _limb.leans[0]
	one.along_aim = true
	one.strikes_in = 0.08
	one.strikes_from = 0.9
	for aim: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		_limb.forget_phases()
		_pose.aim = aim
		_pose.struck = 0.0
		_cast(&"mine")
		_pose.acted = 0.85
		_show(120)
		check(_off(aim) > 40.0 or aim == Vector2.UP, "%s: held back first (%.0f degrees off)" % [aim, _off(aim)])
		_pose.acted = 0.95
		_show(6)
		check(_off(aim) < 6.0, "%s: there before the cast leaves (%.0f degrees off)" % [aim, _off(aim)])


func _off(aim: Vector2) -> float:
	return absf(rad_to_deg(Vector2.UP.rotated(deg_to_rad(_limb.turned)).angle_to(aim)))


func test_another_limbs_cast_leans_it_away_with_open_eyes_and_no_glow() -> void:
	_cast(&"other")
	_pose.acted = 1.0
	_show(120)
	_near(_limb.turned, -30.0, 1.0, "it leans out of the way")
	check_equal(_eyes.frame, 0, "its eyes stay open")
	check(_head.self_modulate.is_equal_approx(Color.WHITE), "and its head does not glow")


func test_nothing_jumps_and_the_glow_dies_away() -> void:
	_show(10)
	_cast(&"mine")
	_pose.acted = 1.0
	check(_show(60) < 12.0, "a spring swings it over: no jump")
	var lit: float = _head.self_modulate.r
	check(lit > 1.2, "its head glows, wound up (%s)" % lit)
	_pose.struck = 1.0
	_show(1)
	check(_head.self_modulate.r > 1.0 and _head.self_modulate.r < lit, "the glow dies away, not all at once")
	_show(60)
	_near(_head.self_modulate.r, 1.0, 0.001, "and is gone")


func test_only_the_head_that_casts_draws_the_wind_up() -> void:
	_show(1)
	check(_head.casting() == 0.0, "at rest: none")
	_cast(&"other")
	_pose.acted = 0.5
	_show(5)
	check(_head.casting() == 0.0, "in another's cast: not it")
	_cast(&"mine")
	_show(1)
	check(_head.casting() > 1.0, "in its own, from the first frame")


func test_a_straight_strike_is_there_in_its_time() -> void:
	_limb.leans[0].strikes_in = 0.034
	_cast(&"mine")
	_pose.acted = 0.9
	_show(120)
	_pose.acted = 0.97
	_show(3)
	_near(_limb.turned, 80.0, 0.01, "down in two or three frames")


func test_it_pulls_harder_the_less_health_is_left() -> void:
	var most: Array[float] = []
	for whole: float in [1.0, 0.8, 0.55]:
		_pose.whole = whole
		var hardest: float = 0.0
		for tick in 300:
			_pose.time += STEP
			hardest = maxf(hardest, LeanPart.pull_of(_pose))
		most.append(hardest)
	check_equal(most[0], 0.0, "whole, nothing strains")
	check(most[1] > 0.0 and most[2] > most[1], "then more and more (%s)" % [most])
	_cast(&"mine")
	check_equal(LeanPart.pull_of(_pose), 0.0, "never in a cast")


func test_a_change_is_three_pulls_each_farther_then_a_held_breath() -> void:
	_pose.pose = BodyPose.Pose.TRANSITION
	var peaks: Array[float] = []
	var was: float = 0.0
	var rising: bool = false
	for i in 1001:
		_pose.acted = i / 1000.0
		var now: float = LeanPart.pull_of(_pose)
		if now < was and rising:
			peaks.append(was)
		rising = now > was or (now == was and rising)
		was = now
	check_equal(peaks.size(), 2, "it is pulled back twice")
	check(peaks.size() == 2 and peaks[0] < peaks[1] and peaks[1] < 1.0, "each pull is farther")
	check_equal(was, 1.0, "and the last is held")


func test_dazed_it_swings_out_meets_the_others_and_hangs() -> void:
	_limb.wide = -40.0
	_limb.clash = 15.0
	_limb.droops = -70.0
	_limb.clashes = MoteSource.new()
	_show(5)
	_pose.daze = 1.0
	_show(17)
	check(_limb.turned < -15.0, "swung wide (%s)" % _limb.turned)
	var children: int = _limb.get_child_count()
	_show(9)
	check(_limb.turned > 0.0, "met the others (%s)" % _limb.turned)
	_show(2)
	check_equal(_limb.get_child_count(), children + 1, "sparks fly")
	_show(120)
	check(_limb.turned < -60.0, "hangs limp (%s)" % _limb.turned)
	check_equal(_limb.get_child_count(), children, "the sparks are over")
	check_equal(_eyes.frame, 1, "its eyes narrowed")


func test_the_cord_thins_and_throws_threads_as_they_pull() -> void:
	var cord := own(CordPart.new()) as CordPart
	cord.texture = PICTURE
	cord.hframes = 2
	cord.threads = MoteSource.new()
	root.add_child(cord)
	cord.take_rest()
	cord.show_pose(_pose)
	var rest: Vector2 = cord.scale
	check(cord.frame == 0 and cord.get_child_count() == 0, "at rest it is whole (frame %d)" % cord.frame)
	_pose.pose = BodyPose.Pose.TRANSITION
	_pose.acted = 1.0
	for tick in 20:
		_pose.time += STEP
		cord.show_pose(_pose)
	check(cord.frame == 1 and cord.scale.x > rest.x * 1.2, "pulled, it is thin and wide (frame %d, %s of %s)" % [cord.frame, cord.scale, rest])
	check_equal(cord.get_child_count(), 1, "its threads fly")


func test_a_cast_begun_in_a_pull_never_snaps_the_cord() -> void:
	var cord := own(CordPart.new()) as CordPart
	cord.texture = PICTURE
	cord.hframes = 2
	root.add_child(cord)
	cord.take_rest()
	cord.show_pose(_pose)
	var rest: float = cord.scale.x
	_pose.whole = 0.5
	while LeanPart.pull_of(_pose) < 0.6:
		_pose.time += STEP
		cord.show_pose(_pose)
	var was: float = cord.scale.x
	check(was > rest * 1.2, "pulled wide")
	_cast(&"mine")
	for tick in 30:
		_pose.time += STEP
		cord.show_pose(_pose)
		check(absf(cord.scale.x - was) < rest * 0.07, "it lets go over some frames")
		was = cord.scale.x
	check(is_equal_approx(was, rest), "and is as it was")


## A copy of a body (a totem's) laid the whole picture for each part cut out of it.
func test_a_copy_of_a_body_lays_its_parts_regions() -> void:
	var body: Node = own((load("res://content/bosses/bound_three/flare_staff/flare_staff.tscn") as PackedScene).instantiate())
	var laid: Image = PartsPicture.of(body.get_node(^"Sprite") as Sprite2D).get_image()
	var whole: Image = PICTURE.get_image()
	check_equal(laid.get_used_rect().size, whole.get_used_rect().size, "one staff, as big as its picture")


## A toppling body cut out of one picture showed the whole picture for each part: two heads.
func test_a_toppling_body_keeps_its_parts_regions() -> void:
	_head.goes_along = true
	var going := own(PartToppling.of(_limb, 0.0)) as PartToppling
	check(going.region_enabled and going.region_rect == _limb.region_rect, "the part that topples")
	var along := going.get_child(0) as Sprite2D
	check(along.region_enabled and along.region_rect == _head.region_rect, "and what goes along with it")


func _near(actual: float, expected: float, by: float, message: String) -> void:
	check(absf(actual - expected) <= by, "%s: %s, not %s" % [message, actual, expected])
