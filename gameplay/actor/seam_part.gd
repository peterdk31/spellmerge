class_name SeamPart
extends BodyPart
## The line a body tears apart along (the Shears, `EnemyAdds.halves`): in one of its gestures (`cue`) a line of light
## runs from its top to its foot, stays, and is gone in a moment as the halves are two.
##
## Drawn only, as every part. It has no art.

## The gesture it tears in, and from when to when in it the line runs down (shares).
@export var cue: StringName = &""
@export var runs: Vector2 = Vector2(0.4, 0.55)
## How long it is (px), from where the part is down.
@export var long: float = 150.0
@export var core: Color = Color(1.0, 1.0, 0.96)
@export var rim: Color = Color(0.72, 0.95, 0.78, 0.55)

## How far it strays from straight, and at how many places; how wide its rim and its core are (px); seconds it takes to go.
const STRAYS: float = 3.0
const JAGS: int = 9
const WIDE: Vector2 = Vector2(8.0, 3.0)
const GOES: float = 0.14

## How much of it is there, and how much of its light is left.
var _run: float = 0.0
var _lit: float = 0.0
var _clock: float = -1.0


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var delta: float = maxf(body.time - _clock, 0.0) if _clock >= 0.0 else 0.0
	_clock = body.time
	var was: Vector2 = Vector2(_run, _lit)
	if body.acting != null and body.acting.cue == cue and body.acted >= runs.x:
		_run = smoothstep(runs.x, runs.y, body.acted)
		_lit = 1.0
	else:
		_lit = maxf(_lit - delta / GOES, 0.0)
		_run = _run if _lit > 0.0 else 0.0
	if was != Vector2(_run, _lit):
		queue_redraw()


func has_picture() -> bool:
	return false


## How much of the line is there (0: none), for tests.
func torn() -> float:
	return _run


func _draw() -> void:
	if _run <= 0.0 or _lit <= 0.0:
		return
	var last := Vector2.ZERO
	for jag in range(1, JAGS + 1):
		var share: float = float(jag) / float(JAGS)
		var here := Vector2(STRAYS * (1.0 if jag % 2 == 0 else -1.0) * (0.0 if jag == JAGS else 1.0), long * share)
		if share > _run:
			here = last.lerp(here, clampf((_run - share) * float(JAGS) + 1.0, 0.0, 1.0))
		draw_line(last, here, rim, WIDE.x * _lit)
		draw_line(last, here, core, WIDE.y * _lit)
		last = here
		if share > _run:
			return
