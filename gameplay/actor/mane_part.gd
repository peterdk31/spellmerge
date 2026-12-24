class_name ManePart
extends BodyPart
## A flame blown back from a head (beside a `HeadPart`, on its `NeckPart` or on the shaft of a body with one
## head): its frames are one flicker, it
## burns low until the head wakes, higher and faster in the head's own cast, and sinks while the body is dazed.
##
## Drawn only, as every part.

@export var rate: float = 9.0
## How much larger it burns by its cast's wind-up's end (a share).
@export var swells: float = 0.45
## How large it burns asleep and dazed (a share).
@export var low: float = 0.4

const EASES: float = 7.0

var _burns: float = -1.0
var _flicker: float = 0.0
var _clock: float = -1.0


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var delta: float = maxf(body.time - _clock, 0.0) if _clock >= 0.0 else 0.0
	_clock = body.time
	var neck := get_parent() as NeckPart
	var wound: float = neck.wound if neck != null else (body.acted if body.acting != null and body.struck <= 0.0 else 0.0)
	var charge: float = neck.charge if neck != null else (1.0 if body.acting != null else 0.0)
	var wanted: float = 1.0 + swells * charge * (0.4 + 0.6 * wound if wound > 0.0 else 1.0)
	wanted *= lerpf(1.0, low, body.daze)
	if neck != null:
		wanted = lerpf(low, wanted, body.came(neck.wakes))
	_burns = wanted if _burns < 0.0 else lerpf(_burns, wanted, 1.0 - exp(-delta * EASES))
	_flicker = fmod(_flicker + delta * rate * (1.0 + charge), float(maxi(hframes, 1)))
	scale *= _burns
	var shown: int = int(_flicker)
	if frame != shown:
		frame = shown


func frame_for(_pose: int) -> int:
	return frame
