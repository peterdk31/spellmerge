extends "res://tests/support/suite.gd"
## A living staff's motion (docs/milestones/enemy-looks.md; gameplay/actor/staff_motion.gd, staff_part.gd):
## it leans into the way it goes, rears back from its aim as it winds up and whips over at the cast, is
## knocked the way a hit went, reels dazed or as its wind-up is broken, and comes to rest again; nothing
## jumps from a frame to the next, however many hits land; frozen it is held. A loose part swings behind the body and
## settles, opens with the wind-up, and what grows grows.

const DT: float = 1.0 / 60.0
const MANNERS: Array[StaffManner] = [
	preload("res://content/enemies/manners/stray.tres"),
	preload("res://content/enemies/manners/light.tres"),
	preload("res://content/enemies/manners/heavy.tres"),
	preload("res://content/enemies/manners/strides.tres"),
	preload("res://content/enemies/manners/planted.tres"),
	preload("res://content/enemies/manners/hovering.tres"),
	preload("res://content/enemies/manners/bending.tres"),
]


func _awake(manner: StaffManner = MANNERS[0]) -> StaffMotion:
	var motion := StaffMotion.new(manner)
	_run(motion, 60)
	return motion


func _run(motion: StaffMotion, steps: int, velocity: Vector2 = Vector2.ZERO, progress: float = -1.0, dazed: bool = false) -> void:
	for i in steps:
		motion.step(DT, velocity, Vector2.RIGHT, progress, dazed, true, false, false)


func test_it_leans_into_its_way_and_hops() -> void:
	var motion := _awake()
	var highest: float = 0.0
	var most: float = -INF
	var least: float = INF
	for i in 90:
		_run(motion, 1, Vector2(motion.manner.full_speed, 0.0))
		highest = maxf(highest, motion.hop)
		if i > 30:
			most = maxf(most, motion.lean)
			least = minf(least, motion.lean)
	check(highest > motion.manner.hop * 0.95 and highest <= motion.manner.hop, "it hops its manner's hop (%f)" % highest)
	check(least > 0.0 and absf((most + least) * 0.5 - motion.manner.lean) < 2.5, "leaning right (%f to %f)" % [least, most])
	_run(motion, 90)
	check(motion.hop < 0.01 and absf(motion.lean) < motion.manner.sway + 0.5, "standing again, upright on its tip (%f, %f)" % [motion.hop, motion.lean])


func test_a_wind_up_rears_back_and_the_cast_whips_over() -> void:
	var motion := _awake()
	for i in 45:
		_run(motion, 1, Vector2.ZERO, float(i) / 45.0)
	check(motion.lean < -motion.manner.rear * 0.7, "reared back from its aim (%f)" % motion.lean)
	check(motion.tall < 0.0 and motion.slide.x < 0.0, "crouched and drawn back (%f, %s)" % [motion.tall, motion.slide])
	check(motion.charge > 0.9 and motion.moved_drawn() != motion.slide * motion.awake, "charged and trembling")
	motion.release(Vector2.RIGHT)
	var over: float = -INF
	var back: float = INF
	for i in 30:
		_run(motion, 1)
		over = maxf(over, motion.lean)
		back = minf(back, motion.slide.x)
	check(over > 4.0, "it whips over into its aim (%f)" % over)
	check(back < -motion.manner.draw_back, "knocked back (%f)" % back)
	_run(motion, 90)
	check(motion.charge == 0.0 and motion.moved_drawn() == motion.slide * motion.awake, "and nothing of it is left")


func test_a_hit_knocks_it_the_way_it_went() -> void:
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		var motion := _awake()
		motion.struck(way)
		_run(motion, 5)
		check(signf(motion.lean) == way.x and absf(motion.lean) > 5.0, "hit %s it leans that way (%f)" % [way, motion.lean])
		check(signf(motion.slide.x) == way.x, "and is shoved along")
		check(is_zero_approx(motion.daze), "it does not reel")


func test_a_broken_wind_up_makes_it_reel_and_a_cast_one_does_not() -> void:
	var broken := _awake()
	_run(broken, 20, Vector2.ZERO, 0.5)
	broken.struck(Vector2.LEFT)
	_run(broken, 20)
	check(broken.daze > 0.5, "broken by a hit it reels (%f)" % broken.daze)
	_run(broken, 60)
	check(broken.daze == 0.0, "for a moment")
	var cast := _awake()
	_run(cast, 20, Vector2.ZERO, 0.9)
	cast.struck(Vector2.LEFT)
	_run(cast, 1)
	cast.release(Vector2.RIGHT)
	_run(cast, 20)
	check(cast.daze == 0.0, "its cast gone it does not, hit or not")
	var calm := _awake()
	_run(calm, 20, Vector2.ZERO, 0.5)
	_run(calm, 20)
	check(calm.daze == 0.0, "nor does one that let its wind-up go unhit")
	var dazed := _awake()
	_run(dazed, 30, Vector2.ZERO, -1.0, true)
	check(dazed.daze == 1.0, "a dazed one reels all along")


func test_many_hits_and_a_freeze_never_throw_it_over() -> void:
	var motion := _awake(MANNERS[1])
	for i in 60:
		motion.struck(Vector2.LEFT)
		motion.struck(Vector2.LEFT)
		_run(motion, 1)
		check(absf(motion.lean) <= StaffMotion.MOST_LEAN and motion.slide.length() <= StaffMotion.MOST_SLIDE + 0.001, "under fire it keeps its feet (%f, %s)" % [motion.lean, motion.slide])
	_run(motion, 120)
	motion.held = true
	var stood: float = motion.lean
	for i in 20:
		motion.struck(Vector2.LEFT)
		_run(motion, 1)
	check_equal(motion.lean, stood, "held as it stands")
	motion.held = false
	_run(motion, 1)
	check(absf(motion.lean - stood) < 1.0, "and let go it stands on (%f, %f)" % [stood, motion.lean])


## Smooth (docs/STYLE.md): through every state, one frame to the next is a small step.
func test_nothing_jumps() -> void:
	for manner in MANNERS:
		var motion := StaffMotion.new(manner)
		var turn: float = 0.0
		var stretch: Vector2 = Vector2.ONE
		var most_turn: float = 0.0
		var most_stretch: float = 0.0
		for i in 400:
			if i == 180:
				motion.release(Vector2.RIGHT)
			elif i == 220 or i == 226:
				motion.struck(Vector2.LEFT)
			elif i == 30:
				motion.land()
			var velocity: Vector2 = Vector2(80.0, 0.0) if i > 60 and i < 130 else Vector2.ZERO
			motion.step(DT, velocity, Vector2.RIGHT, float(i - 130) / 50.0 if i >= 130 and i < 180 else -1.0, i > 260 and i < 330, true, false, i < 30)
			most_turn = maxf(most_turn, rad_to_deg(absf(motion.turn_drawn() - turn)))
			most_stretch = maxf(most_stretch, (motion.stretch_drawn() - stretch).length())
			turn = motion.turn_drawn()
			stretch = motion.stretch_drawn()
		check(most_turn < 13.0, "%s: turns at most %f degrees a frame" % [manner.resource_path.get_file(), most_turn])
		check(most_stretch < 0.09, "%s: stretches at most %f a frame" % [manner.resource_path.get_file(), most_stretch])


func test_planted_it_only_bends() -> void:
	var motion := StaffMotion.new(MANNERS[3])
	for i in 60:
		motion.step(DT, Vector2.ZERO, Vector2.RIGHT, float(i) / 60.0, false, false, true, false)
	check(motion.turn_drawn() == 0.0 and motion.stretch_drawn() == Vector2.ONE, "its foot stays in the ground")
	check(motion.bend_drawn() < 0.0, "its top bends back (%f)" % motion.bend_drawn())
	check(motion.hop == 0.0 and motion.slide.length() < 0.01, "it neither hops nor slides")


func test_its_tip_stays_where_it_stands() -> void:
	check(StaffMotion.place(Vector2.ZERO, 0.4, 0.2, Vector2(1.1, 0.9)) == Vector2.ZERO, "the tip")
	check(StaffMotion.place(Vector2(0.0, -14.0), 0.4, 0.0, Vector2.ONE).is_equal_approx(Vector2(0.0, -14.0).rotated(0.4)), "the rest turns about it")


func _part(motion: StaffMotion) -> Array:
	var part := own(StaffPart.new()) as StaffPart
	var body := BodyPose.new()
	body.motion = motion
	body.aim = Vector2.RIGHT
	return [part, body]


func test_a_loose_part_swings_and_settles() -> void:
	var still := MANNERS[0].duplicate() as StaffManner
	still.sway = 0.0
	var motion := _awake(still)
	_run(motion, 60)
	var made: Array = _part(motion)
	var part := made[0] as StaffPart
	part.hang = 1.0
	part.whip = 10.0
	part.flinch = 300.0
	part.take_rest()
	part.show_pose(made[1] as BodyPose)
	motion.struck(Vector2.RIGHT)
	var most: float = 0.0
	for i in 40:
		_run(motion, 1)
		part.show_pose(made[1] as BodyPose)
		most = maxf(most, absf(part.rotation_degrees))
	check(most > 5.0, "a hit throws it (%f)" % most)
	for i in 240:
		_run(motion, 1)
		part.show_pose(made[1] as BodyPose)
	check(absf(part.rotation_degrees) < 1.0, "it settles (%f)" % part.rotation_degrees)


func test_a_part_opens_and_a_part_grows_with_the_wind_up() -> void:
	var motion := _awake()
	var made: Array = _part(motion)
	var jaw := made[0] as StaffPart
	jaw.opens = 24.0
	jaw.take_rest()
	var ice := _part(motion)[0] as StaffPart
	ice.grows = true
	ice.grows_from = 0.2
	ice.grows_to = 0.8
	ice.take_rest()
	var body := made[1] as BodyPose
	ice.show_pose(body)
	check(not ice.visible, "nothing of it at rest")
	var last: float = 0.0
	var jump: float = 0.0
	for i in 60:
		_run(motion, 1, Vector2.ZERO, float(i) / 60.0)
		jaw.show_pose(body)
		ice.show_pose(body)
		jump = maxf(jump, absf(ice.scale.x - last) if ice.visible else 0.0)
		last = ice.scale.x if ice.visible else 0.0
	check(jaw.rotation_degrees > 12.0, "the jaw gapes (%f)" % jaw.rotation_degrees)
	check(ice.visible and absf(ice.scale.x - 1.0) < 0.02, "the ice stands whole (%s)" % ice.scale)
	check(jump < 0.3, "it grew, never popped (%f a frame)" % jump)
	motion.release(Vector2.RIGHT)
	for i in 60:
		_run(motion, 1)
		ice.show_pose(body)
	check(not ice.visible, "and is gone after the cast")


func test_a_part_with_no_motion_is_a_plain_one() -> void:
	var part := own(StaffPart.new()) as StaffPart
	part.opens = 30.0
	part.hang = 1.0
	part.take_rest()
	var body := BodyPose.new()
	body.progress = 1.0
	part.show_pose(body)
	check(part.rotation == 0.0 and part.scale == Vector2.ONE and part.visible, "as the scene made it")
