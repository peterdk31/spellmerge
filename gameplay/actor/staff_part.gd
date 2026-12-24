class_name StaffPart
extends BodyPart
## A loose part of a living staff (docs/milestones/enemy-looks.md, "Loose parts"): a `BodyPart` on a
## spring of its own, which follows the body's `StaffMotion` late, overshoots and settles, so a prong
## springs, an icicle swings and a twig flaps after the body has stopped. With no motion (a body with
## no `StaffManner`) it is a plain `BodyPart`.
##
## - `hang`: how much it hangs plumb: the share of the body's lean it turns back against (1: straight
##   down whatever the body does; 0: it turns with the body; below 0: it leans further than the body).
## - `whip`: degrees it is left behind for each 100 degrees a second the body turns.
## - `opens`: degrees it turns as the wind-up grows (jaws opening, a hook drawn back); `opens_from_aim`:
##   that way when the body aims right, the other way when it aims left.
## - `snap`: degrees a second it is thrown the other way as the cast leaves.
## - `flinch`: degrees a second a hit throws it, the way the hit went.
## - `stiffness`, `damping`: its spring.
## - `flutter`, `flutter_rate`: degrees it stirs, so often a second, all the time (its `phase` apart).
## - `grows_from`, `grows_to`: with `grows`, it is not there at rest: it grows out of its place between
##   those shares of the wind-up, a little past its size, and shrinks away once the cast has left.
##   `fades` with it: it comes by fading in at its size instead (a coat of frost).

@export_group("Loose")
@export var hang: float = 0.0
@export var whip: float = 0.0
@export var opens: float = 0.0
@export var opens_from_aim: bool = false
@export var snap: float = 0.0
@export var flinch: float = 0.0
@export var stiffness: float = 120.0
@export var damping: float = 7.0
@export var flutter: float = 0.0
@export var flutter_rate: float = 0.6
@export_group("Growing")
@export var grows: bool = false
@export var fades: bool = false
@export_range(0.0, 1.0, 0.01) var grows_from: float = 0.0
@export_range(0.0, 1.0, 0.01) var grows_to: float = 1.0
@export_group("")

## The most it swings from its rest (degrees).
const MOST_SWING: float = 75.0
const MOST_SPEED: float = 900.0
## Turning slower than this (degrees a second) it is stepped at `StaffMotion.SLOW_STEP`.
const SLOW: float = 90.0
## How far past its size it grows before it settles there.
const PAST: float = 0.7

var _swing: float = 0.0
var _speed: float = 0.0
var _time: float = -1.0
var _casts: int = 0
## The wind-up it last grew by.
var _charge: float = -1.0
var _hits: int = 0
## Whether anything turns it (a trunk, a coat of frost: nothing does).
var _swings: bool = false


func take_rest() -> void:
	super.take_rest()
	_swings = hang != 0.0 or whip != 0.0 or opens != 0.0 or snap != 0.0 or flinch != 0.0 or flutter != 0.0


## How much of it is there (0 to 1, a little past 1 as it comes): for what grows.
func grown(charge: float) -> float:
	if not grows:
		return 1.0
	var share: float = clampf((charge - grows_from) / maxf(grows_to - grows_from, 0.01), 0.0, 1.0)
	if fades:
		return smoothstep(0.0, 1.0, share)
	var left: float = share - 1.0
	return 1.0 + (PAST + 1.0) * left * left * left + PAST * left * left if share > 0.0 else 0.0


## Drawn by the body's motion alone: a `BodyPart`'s own moves (`lean`, `sway`...) are for a body with none.
func show_pose(body: BodyPose) -> void:
	var motion: StaffMotion = body.motion
	if motion == null:
		super.show_pose(body)
		return
	var now: float = motion.time
	if _time < 0.0:
		# On a body that is not slow, every other part's slow steps fall between the others'.
		_time = now - StaffMotion.SLOW_STEP * 0.5 * float(get_index() & 1)
		_casts = motion.casts
		_hits = motion.hits
	if grows and motion.charge != _charge:
		_charge = motion.charge
		_show_grown(grown(_charge))
	if not _swings or not visible:
		_time = now
		return
	var delta: float = now - _time
	if delta < StaffMotion.SLOW_STEP and absf(_speed) < SLOW and motion.casts == _casts and motion.hits == _hits:
		return
	delta = minf(delta, 0.1)
	_time = now
	var aimed: float = signf(body.aim.x) if opens_from_aim and absf(body.aim.x) > 0.1 else 1.0
	if motion.casts != _casts:
		_casts = motion.casts
		_speed -= snap * aimed * motion.cast_kick
	if motion.hits != _hits:
		_hits = motion.hits
		_speed += flinch * motion.hit_way.x
	var goal: float = -hang * motion.lean - whip * motion.lean_speed * 0.01 + opens * aimed * motion.charge
	if flutter != 0.0:
		goal += flutter * sin((now * flutter_rate - phase) * TAU)
	_speed = clampf(_speed, -MOST_SPEED, MOST_SPEED)
	while delta > 0.0:
		var dt: float = minf(delta, StaffMotion.LONGEST)
		_speed += ((goal - _swing) * stiffness - _speed * damping) * dt
		_swing += _speed * dt
		delta -= dt
	if absf(_swing) > MOST_SWING:
		_swing = clampf(_swing, -MOST_SWING, MOST_SWING)
		_speed = 0.0
	_turn_to(motion)


## Turned as its spring has it, and by whatever else turns it (`_turned`).
func _turn_to(motion: StaffMotion) -> void:
	var turn: float = rest_rotation + deg_to_rad(snappedf(_swing * motion.awake + _turned(), StaffMotion.TURN_STEP))
	if rotation != turn:
		rotation = turn


## How far it is turned besides its spring (degrees).
func _turned() -> float:
	return 0.0


func _show_grown(share: float) -> void:
	var there: bool = share > 0.01
	if visible != there:
		visible = there
	if fades:
		if there and self_modulate.a != share:
			self_modulate.a = share
	elif there:
		scale = rest_scale * share
