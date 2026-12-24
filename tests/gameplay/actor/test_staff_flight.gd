extends "res://tests/support/suite.gd"
## A living staff that flies lying down (gameplay/actor/staff_flight.gd): level and head first either way,
## round by its tail, never upside down, upright as it casts and as it comes in.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const FLYERS: Array[EnemyBase] = [
	preload("res://content/enemies/moth_rod/moth_rod.tres"),
	preload("res://content/enemies/parasol/parasol.tres"),
]
const DT: float = 1.0 / 60.0


func _motion(data: EnemyBase) -> StaffMotion:
	var body: Node = own(data.scene.instantiate()) as Node
	return StaffMotion.new((body.get_node(^"CreatureLook") as CreatureLook).manner)


func _fly(motion: StaffMotion, velocity: Vector2, seconds: float, progress: float = -1.0, dazed: bool = false, arriving: bool = false) -> void:
	for i in ceili(seconds / DT):
		motion.step(DT, velocity, Vector2.RIGHT, progress, dazed, false, false, arriving)


## Where the head of a body flown by `motion` is from its feet, `up` px up its shaft.
func _at(motion: StaffMotion, up: float) -> Vector2:
	return motion.flight.flown(Transform2D.IDENTITY, Vector2.ZERO) * Vector2(0.0, -up)


func test_it_lies_level_head_first_both_ways() -> void:
	for data in FLYERS:
		var motion: StaffMotion = _motion(data)
		for side: float in [1.0, -1.0]:
			_fly(motion, Vector2(side * 50.0, 0.0), 2.0)
			check(motion.flight.over() * side > 0.9, "%s: it lies the way it goes" % data.id)
			var head: Vector2 = _at(motion, 34.0)
			var tip: Vector2 = _at(motion, 0.0)
			check((head.x - tip.x) * side > 25.0, "%s: head first, its shaft behind" % data.id)
			check(absf(head.y - tip.y) < 12.0, "%s: level (%s, %s)" % [data.id, head, tip])
			# (What is hit of it: a circle round 12 px over its feet.)
			check(head.distance_to(Vector2(0.0, -12.0)) < 14.0, "%s: its head is where it is hit (%s)" % [data.id, head])


func test_it_turns_round_over_its_tail_with_no_jump() -> void:
	for data in FLYERS:
		var motion: StaffMotion = _motion(data)
		_fly(motion, Vector2(50.0, 0.0), 2.0)
		var last: float = motion.flight.turn
		var least: float = 180.0
		for i in 120:
			_fly(motion, Vector2(-50.0, 0.0), DT)
			check(absf(motion.flight.turn - last) < 20.0, "%s: from %f to %f in a frame" % [data.id, last, motion.flight.turn])
			check(absf(motion.flight.turn) < 135.0, "%s: never upside down (%f)" % [data.id, motion.flight.turn])
			last = motion.flight.turn
			least = minf(least, absf(last))
		check(least < 12.0 and last < -60.0, "%s: up over its tail (%f), to the other side (%f)" % [data.id, least, last])


func test_it_rears_up_to_cast_and_hangs_dazed_and_stands_as_it_comes() -> void:
	for data in FLYERS:
		var motion: StaffMotion = _motion(data)
		_fly(motion, Vector2.ZERO, 0.5, -1.0, false, true)
		check(absf(motion.flight.turn) < 1.0, "%s: it comes in standing" % data.id)
		_fly(motion, Vector2(50.0, 0.0), 2.0)
		var level: float = motion.flight.turn
		_fly(motion, Vector2.ZERO, 0.8, 0.9)
		check(motion.flight.turn < level * 0.5, "%s: it rears up as it winds up (%f)" % [data.id, motion.flight.turn])
		_fly(motion, Vector2.ZERO, 2.0)
		check(motion.flight.turn > level * 0.8, "%s: and lies down again (%f)" % [data.id, motion.flight.turn])
		_fly(motion, Vector2.ZERO, 2.0, -1.0, true)
		check(absf(motion.flight.over()) < 0.3, "%s: dazed it hangs from its head" % data.id)


## Level, both wings beat above it: the one that would hang under it is folded past its body. Every frame,
## a little at a time. (They are drawn at half their art's size.)
func test_its_wings_beat_above_it_both_ways() -> void:
	var world := Fixture.new(root)
	var body: Actor = world.enemy(FLYERS[0].scene, FLYERS[0], world.players[0].place() + Vector2(90.0, 0.0))
	world.run_all(2)
	var motion := StaffMotion.new((body.get_node(^"CreatureLook") as CreatureLook).manner)
	var springs := StaffSprings.new()
	var wings: Array[FlightPart] = [body.get_node(^"Sprite/WingLeft") as FlightPart, body.get_node(^"Sprite/WingRight") as FlightPart]
	for wing in wings:
		wing.swing_in(springs)
	for way: float in [1.0, -1.0]:
		_fly(motion, Vector2(way * 50.0, 0.0), 2.0)
		var shortest: float = INF
		var longest: float = 0.0
		var last: float = wings[0].scale.x
		for i in 60:
			_fly(motion, Vector2(way * 50.0, 0.0), DT)
			for wing in wings:
				wing.move_by(motion)
			springs.swing(0, 2, motion.row, way)
			check(not motion.slow, "it is stepped every frame")
			for wing in wings:
				var out: Vector2 = Vector2(wing.side * 12.0 * wing.scale.x, 0.0).rotated(wing.rotation + deg_to_rad(motion.flight.turn))
				check(out.y < -2.0, "to %.0f: %s points up (%s)" % [way, wing.name, out])
			if i > 0:
				check(absf(wings[0].scale.x - last) < 0.06, "a little at a time (%.2f)" % absf(wings[0].scale.x - last))
			last = wings[0].scale.x
			shortest = minf(shortest, absf(last))
			longest = maxf(longest, absf(last))
		check(longest - shortest > 0.12, "to %.0f: it beats (%.2f to %.2f)" % [way, shortest, longest])
	world.free_all()


## Its shaft swings behind as it turns round.
func test_its_shaft_trails() -> void:
	var motion: StaffMotion = _motion(FLYERS[0])
	var body: Node = own(FLYERS[0].scene.instantiate()) as Node
	var shaft := body.get_node(^"Sprite/Shaft") as FlightPart
	var springs := StaffSprings.new()
	shaft.swing_in(springs)
	_fly(motion, Vector2(50.0, 0.0), 2.0)
	var most: float = 0.0
	for i in 60:
		_fly(motion, Vector2(-50.0, 0.0), DT)
		shaft.move_by(motion)
		most = maxf(most, springs.rows[StaffSprings.Part.EXTRA])
	check(most > 10.0, "it lags as the body turns to the left (%.1f degrees)" % most)


## Shut and tight while it gathers, wide open as its cast leaves and for a moment after, then shut again.
func test_the_parasol_bursts_open_as_its_cast_leaves() -> void:
	var world := Fixture.new(root)
	var body: Actor = world.enemy(FLYERS[1].scene, FLYERS[1], world.players[0].place() + Vector2(90.0, 0.0))
	world.run_all(40)
	var gore := body.get_node(^"Sprite/GoreFarLeft") as FlightPart
	var motion := StaffMotion.new((body.get_node(^"CreatureLook") as CreatureLook).manner)
	var springs := StaffSprings.new()
	gore.swing_in(springs)
	var turned: Callable = func(seconds: float, progress: float) -> float:
		for i in roundi(seconds / DT):
			_fly(motion, Vector2.ZERO, DT, progress)
			gore.move_by(motion)
			springs.swing(0, 1, motion.row, 1.0)
		return rad_to_deg(gore.rotation)
	var shut: float = turned.call(1.0, -1.0)
	var tight: float = turned.call(0.8, 0.9)
	check(tight < shut, "it draws tighter as it gathers (%.1f, %.1f)" % [tight, shut])
	motion.release(Vector2.RIGHT)
	check(turned.call(0.07, -1.0) > 45.0, "it is wide open as its cast leaves")
	check(turned.call(0.3, -1.0) > 45.0, "and stays so a moment")
	check(absf(motion.flight.over()) < 0.3, "upright all the while")
	check(turned.call(1.5, -1.0) < shut + 4.0, "then it is shut again")
	world.free_all()


func test_a_hits_push_does_not_turn_it_round() -> void:
	for data in FLYERS:
		var motion: StaffMotion = _motion(data)
		_fly(motion, Vector2.ZERO, 2.0)
		_fly(motion, Vector2(-80.0, 0.0), 0.12)
		check_equal(motion.flight.side, 1.0, "%s: pushed, it keeps the way it lies" % data.id)


## The face is moved, never turned: over its head, whichever way it lies.
func test_its_face_stays_on_its_head_the_right_way_up() -> void:
	var world := Fixture.new(root)
	for data in FLYERS:
		for side: float in [-1.0, 1.0]:
			var body: Actor = world.enemy(data.scene, data, world.players[0].place() + Vector2(side * 90.0, 0.0))
			world.run_all(40)
			var face := body.get_node(^"Face") as Face
			var head := body.get_node(^"Sprite/Head") as Sprite2D
			check_equal(face.global_rotation, 0.0, "%s: its face is not turned" % data.id)
			var eyes: Vector2 = face.position + face.anchor + face.middle_drawn() + face.body_offset
			var ball: Vector2 = body.global_transform.affine_inverse() * head.global_transform * (head.offset if data.id == &"parasol" else Vector2(0.0, -6.8))
			check(eyes.distance_to(ball) < 5.0, "%s: its eyes %s are on its head %s" % [data.id, eyes, ball])
			body.queue_free()
	world.free_all()
