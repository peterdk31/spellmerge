class_name VanePart
extends BodyPart
## A part on a `VaneBody`, which must be above it in the tree: besides what every part does (`BodyPart`), it
## turns with the body's crow, its opened wing, its charge and its aim, each so many degrees as its numbers say.
##
## Drawn only, as every part.

## It is what swings round the shaft, everything on it with it (one part has this: the bird's body), and stands
## upright on the leaning shaft.
@export var swings: bool = false
## It hangs from the leaning shaft, straight down whichever way that leans, on the side away from the bird's look.
@export var hangs: bool = false
## Degrees it turns with a whole crow, with the wing thrown open, and as its body aims straight down the screen
## (up: the other way).
@export var on_crow: float = 0.0
@export var on_open: float = 0.0
@export var on_pitch: float = 0.0
## The charge that lifts it (1 the first; 0: none), and how far (degrees).
@export var charge: int = 0
@export var on_charge: float = 0.0
## How much of that it goes as the wing is thrown open, charged or not (a tail that fans).
@export_range(0.0, 1.0) var fans: float = 0.0
## Charged, how often a second and how far it shivers (degrees).
@export var shivers: float = 1.2
## It is only seen as the body crows (the light in its throat).
@export var lit_by_crow: bool = false

## How much brighter a whole charge makes it: what is charged outshines the eyes.
const CHARGED := Color(0.35, 0.6, 0.25, 0.0)
const SHIVER_RATE: float = 13.0

## How much of it is gone from the body (0 to 1; `ShedFeather`): it lies elsewhere, or grows again.
var shed: float = 0.0
var _vane: VaneBody = null
## It is on what swings, so it is mirrored with it.
var _swung: bool = false


func show_pose(body: BodyPose) -> void:
	take_rest()
	if _vane == null:
		_vane = _found()
		if _vane == null:
			super.show_pose(body)
			return
	if swings:
		# `rest_scale` is its detail's: its width is the turn's.
		rest_scale.x = rest_scale.y * _vane.facing()
	if lit_by_crow:
		var lit: float = smoothstep(0.35, 0.85, _vane.crow())
		visible = lit > 0.0
		if self_modulate.a != lit:
			self_modulate.a = lit
	if charge > 0:
		var bright: Color = Color.WHITE + CHARGED * minf(_vane.charged(charge), 1.0) * (1.0 - body.daze)
		if self_modulate != bright:
			self_modulate = bright
	super.show_pose(body)
	if shed > 0.0:
		scale *= maxf(1.0 - shed, 0.001)
	if charge > 0 and visible != (shed < 1.0):
		visible = shed < 1.0


## On the bird, forward is the bird's own: as much as it is turned, so nothing jumps as it goes round.
func driven_by(body: BodyPose) -> Vector2:
	return Vector2(body.drive.x * _vane.across(), body.drive.y) if _swung else body.drive


func turned_by(body: BodyPose) -> float:
	if _vane == null:
		return 0.0
	var by: float = on_crow * _vane.crow() + on_open * _vane.opened() + on_pitch * _vane.pitch() * (1.0 - clampf(_vane.crow(), 0.0, 1.0))
	if charge > 0:
		var up: float = _vane.charged(charge)
		by += on_charge * maxf(up, fans * clampf(_vane.opened(), 0.0, 1.0)) * (1.0 - body.daze) + shivers * up * sin((body.time * SHIVER_RATE + phase) * TAU)
	if swings or hangs:
		by -= _vane.leans * _vane.across()
	return by


func _found() -> VaneBody:
	var at: Node = get_parent()
	while at != null:
		if at is VaneBody:
			return at as VaneBody
		_swung = _swung or (at is VanePart and (at as VanePart).swings)
		at = at.get_parent()
	push_warning("%s: a VanePart with no VaneBody above it moves as any part." % name)
	return null
