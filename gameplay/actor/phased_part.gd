class_name PhasedPart
extends BodyPart
## A part that a phase brings a little at a time (`PhaseLook.parts` names its art; it has none before): a bandage
## wound round what its body took up, eyes that open, a glow that comes.
##
## - `comes_in`: the seconds after its phase began that it comes between. A strip of frames is gone through
##   meanwhile, and ends on its last; `fades_in`: its art comes by fading in too.
## - `breathes`, `breath_rate`: how much of its light it loses and wins back all the time, so often a second.
##
## After a snapshot it is there whole.

@export var comes_in: Vector2 = Vector2(0.0, 1.0)
@export var fades_in: bool = false
@export_range(0.0, 1.0, 0.01) var breathes: float = 0.0
@export var breath_rate: float = 0.5

## The look's clock as its phase began (below 0: at the next step; NAN: none did), and how much of it came.
var _since: float = NAN
var _came: float = 0.0


func take_phase(look: PhaseLook, at_once: bool = false) -> void:
	super.take_phase(look, at_once)
	if look.parts.has(StringName(name)):
		_since = NAN if at_once else -1.0
		_came = 1.0 if at_once else 0.0


func forget_phases() -> void:
	super.forget_phases()
	_since = NAN
	_came = 0.0


func show_pose(body: BodyPose) -> void:
	if texture == null:
		return
	if not is_nan(_since):
		if _since < 0.0:
			_since = body.time
		_came = clampf((body.time - _since - comes_in.x) / maxf(comes_in.y - comes_in.x, 0.001), 0.0, 1.0)
		if _came >= 1.0:
			_since = NAN
	var there: float = smoothstep(0.0, 1.0, _came) if fades_in else 1.0
	there *= 1.0 - breathes * (0.5 + 0.5 * sin((body.time * breath_rate - phase) * TAU))
	if self_modulate.a != there:
		self_modulate.a = there
	super.show_pose(body)


## How much of it came (0 to 1), for tests.
func came() -> float:
	return _came


func frame_for(_pose: int) -> int:
	return mini(int(_came * float(hframes * vframes)), hframes * vframes - 1)


## A glow goes down with its body as it shone.
func last_picture() -> Sprite2D:
	var copy: Sprite2D = super.last_picture()
	copy.material = material
	copy.self_modulate = self_modulate
	return copy
