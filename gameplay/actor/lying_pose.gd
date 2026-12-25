class_name LyingPose
extends RefCounted
## How a staff that lies in wait is drawn (`Ambush`, read off its view row): it falls flat, bows as somebody treads on
## it while its head still holds in the ground, tears loose and whips up and over its foot, and trembles till it is
## still. A `BodyPose` keeps one; the part with `BodyPart.gestures` turns and shortens by it, and the pieces of the
## shaft bend by it (`BodyPart.bend_share`).
##
## The staff stands on its foot at an angle to the floor (`rise`: 0 flat along its way, 90 upright, more: over the other
## side), and is drawn as the picture sees that: a way that lies up or down the picture shortens as it rises. From the
## blow on it is one loose spring, which its own weight slows once it is over its foot, so it goes well over, comes back
## heavily and stands, and nothing ever jumps.

const UPRIGHT: float = 90.0
## The spring it whips up on: how hard it pulls, and how much it is damped.
const STIFF: float = 420.0
const DAMP: float = 8.5
## Once it is over its foot its own weight has it: it goes on over, slower and slower, and comes back once.
const OVER: Vector2 = Vector2(170.0, 19.0)
## The same as it gets up of itself: hardly over at all.
const CALM: Vector2 = Vector2(150.0, 20.0)
## How far the shaft is bowed as it is about to tear loose (degrees over all of it), and how it quivers then (px).
const BOWED: float = 104.0
const QUIVERS: float = 1.8
## How far its head is left behind for each 100 degrees a second it whips, and the most.
const LAGS: float = 7.0
const LAG_MOST: float = 95.0
## Its bend's own spring.
const BEND: Vector2 = Vector2(700.0, 20.0)
## A fall's one bounce (degrees), and the share of the fall it lands at.
const BOUNCE: float = 6.0
## How fast a head still up behind its fall slaps down then, and how hard that bows its middle up (degrees a second).
const SLAPS: float = 1000.0
const SLAPPED: float = 160.0
## Less far up than this (degrees) it only settles.
const HEAD_UP: float = 3.0
## Lower than this (degrees) its head is on the floor.
const TOUCHES: float = 0.5
const LANDS: float = 0.72
## Struck nobody, it trembles: so far (degrees), so fast, dying away over so long (s).
const TREMBLES: float = 15.0
const TREMBLE_RATE: float = 62.0
const TREMBLE_FOR: float = 1.7
## The shortest it is ever drawn (a share of its length), and the longest.
const SHORTEST: float = 0.6
const LONGEST: float = 1.05
## Nearer to straight up or down the picture than this it keeps the side it came by.
const ASIDE: float = 0.22
## Whipped over its foot it turns by at least this (degrees, as if it had lain so far from upright): one that lay
## straight up the picture would show nothing of it.
const OVER_LEAST: float = 70.0
## It laughs: so many times, thrown up so far (px), its head shaking so far (degrees).
const LAUGHS: float = 5.0
const LAUGH_LIFT: float = 6.0
const LAUGH_BEND: float = 22.0
## How fast its eyes shut as it lies, and fly open (shares a second).
const SHUTS: float = 3.0
const OPENS: float = 14.0
## And how fast one eye opens for somebody near, and shuts again.
const PEEKS: Vector2 = Vector2(5.0, 2.5)
## How fast its ringing swells and dies (shares a second).
const RINGS: float = 9.0
## This near to upright and this slow it is still.
const STILL: Vector2 = Vector2(0.15, 1.0)

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## What it is drawn by: its turn from upright (degrees), its length (a share), its bend over all its pieces (degrees),
## how hard it quivers (px) and how flat it lies (0 to 1: 1 is on the floor, under everybody's feet).
var turn: float = 0.0
var long: float = 1.0
var bent: float = 0.0
var quiver: float = 0.0
var flat: float = 0.0
## How far shut its eyes are (0 to 1), and how far up its laugh throws it (px).
var shut: float = 0.0
var lifted: float = 0.0
## How far open the one eye is that it keeps on whoever comes near as it lies (0 to 1).
var peek: float = 0.0
## Its angle to the floor, and how fast that goes (degrees; a second).
var rise: float = UPRIGHT
var speed: float = 0.0

var _bend_speed: float = 0.0
var _way: Vector2 = Vector2.RIGHT
var _side: float = 1.0
var _stage: int = Ambush.Stage.NONE
var _from: float = UPRIGHT
var _tremble: float = 0.0
## Whether it has been over its foot since it whipped up.
var _over: bool = false
## Whether its head is on its way down onto the floor.
var _slaps: bool = false
var _rings: float = 0.0


## Whether it stands as any staff does: nothing to draw by it.
func is_still() -> bool:
	return _stage == Ambush.Stage.NONE and rise == UPRIGHT and bent == 0.0 and _tremble == 0.0 and _rings == 0.0 and shut == 0.0


## How fast it whips up (degrees a second; 0 while it falls or lies).
func whips() -> float:
	return absf(speed) if _stage == Ambush.Stage.WHIPS or _stage == Ambush.Stage.NONE else 0.0


## How loud it still rings from its blow (0 to 1).
func ringing() -> float:
	return _rings


func step(stage: int, share: float, progress: float, way: Vector2, dazed: bool, near: bool, delta: float) -> void:
	if stage != _stage:
		if dazed and _stage == Ambush.Stage.WHIPS:
			_tremble = TREMBLE_FOR
		_stage = stage
		_from = rise
		_over = _over and stage == Ambush.Stage.NONE
	if stage != Ambush.Stage.NONE:
		if stage != Ambush.Stage.LIES or absf(way.x) > ASIDE:
			_side = -1.0 if way.x < 0.0 else 1.0
		_way = way
	elif is_still():
		return
	var bow: float = 0.0
	quiver = 0.0
	lifted = 0.0
	var asleep: bool = stage == Ambush.Stage.LIES
	shut = move_toward(shut, 1.0 if asleep else 0.0, (SHUTS if asleep else OPENS) * delta)
	peek = move_toward(peek, 1.0 if asleep and near else 0.0, (PEEKS.x if near else PEEKS.y) * delta)
	match stage:
		Ambush.Stage.DOWN:
			_go(_fallen(share), delta)
		Ambush.Stage.LIES:
			_go(0.0, delta)
		Ambush.Stage.SPRUNG:
			_go(0.0, delta)
			var pressed: float = clampf(progress, 0.0, 1.0)
			bow = BOWED * pow(pressed, 0.8)
			quiver = QUIVERS * smoothstep(0.3, 1.0, pressed)
		Ambush.Stage.UP:
			_spring(CALM.x, CALM.y, delta)
		Ambush.Stage.LAUGHS:
			_spring(STIFF, DAMP * 2.0, delta)
			var swell: float = sin(share * PI)
			lifted = LAUGH_LIFT * swell * absf(sin(share * LAUGHS * PI))
			bow = -LAUGH_BEND * swell * (0.5 + 0.5 * cos(share * LAUGHS * TAU))
		_:
			_whip(delta)
	# Its head trails its foot's turn; flat, its middle comes up instead, its head held down.
	var wanted: float = _side * (bow + clampf(speed * LAGS * 0.01, -LAG_MOST, LAG_MOST))
	if _tremble > 0.0:
		_tremble = maxf(_tremble - delta, 0.0)
		var left: float = _tremble / TREMBLE_FOR
		wanted += TREMBLES * left * left * sin(_tremble * TREMBLE_RATE)
	_bend_to(wanted, delta)
	if _lands():
		# The floor is under its head: it slaps down on it, its middle springs up, and it never goes on through.
		if bent * _side < 0.0:
			bent = move_toward(bent, 0.0, SLAPS * delta)
			# (Once: what comes back from that lies still.)
			_slaps = _slaps or bent * _side < -HEAD_UP
			_bend_speed = _side * SLAPPED if bent == 0.0 and _slaps else 0.0
			_slaps = _slaps and bent != 0.0
	_rings = move_toward(_rings, maxf(smoothstep(300.0, 900.0, whips()), _tremble / TREMBLE_FOR), RINGS * delta)
	_draw()


## Its angle is `to` now (called off in its fall, it swings on from there).
func _go(to: float, delta: float) -> void:
	speed = clampf((to - rise) / delta, -600.0, 600.0) if _stage == Ambush.Stage.DOWN and delta > 0.0 else 0.0
	rise = to


## How far down a fall is, `share` of it gone by: faster and faster, then one bounce.
func _fallen(share: float) -> float:
	if share < LANDS:
		return _from * (1.0 - pow(share / LANDS, 2.4))
	return BOUNCE * sin((share - LANDS) / (1.0 - LANDS) * PI)


## Whether it has come down on the floor, or lies there.
func _lands() -> bool:
	return rise < TOUCHES and (_stage == Ambush.Stage.DOWN or _stage == Ambush.Stage.LIES or _stage == Ambush.Stage.SPRUNG)


## Up fast, and over its foot heavily.
func _whip(delta: float) -> void:
	_over = _over or rise > UPRIGHT
	if _over:
		_spring(OVER.x, OVER.y, delta)
	else:
		_spring(STIFF, DAMP, delta)


func _spring(stiff: float, damp: float, delta: float) -> void:
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 120.0)
		speed += ((UPRIGHT - rise) * stiff - speed * damp) * dt
		rise += speed * dt
		left -= dt
	if absf(UPRIGHT - rise) < STILL.x and absf(speed) < STILL.y:
		rise = UPRIGHT
		speed = 0.0


func _bend_to(wanted: float, delta: float) -> void:
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 120.0)
		_bend_speed += ((wanted - bent) * BEND.x - _bend_speed * BEND.y) * dt
		bent += _bend_speed * dt
		left -= dt
	if absf(bent) < STILL.x and absf(_bend_speed) < STILL.y and wanted == 0.0:
		bent = 0.0
		_bend_speed = 0.0


## What the picture shows of a staff at `rise` over the floor, lying along its way: it turns from how it lies to upright
## and on past it, evenly (one that lies across the picture just as it would; one that lies down it goes round by a
## side), and is as short as it would be seen.
func _draw() -> void:
	var over: float = deg_to_rad(rise)
	long = clampf((_way * cos(over) + Vector2.UP * sin(over)).length(), SHORTEST, LONGEST)
	var lies: float = _side * rad_to_deg(absf(Vector2.UP.angle_to(_way)))
	turn = (lies if rise <= UPRIGHT else _side * maxf(absf(lies), OVER_LEAST)) * (1.0 - rise / UPRIGHT)
	flat = clampf(1.0 - rise / 20.0, 0.0, 1.0)
	# Bowed, its foot and its head stay where they lie: the foot's piece turns back by half of what the rest bends. (A head
	# that only trails behind its fall is held by nothing.)
	turn -= _side * maxf(bent * _side, 0.0) * 0.5 * clampf(1.0 - absf(rise) / 45.0, 0.0, 1.0)
