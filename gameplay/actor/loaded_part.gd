class_name LoadedPart
extends StaffPart
## A loose part of a body that throws a line (`LineLook`; docs/milestones/mini-bosses.md, the Fishing Rod): a
## `StaffPart` that also
##
## - **bends**: `bends` degrees under a whole load on its line (a rod's tip, a length on a length), the other way
##   as it is drawn back to cast;
## - **spins** with the line paid out and wound in (a reel, its crank), `spins` times as fast as the reel;
## - **lashes** (`lashes` degrees) over, the way its body faces, as a cast is thrown;
## - **heaves** (`heaves` degrees) back against what will not come, the whole of what hangs from it with it;
## - **widens**: goes `lifts` px up as its body is startled, and down as it dozes (an eye's lid, a brow);
## - **looks** up to `looks` px the way its body looks (pupils), upright however far it has spun;
## - **changes with the shock**: fades in (`stuns` 1) or out (-1) as its body is startled (stunned eyes for pupils);
## - **turns about** (`turns_about`): the whole of what hangs from it is turned to face the other way, narrowed
##   to nothing halfway round.
##
## - **never squashes** (`stiff`, for the part that `turns_about`): the whole of what hangs from it keeps its shape as
##   its body crouches, so a round reel stays round.
##
## - **is pulled off** (`pulled_off`): as its body dies the whole of what hangs from it gets a bite and goes out to
##   `sea` (`PulledAway`), its line from the part `line_from`.
##
## (`sunk`: how far under the ground its look has it, px, as its body comes in.)
##
## Its look tells it before its body's look draws it. Drawn only, as every part.

@export_group("Line")
@export var bends: float = 0.0
@export var spins: float = 0.0
@export var heaves: float = 0.0
@export var lashes: float = 0.0
@export var lifts: float = 0.0
@export var looks: float = 0.0
@export_range(-1, 1) var stuns: int = 0
@export var turns_about: bool = false
@export var stiff: bool = false
@export var pulled_off: bool = false
@export_group("")

## The narrowest it is drawn as it turns about (a share: never quite nothing, so it is never mirrored by a zero).
const EDGE_ON: float = 0.08

## What its line tells it: its load, 1 when whole, how far the reel has turned (degrees), how startled it is (0 to 1;
## below 0: it dozes), the way it looks (as long as 1) and the way it faces (1 as drawn, -1 mirrored, between: turning).
var pulled: float = 0.0
var reeled: float = 0.0
var startled: float = 0.0
var gaze: Vector2 = Vector2.ZERO
var hauled: float = 0.0
## How far over its cast has it thrown (0 to 1).
var lashed: float = 0.0
var sunk: float = 0.0
var faces: float = 1.0
## The side the sea is on (-1 left, 1 right), and the part its line comes from, with where in its art.
var sea: float = -1.0
var line_from: StringName = &""
var line_end: Vector2 = Vector2.ZERO
## The look its line is drawn by.
var line_look: LineLook = null


func swings() -> bool:
	return bends != 0.0 or spins != 0.0 or heaves != 0.0 or lashes != 0.0 or super.swings()


func swing_in(springs: StaffSprings) -> void:
	super.swing_in(springs)
	springs.rows[_at + StaffSprings.Part.ALWAYS] = 1.0


func moves_by_itself() -> bool:
	return true


func move_by(motion: StaffMotion) -> void:
	super.move_by(motion)
	if _springs != null and swings():
		_springs.rows[_at + StaffSprings.Part.EXTRA] = bends * pulled + spins * reeled + heaves * hauled + lashes * lashed
	if stuns != 0:
		var there: float = maxf(startled, 0.0) if stuns > 0 else 1.0 - maxf(startled, 0.0)
		if self_modulate.a != there:
			self_modulate.a = there
	if lifts != 0.0 or turns_about or looks != 0.0:
		var up: Vector2 = rest_position + Vector2(0.0, sunk - lifts * startled)
		if looks != 0.0:
			up += (Vector2(gaze.x * signf(faces), gaze.y) * looks).rotated(-deg_to_rad(reeled)).round()
		if position != up:
			position = up


func stands_at() -> Transform2D:
	return get_transform().translated(Vector2(0.0, -sunk))


## The shape of a part that `turns_about`: as wide as it is turned, with what its body is squashed taken back out of it
## (`stiff`). Its look calls this once its body stands as it is drawn.
func take_shape() -> void:
	if not turns_about:
		return
	var wide: float = faces if absf(faces) >= EDGE_ON else (EDGE_ON if faces >= 0.0 else -EDGE_ON)
	var shape: Vector2 = Vector2(rest_scale.x * wide, rest_scale.y)
	var skewed: float = 0.0
	var over := get_parent() as Node2D
	if stiff and over != null and not is_zero_approx(over.scale.x * over.scale.y):
		# (Turned under a body that is squashed it would be sheared: it is skewed back as far, so what is round stays so.)
		var squashed: Vector2 = over.scale.abs()
		var across := Vector2(squashed.x * cos(rotation), squashed.y * sin(rotation))
		var down := Vector2(-squashed.x * sin(rotation), squashed.y * cos(rotation))
		var leans: float = across.dot(down) / across.length_squared()
		shape *= Vector2(1.0 / across.length(), across.length() / (squashed.x * squashed.y) * sqrt(1.0 + leans * leans))
		skewed = atan(leans)
	if scale != shape:
		scale = shape
	if skew != skewed:
		skew = skewed


func depart() -> PartLeaving:
	if not pulled_off:
		return super.depart()
	var going: PulledAway = PulledAway.of(self, sea, line_from, line_end)
	if line_look != null:
		line_look.leave_to(going)
	return going
