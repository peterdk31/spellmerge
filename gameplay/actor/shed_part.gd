class_name ShedPart
extends BodyPart
## A part that comes off for good in a phase (`PhaseLook.undoes` names it): torn cloth, a plate, a crown. `after`
## seconds into the phase it lets go where it is, falls to the floor swinging from side to side, lies there and fades.
## What was under it is another part's. After a snapshot it is gone at once.
##
## (`lies_for`: seconds it lies on the floor before it has faded.) Drawn only, as every part.

@export var after: float = 0.5
## Seconds it falls, how far it swings to each side meanwhile (px), and which way it is blown (px).
@export var falls_for: float = 0.9
@export var swings: float = 14.0
@export var blown: float = 20.0
## How far its pivot lies over the floor's line then (px).
@export var lies_over: float = 16.0
## The cue as it lets go, from where it hung (empty: none).
@export var sheds_cue: StringName = &""

var _since: float = NAN
var _let_go: float = -1.0
var _from: Transform2D = Transform2D.IDENTITY


func take_phase(look: PhaseLook, at_once: bool = false) -> void:
	super.take_phase(look, at_once)
	if not look.undoes.has(StringName(name)):
		return
	_since = NAN if at_once else -1.0
	if at_once:
		visible = false


func forget_phases() -> void:
	super.forget_phases()
	_since = NAN
	_let_go = -1.0
	visible = true
	self_modulate.a = 1.0
	top_level = false


func has_picture() -> bool:
	return super.has_picture() and visible and _let_go < 0.0


func show_pose(body: BodyPose) -> void:
	if not visible:
		return
	if _since < 0.0:
		_since = body.time
	if is_nan(_since) or body.time - _since < after:
		super.show_pose(body)
		return
	if _let_go < 0.0:
		_let_go = body.time
		_from = global_transform
		top_level = true
		LookCues.ask(sheds_cue, -1, _from.origin, Vector2.DOWN)
	var into: float = body.time - _let_go
	var fell: float = clampf(into / maxf(falls_for, 0.01), 0.0, 1.0)
	var at: Vector2 = _from.origin
	at.y = lerpf(at.y, maxf(body.floor_y - lies_over, at.y), fell * fell)
	at.x += blown * fell + swings * sin(fell * TAU) * (1.0 - fell)
	global_transform = Transform2D(_from.get_rotation() + (0.9 * fell + 0.35 * sin(fell * TAU)) * signf(blown), _from.get_scale() * Vector2(1.0, lerpf(1.0, 0.45, fell)), 0.0, at)
	self_modulate.a = 1.0 - smoothstep(falls_for + lies_for * 0.4, falls_for + lies_for, into)
	if self_modulate.a <= 0.0:
		visible = false
