class_name PartRolling
extends PartLeaving
## How something round goes when its body dies (`BodyPart.rolls`): it drops out, bounces twice and rolls away over the
## floor, slower and slower, wobbles and fades.

const FALLS: float = 520.0
const POPS: float = 120.0
const KEEPS: float = 0.42
const LEAST_BOUNCE: float = 40.0
## How fast it rolls at first (px a second), and what it loses of it a second (a share).
const ROLLS: float = 105.0
const SLOWS: float = 0.75
## Seconds it goes, then fades.
const GOES: float = 3.0
const FADES: float = 0.6

var _age: float = 0.0
var _round: float = 1.0
var _up_speed: float = POPS
var _height: float = -1.0
var _floor: float = 0.0


## The leaving of `part`, a disc of `radius` px.
static func of(part: BodyPart, radius: float) -> PartRolling:
	var going := PartRolling.new()
	PartToppling.copy_onto(going, part)
	going._round = maxf(radius, 1.0)
	return going


func step(delta: float) -> bool:
	if _height < 0.0:
		_floor = (feet if is_finite(feet) else global_position.y) - _round
		_height = maxf(_floor - global_position.y, 0.0)
	_age += delta
	_up_speed -= FALLS * delta
	_height += _up_speed * delta
	if _height <= 0.0:
		_height = 0.0
		_up_speed = -_up_speed * KEEPS
		if _up_speed < LEAST_BOUNCE:
			_up_speed = 0.0
	var goes: float = ROLLS * exp(-_age * SLOWS) * delta
	global_position = Vector2(global_position.x + goes, _floor - _height)
	rotation += goes / _round
	modulate.a = 1.0 - smoothstep(GOES, GOES + FADES, _age)
	return _age < GOES + FADES
