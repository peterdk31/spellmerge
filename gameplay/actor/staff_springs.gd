class_name StaffSprings
extends RefCounted
## The springs of the living staffs (docs/milestones/enemy-looks.md): a body's (`StaffMotion`, one row of
## numbers, `Body`) and its loose parts' (`StaffPart`, a row each, `Part`), stepped in one call a body and
## one for all its parts, by the native module's `BodyKernel.staff_step` and `staff_swing` when it has
## them, else by the twins here (`gd_step`, `gd_swing`), which the kernel mirrors to the bit
## (tests/gameplay/actor/test_staff_springs.gd compares them).
##
## One of these holds the rows of the parts it was given (`add`): a look's, all of its body's; a part
## drawn by itself has one of its own. The numbers are doubles, as GDScript's are; a place or a speed
## that is a Vector2 there is two of them, worked out in single precision as a Vector2 is.

## A body's row (`StaffMotion.row`): its state; what its last step says is drawn (DRAWN_...).
enum Body {
	LEAN, LEAN_SPEED, TALL, TALL_SPEED, SLIDE_X, SLIDE_Y, SLIDE_SPEED_X, SLIDE_SPEED_Y, BEND, CHARGE, DAZE, WALK, AWAKE, HOP, TIME,
	SINCE_CAST, SINCE_HIT, WINDING, UNCAST, REEL_LEFT, SLOW, CASTS, CAST_KICK, HITS, HIT_WAY_X,
	DRAWN_TURN, DRAWN_BEND, DRAWN_WIDE, DRAWN_TALL, DRAWN_X, DRAWN_Y, SIZE,
}
## A manner's numbers, as `StaffManner` has them (`numbers_of`).
enum Manner {
	SWAY, SWAY_RATE, BREATH, LEAN, FULL_SPEED, ROCK, HOP, HOP_SQUASH, REAR, BOW, CROUCH, DRAW_BACK, TREMBLE, REEL, SPRING, DAMPING, GIVE, SIZE,
}
## A part's row: how it swings (below 0 for TIME: not stepped yet), its numbers as `StaffPart` has them,
## how it is turned at rest (radians) and besides its spring (EXTRA, degrees), whether it is not there
## now (HIDDEN), is turned even when its spring waits (ALWAYS), and the turn it was last drawn at.
enum Part {
	SWING, SPEED, TIME, CASTS, HITS, HANG, WHIP, OPENS, FROM_AIM, SNAP, FLINCH, STIFFNESS, DAMPING, FLUTTER, FLUTTER_RATE, PHASE, ODD, REST, EXTRA,
	HIDDEN, ALWAYS, TURN, SIZE,
}
## What a body does, for `step`.
const DAZED: int = 1
const HOPS: int = 2
const PLANTED: int = 4
const ARRIVING: int = 8

## The most seconds a part catches up at once.
const MOST_SWUNG: float = 0.1

## What the kernel is checked against once (`BodyKernel.staff_configure`): the sizes of the rows and every
## number of the motion's and the parts'.
const NUMBERS: Dictionary[String, float] = {
	"BODY": Body.SIZE, "MANNER": Manner.SIZE, "PART": Part.SIZE, "LONGEST": StaffMotion.LONGEST, "MOST_BEND": StaffMotion.MOST_BEND,
	"MOST_LEAN": StaffMotion.MOST_LEAN, "MOST_LEAN_SPEED": StaffMotion.MOST_LEAN_SPEED, "MOST_SLIDE": StaffMotion.MOST_SLIDE,
	"MOST_SLIDE_SPEED": StaffMotion.MOST_SLIDE_SPEED, "LEAST_TALL": StaffMotion.LEAST_TALL, "MOST_TALL": StaffMotion.MOST_TALL,
	"CHARGE_RATE": StaffMotion.CHARGE_RATE, "TREMBLE_FROM": StaffMotion.TREMBLE_FROM, "TREMBLE_X": StaffMotion.TREMBLE_X, "TREMBLE_Y": StaffMotion.TREMBLE_Y,
	"EASE_RATE": StaffMotion.EASE_RATE, "UNCAST": StaffMotion.UNCAST, "HIT_BEFORE": StaffMotion.HIT_BEFORE, "REEL_TIME": StaffMotion.REEL_TIME,
	"TURN_STEP": StaffMotion.TURN_STEP, "TALL_STEP": StaffMotion.TALL_STEP, "SLOW_LEAN": StaffMotion.SLOW_LEAN, "SLOW_TALL": StaffMotion.SLOW_TALL,
	"SLOW_SLIDE": StaffMotion.SLOW_SLIDE, "SLOW_CHARGE": StaffMotion.SLOW_CHARGE, "SLOW_STEP": StaffMotion.SLOW_STEP, "HOP_RATE": StaffMotion.HOP_RATE,
	"MOST_SWING": StaffPart.MOST_SWING, "MOST_SPEED": StaffPart.MOST_SPEED, "SLOW": StaffPart.SLOW, "MOST_SWUNG": MOST_SWUNG,
}

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## False runs the twins with the module loaded (tests compare the two).
static var native: bool = true
## The kernel that has these springs (null: none), and whether the module's was looked at (one switched off
## for a while is looked at later).
static var _kernel: Object = null
static var _asked: bool = false

## The parts' rows, `Part.SIZE` numbers each, and their nodes' instance ids.
var rows: PackedFloat64Array = PackedFloat64Array()
var nodes: PackedInt64Array = PackedInt64Array()


## The native module's kernel, when it is loaded, has the springs and has the same numbers as here.
static func kernel() -> Object:
	var found: Object = WallSlide.kernel() if native and not _asked else null
	if found != null:
		_asked = true
		if found.has_method(&"staff_configure"):
			if found.call(&"staff_configure", NUMBERS):
				_kernel = found
			else:
				push_error("StaffSprings: the native module's numbers are not these; running the GDScript (native/src/staff_springs.cpp)")
	return _kernel if native else null


static func numbers_of(manner: StaffManner) -> PackedFloat64Array:
	return PackedFloat64Array([
		manner.sway, manner.sway_rate, manner.breath, manner.lean, manner.full_speed, manner.rock, manner.hop, manner.hop_squash, manner.rear,
		manner.bow, manner.crouch, manner.draw_back, manner.tremble, manner.reel, manner.spring, manner.damping, manner.give,
	])


## A row more, for the part `node`: where it begins in `rows`.
func add(node: Node2D, row: PackedFloat64Array) -> int:
	var at: int = rows.size()
	rows.append_array(row)
	nodes.append(node.get_instance_id())
	return at


## A body's row `s` moves on by `delta` seconds, by its manner's numbers `m`: see `StaffMotion.step`.
static func step(s: PackedFloat64Array, m: PackedFloat64Array, delta: float, velocity: Vector2, aim: Vector2, progress: float, does: int) -> void:
	var by: Object = kernel()
	if by == null or not by.call(&"staff_step", s, m, delta, velocity, aim, progress, does):
		gd_step(s, m, delta, velocity, aim, progress, does)


## The parts from the row `first` on, `count` of them, swing on by their body's row `s`, which aims `aim_x`
## to the right, and are turned so.
func swing(first: int, count: int, s: PackedFloat64Array, aim_x: float) -> void:
	var by: Object = kernel()
	if by == null or not by.call(&"staff_swing", rows, nodes, first, count, s, aim_x):
		gd_swing(first, count, s, aim_x)


static func gd_step(s: PackedFloat64Array, m: PackedFloat64Array, delta: float, velocity: Vector2, aim: Vector2, progress: float, does: int) -> void:
	var planted: bool = does & PLANTED != 0
	var time: float = s[Body.TIME] + delta
	s[Body.TIME] = time
	s[Body.SINCE_CAST] += delta
	var awake: float = 0.0 if does & ARRIVING != 0 else move_toward(s[Body.AWAKE], 1.0, StaffMotion.EASE_RATE * delta)
	s[Body.AWAKE] = awake
	s[Body.SINCE_HIT] += delta
	_look_for_broken(s, delta, progress >= 0.0)
	var daze: float = move_toward(s[Body.DAZE], 1.0 if does & DAZED != 0 or s[Body.REEL_LEFT] > 0.0 else 0.0, StaffMotion.EASE_RATE * delta)
	s[Body.DAZE] = daze
	var walk: float = move_toward(s[Body.WALK], 1.0 if velocity.length_squared() > 25.0 else 0.0, StaffMotion.EASE_RATE * delta)
	s[Body.WALK] = walk
	# Back fast, then held: most of the way by its middle.
	var wound: float = 1.0 - (1.0 - progress) * (1.0 - progress) if progress > 0.0 else 0.0
	var charged: float = s[Body.CHARGE]
	var charge: float = move_toward(charged, wound, StaffMotion.CHARGE_RATE * delta)
	s[Body.CHARGE] = charge
	var still: float = (1.0 - walk) * (1.0 - charge)
	var lean_to: float = 0.0
	var tall_to: float = 0.0
	if still > 0.0:
		var swayed: float = time * TAU * m[Manner.SWAY_RATE]
		lean_to = m[Manner.SWAY] * still * sin(swayed)
		tall_to = m[Manner.BREATH] * still * sin(swayed * 1.7)
	var hop: float = 0.0
	if not planted:
		lean_to += m[Manner.LEAN] * clampf(velocity.x / maxf(m[Manner.FULL_SPEED], 1.0), -1.3, 1.3)
		if does & HOPS != 0 and walk > 0.0:
			var turn: float = time * StaffMotion.HOP_RATE * PI
			var up: float = absf(sin(turn))
			hop = up * m[Manner.HOP] * walk
			lean_to += m[Manner.ROCK] * walk * cos(turn)
			tall_to += m[Manner.HOP_SQUASH] * walk * (1.4 * up - 0.9)
	s[Body.HOP] = hop
	lean_to -= m[Manner.REAR] * aim.x * charge
	tall_to -= m[Manner.CROUCH] * charge
	var slide_to: Vector2 = -aim * m[Manner.DRAW_BACK] * charge if not planted else Vector2.ZERO
	if daze > 0.0:
		lean_to += m[Manner.REEL] * daze * sin(time * 5.2)
		tall_to -= 0.07 * daze * (1.0 + 0.5 * sin(time * 10.4))
		if not planted:
			slide_to += Vector2(sin(time * 5.2 + 1.2), 0.0) * 1.5 * daze
	var lean: float = s[Body.LEAN]
	var tall: float = s[Body.TALL]
	var slide := Vector2(s[Body.SLIDE_X], s[Body.SLIDE_Y])
	var lean_speed: float = clampf(s[Body.LEAN_SPEED], -StaffMotion.MOST_LEAN_SPEED, StaffMotion.MOST_LEAN_SPEED)
	var tall_speed: float = s[Body.TALL_SPEED]
	var slide_speed: Vector2 = Vector2(s[Body.SLIDE_SPEED_X], s[Body.SLIDE_SPEED_Y]).limit_length(StaffMotion.MOST_SLIDE_SPEED)
	var spring: float = m[Manner.SPRING]
	var damping: float = m[Manner.DAMPING]
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, StaffMotion.LONGEST)
		lean_speed += ((lean_to - lean) * spring - lean_speed * damping) * dt
		lean += lean_speed * dt
		tall_speed += ((tall_to - tall) * spring * 1.6 - tall_speed * damping) * dt
		tall += tall_speed * dt
		slide_speed += ((slide_to - slide) * spring - slide_speed * damping * 1.6) * dt
		slide += slide_speed * dt
		left -= dt
	if absf(lean) > StaffMotion.MOST_LEAN:
		lean = clampf(lean, -StaffMotion.MOST_LEAN, StaffMotion.MOST_LEAN)
		lean_speed = 0.0
	slide = slide.limit_length(StaffMotion.MOST_SLIDE)
	tall = clampf(tall, StaffMotion.LEAST_TALL - 1.0, StaffMotion.MOST_TALL - 1.0)
	s[Body.LEAN] = lean
	s[Body.LEAN_SPEED] = lean_speed
	s[Body.TALL] = tall
	s[Body.TALL_SPEED] = tall_speed
	s[Body.SLIDE_X] = slide.x
	s[Body.SLIDE_Y] = slide.y
	s[Body.SLIDE_SPEED_X] = slide_speed.x
	s[Body.SLIDE_SPEED_Y] = slide_speed.y
	# Its top lags behind its foot, and bows back with the wind-up.
	s[Body.BEND] = clampf(-lean_speed * m[Manner.GIVE] - m[Manner.BOW] * aim.x * charge, -StaffMotion.MOST_BEND, StaffMotion.MOST_BEND)
	var slow: bool = absf(lean_speed) < StaffMotion.SLOW_LEAN and absf(tall_speed) < StaffMotion.SLOW_TALL \
			and slide_speed.length_squared() < StaffMotion.SLOW_SLIDE * StaffMotion.SLOW_SLIDE and absf(charge - charged) < StaffMotion.SLOW_CHARGE * delta \
			and awake >= 1.0 and s[Body.UNCAST] < 0.0
	s[Body.SLOW] = 1.0 if slow else 0.0
	gd_draw(s, m, planted)


## A wind-up broken by a hit makes it reel (`StaffMotion.UNCAST`).
static func _look_for_broken(s: PackedFloat64Array, delta: float, winding: bool) -> void:
	s[Body.REEL_LEFT] = maxf(s[Body.REEL_LEFT] - delta, 0.0)
	if s[Body.WINDING] != 0.0 and not winding and s[Body.SINCE_CAST] > StaffMotion.UNCAST and s[Body.SINCE_HIT] <= StaffMotion.HIT_BEFORE:
		s[Body.UNCAST] = 0.0
	elif winding:
		s[Body.UNCAST] = -1.0
	s[Body.WINDING] = 1.0 if winding else 0.0
	if s[Body.UNCAST] >= 0.0:
		s[Body.UNCAST] += delta
		if s[Body.UNCAST] >= StaffMotion.UNCAST:
			s[Body.UNCAST] = -1.0
			s[Body.REEL_LEFT] = StaffMotion.REEL_TIME


## What a body's row says is drawn: its turn and bend (radians) and its scale, in steps (`TURN_STEP`,
## `TALL_STEP`), its area kept, and how far it slid and trembles (px). Planted, its foot is held in the
## ground: it only bends.
static func gd_draw(s: PackedFloat64Array, m: PackedFloat64Array, planted: bool) -> void:
	var awake: float = s[Body.AWAKE]
	var bend: float = s[Body.BEND]
	if planted:
		bend = clampf(s[Body.LEAN] + bend, -StaffMotion.MOST_BEND, StaffMotion.MOST_BEND)
	s[Body.DRAWN_BEND] = deg_to_rad(snappedf(bend * awake, StaffMotion.TURN_STEP))
	if planted:
		s[Body.DRAWN_TURN] = 0.0
		s[Body.DRAWN_WIDE] = 1.0
		s[Body.DRAWN_TALL] = 1.0
		s[Body.DRAWN_X] = 0.0
		s[Body.DRAWN_Y] = 0.0
		return
	s[Body.DRAWN_TURN] = deg_to_rad(snappedf(s[Body.LEAN] * awake, StaffMotion.TURN_STEP))
	var height: float = 1.0 + snappedf(s[Body.TALL] * awake, StaffMotion.TALL_STEP)
	s[Body.DRAWN_WIDE] = 1.0 / height
	s[Body.DRAWN_TALL] = height
	var at: Vector2 = Vector2(s[Body.SLIDE_X], s[Body.SLIDE_Y]) * awake
	if s[Body.CHARGE] > StaffMotion.TREMBLE_FROM and m[Manner.TREMBLE] > 0.0:
		# The last of its wind-up.
		var share: float = (s[Body.CHARGE] - StaffMotion.TREMBLE_FROM) / (1.0 - StaffMotion.TREMBLE_FROM)
		at += Vector2(sin(s[Body.TIME] * StaffMotion.TREMBLE_X), cos(s[Body.TIME] * StaffMotion.TREMBLE_Y)) * m[Manner.TREMBLE] * share
	s[Body.DRAWN_X] = at.x
	s[Body.DRAWN_Y] = at.y


func gd_swing(first: int, count: int, s: PackedFloat64Array, aim_x: float) -> void:
	for n in range(first, first + count):
		var at: int = n * Part.SIZE
		if not _gd_swung(at, s, aim_x) and rows[at + Part.ALWAYS] == 0.0:
			continue
		var turn: float = rows[at + Part.REST] + deg_to_rad(snappedf(rows[at + Part.SWING] * s[Body.AWAKE] + rows[at + Part.EXTRA], StaffMotion.TURN_STEP))
		if rows[at + Part.TURN] != turn:
			rows[at + Part.TURN] = turn
			var node := instance_from_id(nodes[n]) as Node2D
			if node != null:
				node.rotation = turn


## The spring of the part whose row begins at `at` swings on; false while it waits (it is not there, or is
## slow enough to be stepped at `StaffMotion.SLOW_STEP`).
func _gd_swung(at: int, s: PackedFloat64Array, aim_x: float) -> bool:
	var now: float = s[Body.TIME]
	if rows[at + Part.TIME] < 0.0:
		# On a body that is not slow, every other part's slow steps fall between the others'.
		rows[at + Part.TIME] = now - StaffMotion.SLOW_STEP * 0.5 * rows[at + Part.ODD]
		rows[at + Part.CASTS] = s[Body.CASTS]
		rows[at + Part.HITS] = s[Body.HITS]
	if rows[at + Part.HIDDEN] != 0.0:
		rows[at + Part.TIME] = now
		return false
	var left: float = now - rows[at + Part.TIME]
	var speed: float = rows[at + Part.SPEED]
	var cast: bool = rows[at + Part.CASTS] != s[Body.CASTS]
	var hit: bool = rows[at + Part.HITS] != s[Body.HITS]
	if left < StaffMotion.SLOW_STEP and absf(speed) < StaffPart.SLOW and not cast and not hit:
		return false
	left = minf(left, MOST_SWUNG)
	rows[at + Part.TIME] = now
	var aimed: float = signf(aim_x) if rows[at + Part.FROM_AIM] != 0.0 and absf(aim_x) > 0.1 else 1.0
	if cast:
		rows[at + Part.CASTS] = s[Body.CASTS]
		speed -= rows[at + Part.SNAP] * aimed * s[Body.CAST_KICK]
	if hit:
		rows[at + Part.HITS] = s[Body.HITS]
		speed += rows[at + Part.FLINCH] * s[Body.HIT_WAY_X]
	var goal: float = -rows[at + Part.HANG] * s[Body.LEAN] - rows[at + Part.WHIP] * s[Body.LEAN_SPEED] * 0.01 + rows[at + Part.OPENS] * aimed * s[Body.CHARGE]
	if rows[at + Part.FLUTTER] != 0.0:
		goal += rows[at + Part.FLUTTER] * sin((now * rows[at + Part.FLUTTER_RATE] - rows[at + Part.PHASE]) * TAU)
	speed = clampf(speed, -StaffPart.MOST_SPEED, StaffPart.MOST_SPEED)
	var swung: float = rows[at + Part.SWING]
	var stiffness: float = rows[at + Part.STIFFNESS]
	var damping: float = rows[at + Part.DAMPING]
	while left > 0.0:
		var dt: float = minf(left, StaffMotion.LONGEST)
		speed += ((goal - swung) * stiffness - speed * damping) * dt
		swung += speed * dt
		left -= dt
	if absf(swung) > StaffPart.MOST_SWING:
		swung = clampf(swung, -StaffPart.MOST_SWING, StaffPart.MOST_SWING)
		speed = 0.0
	rows[at + Part.SWING] = swung
	rows[at + Part.SPEED] = speed
	return true
