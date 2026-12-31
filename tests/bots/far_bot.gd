extends "res://tests/bots/elite_fights.gd".Reading
## A player who keeps far away: a fighter (bench/bots/bot.gd) that holds its attack staff down all the time, aimed at the
## boss, and walks by what it reads in the air (tests/support/threat_reader.gd): as far from the boss as the picture lets
## both be seen, round it one way and then the other, apart from the others, and out of the way of what comes. It dashes
## only when walking no longer saves it, and only to where nothing threatens.

const ThreatReader := preload("res://tests/support/threat_reader.gd")
## Ticks it goes round one way.
const TURNS: int = 150
## The hand of its attack staff (strong_builds.gd), and how much of the way its aim leads a boss that walks.
const HAND: int = 1
const LEADS: float = 0.7

## The hand of its dash, how near (ticks) a hit is that it dashes from, and the ticks it holds a dash.
const DASH: int = 0
const HURRY: Array[int] = [4, 9, 14]
const DASHING: int = 5
const WAYS: int = 16
## The ticks a dash takes, and at how many places of it it is looked at.
const TAKES: float = 18.0
const LOOKS: int = 4

## Whether it dashes at all (`--no-dash`).
var dashes: bool = true
## The room (null: none, as in a test), whose holes no dash ends in.
var grid: RoomGrid = null
## Everybody who plays, itself among them: it keeps apart from the others.
var party: Array[Actor] = []
var _dash_left: int = 0
var _dash_way: Vector2 = Vector2.ZERO
var _foe_was: Vector2 = Vector2.INF


func fill_frame(frame: InputFrame, delta: float) -> void:
	if reader != null:
		@warning_ignore("integer_division")
		(reader as ThreatReader).side = 1.0 if (ticks / TURNS + player) % 2 == 0 else -1.0
		(reader as ThreatReader).mates = _mates()
	super.fill_frame(frame, delta)
	# (The brain's dash goes the way the reader walks, which the brain never looked down.)
	frame.held_bits &= ~(1 << DASH)
	frame.pressed_bits &= ~(1 << DASH)
	if not is_instance_valid(foe) or not is_instance_valid(wizard) or foe.is_dying() or wizard.is_down():
		_foe_was = Vector2.INF
		return
	if dashes and reader != null:
		_dash(frame)
	var sense: CastSense = wizard.caster.next_cast_sense(HAND)
	var at: Vector2 = foe.place() + foe.body_offset
	var way: Vector2 = at - wizard.place() - wizard.body_offset
	if _foe_was.is_finite() and sense != null and sense.speed > 0.0:
		way += (at - _foe_was).limit_length(4.0) / delta * way.length() / sense.speed * LEADS
	_foe_was = at
	frame.set_aim(way.normalized())
	frame.held_bits |= 1 << HAND


## Where the others of its party stand (one reader serves them all, so each says its own before it walks).
func _mates() -> PackedVector2Array:
	var out := PackedVector2Array()
	for mate in party:
		if is_instance_valid(mate) and mate != wizard:
			out.append(mate.place())
	return out


## Holds the dash, and walks its way, once something is about to strike and a dash ends clear of everything.
func _dash(frame: InputFrame) -> void:
	_dash_left -= 1
	if _dash_left <= 0:
		_dash_left = 0
		_dash_way = _way_clear(wizard.place(), wizard.body_offset, wizard.hurtbox.outer_radius(), wizard.caster.next_cast_sense(DASH)) if wizard.caster.cast_ready(0.0, DASH) else Vector2.ZERO
		if _dash_way == Vector2.ZERO:
			return
		_dash_left = DASHING
	frame.set_move(_dash_way)
	frame.held_bits |= 1 << DASH
	if _dash_left == DASHING:
		frame.pressed_bits |= 1 << DASH


## The way a dash of `sense` from `feet` ends where nothing threatens and meets nothing on the way, the one that keeps
## the farthest from its foe; ZERO with nothing about to strike, or no such way.
func _way_clear(feet: Vector2, offset: Vector2, hurt: float, sense: CastSense) -> Vector2:
	if sense == null or not sense.moves_caster or not HURRY.any(func(ticks: int) -> bool: return reader._gap_at(feet + offset, ticks) < hurt):
		return Vector2.ZERO
	var best := Vector2.ZERO
	var farthest: float = -INF
	for at in WAYS:
		var way := Vector2.from_angle(TAU * at / WAYS)
		var end: Vector2 = feet + way * sense.move_reach
		if not floor_box.has_point(end) or grid != null and grid.is_hole(end) or _is_struck_along(feet + offset, way * sense.move_reach, hurt) or not (reader as ThreatReader).threats(end + offset, hurt).is_empty():
			continue
		var far: float = minf(end.distance_to(foe.place()), ThreatReader.KEEPS) if is_instance_valid(foe) else 0.0
		if far > farthest:
			farthest = far
			best = way
	return best


## Whether a dash from `at` along `way` meets a thing that strikes where it is by then.
func _is_struck_along(at: Vector2, way: Vector2, hurt: float) -> bool:
	for look in range(1, LOOKS):
		var share: float = float(look) / LOOKS
		if reader._gap_at(at + way * share, TAKES * share) < hurt:
			return true
	return false
