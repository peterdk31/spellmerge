extends RefCounted
## When the wizard goes by behind a hall's arches, and how his feet go (docs/milestones/wizards-castle.md, "He walks
## past"): seldom, slowly, and never for anybody's sake. He sets off well outside, so his steps are felt before
## anything of him is seen. `passer.gd` draws him from it. Its dice are its own: nothing in the game reads it.

const VIEW_ONLY: bool = true

## Seconds before the first time he comes by, and between two (least, most), while somebody is in the hall.
const FIRST: Vector2 = Vector2(18.0, 40.0)
const BETWEEN: Vector2 = Vector2(75.0, 150.0)
## How long one step is (px), and how long he takes over it (seconds).
const STRIDE: float = 40.0
const STEP_SECONDS: float = 1.15
## How far outside the hall he sets off, and is gone (px).
const OUTSIDE: float = 250.0
## The share of a step he leans into before his weight goes over: he shuffles, he does not glide.
const SHUFFLE: float = 0.75
## A frame longer than this counts as this: a hitch is not a jump.
const LONGEST: float = 0.1

## Whether he is on his way, where (px along the hall), and which way (-1 west, 1 east).
var walks: bool = false
var along: float = 0.0
var way: float = -1.0
## True for the one `step` in which a foot of his came down.
var trod: bool = false

## The hall's length (px).
var _long: float = 0.0
var _waits: float = 0.0
## Steps since he set off, whole and part.
var _steps: float = 0.0
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(long: float) -> void:
	_long = long
	_waits = _dice.randf_range(FIRST.x, FIRST.y)


## The same walks again (a test, a film).
func begin_again(dice_seed: int) -> void:
	_dice.seed = dice_seed
	walks = false
	_waits = _dice.randf_range(FIRST.x, FIRST.y)


## He sets off now, `toward` -1 west or 1 east.
func set_off(toward: float) -> void:
	way = toward
	walks = true
	_steps = 0.0
	along = _place()


## `delta` seconds on.
func step(delta: float) -> void:
	delta = clampf(delta, 0.0, LONGEST)
	trod = false
	if not walks:
		_waits -= delta
		if _waits <= 0.0:
			set_off(-1.0 if _dice.randf() < 0.5 else 1.0)
		return
	var was: int = floori(_steps)
	_steps += delta / STEP_SECONDS
	trod = floori(_steps) != was
	along = _place()
	if _went() >= _long + OUTSIDE * 2.0:
		walks = false
		_waits = _dice.randf_range(BETWEEN.x, BETWEEN.y)


## Foot `which` (0, 1) from under him: how far ahead of him (px) and how high off the floor.
func foot(which: int) -> Vector2:
	var round_at: float = fposmod((_steps + float(which)) * 0.5, 1.0)
	var under: float = _went() - _steps * STRIDE
	if round_at < 0.5:
		# On the floor: he goes over it.
		return Vector2(STRIDE * (0.5 - round_at * 2.0) - under, 0.0)
	var swing: float = smoothstep(0.0, 1.0, round_at * 2.0 - 1.0)
	return Vector2(STRIDE * (swing - 0.5) - under, sin(swing * PI))


## How far he sinks as his weight comes down on a foot (0 to 1).
func sinks() -> float:
	return 0.5 + 0.5 * cos(_steps * TAU)


func _place() -> float:
	return _went() - OUTSIDE if way > 0.0 else _long + OUTSIDE - _went()


## How far he has gone since he set off: with each step he starts slowly.
func _went() -> float:
	return STRIDE * (_steps - sin(_steps * TAU) / TAU * SHUFFLE)
