class_name MomentPart
extends StaffPart
## A loose part of a living staff that is there in some moments only (docs/milestones/enemy-looks.md, "Loose
## parts"): a `StaffPart` that also comes and goes, each by itself or together (all must have it there):
##
## - **with its body's lying in wait** (`there`; `AIProfile.wakes_within`): LYING, what it lies as (a potted bush),
##   which swells and fades as it gets up; UP, what it is, which springs out of its place meanwhile. Between the
##   shares `up_from` and `up_to` of the getting up.
## - **with its body's casts** (`at_cast`; of its staff `of_staff` alone, -1: any): COMES, it is there only after
##   one (a rainbow over what is watered); GOES, it is gone after one (a bush's leaves, thrown) and comes back.
##   Over `cast_in` seconds, for `cast_for`, and back over `cast_out`.
## - **with what a bed lends its cast** (`lent`: the element; `BodyView.lent`): while it winds up a shot that
##   takes that on its way (a heart that lights in the bed's colour), in its own colour: its body's glow, which
##   would wash that out, is taken off it.
##
## `cast_turn`: degrees it is turned while its cast lasts, by the same seconds (a peacock's feather, spread).
## What grows with the wind-up (`grows`) does as every loose part.
##
## Drawn only, as every part.

enum There { ALWAYS, LYING, UP }
enum AtCast { NOTHING, COMES, GOES }

@export_group("There")
@export var there: There = There.ALWAYS
@export_range(0.0, 1.0, 0.01) var up_from: float = 0.0
@export_range(0.0, 1.0, 0.01) var up_to: float = 1.0
@export var at_cast: AtCast = AtCast.NOTHING
@export var of_staff: int = -1
@export var cast_in: float = 0.08
@export var cast_for: float = 0.6
@export var cast_out: float = 0.4
@export var cast_turn: float = 0.0
@export var lent: StringName = &""
@export_group("")

## How fast it lights and goes out with what is lent (shares a second).
const LENT_RATE: float = 7.0
## How much larger what it lay as is by the time it has faded, and how small what grows back begins.
const SWELLS: float = 0.12
const BACK_FROM: float = 0.8

## How far it is lit by what is lent, and its body's clock then; how it was last drawn.
var _lit: float = 0.0
var _clock: float = -1.0
var _alpha: float = -1.0
var _size: float = -1.0


func stands() -> bool:
	return there != There.LYING and at_cast != AtCast.COMES and lent == &""


func swings() -> bool:
	return super.swings() or cast_turn != 0.0


func swing_in(springs: StaffSprings) -> void:
	super.swing_in(springs)
	if cast_turn != 0.0:
		# (Its own spring may wait a step while its cast turns it.)
		springs.rows[_at + StaffSprings.Part.ALWAYS] = 1.0


func moves_by_itself() -> bool:
	return true


func move_by(motion: StaffMotion) -> void:
	var alpha: float = 1.0
	var size: float = 1.0
	if grows:
		var out: float = grown(motion.charge)
		alpha *= out if fades else 1.0
		size *= 1.0 if fades else out
	if there != There.ALWAYS:
		var up: float = clampf((motion.risen - up_from) / maxf(up_to - up_from, 0.01), 0.0, 1.0)
		if there == There.LYING:
			alpha *= 1.0 - smoothstep(0.0, 1.0, up)
			size *= 1.0 + SWELLS * up
		else:
			size *= sprung(up)
	if at_cast != AtCast.NOTHING or cast_turn != 0.0:
		var cast: float = cast_share(motion)
		if cast > 0.0 and cast < 1.0:
			motion.slow = false
		if at_cast == AtCast.COMES:
			alpha *= cast
		elif at_cast == AtCast.GOES:
			alpha *= 1.0 - cast
			size *= lerpf(1.0, BACK_FROM, cast) if motion.since_cast() > cast_in else 1.0 + SWELLS * cast
		if cast_turn != 0.0 and _springs != null:
			_springs.rows[_at + StaffSprings.Part.EXTRA] = cast_turn * cast
	if lent != &"":
		_lit = move_toward(_lit, 1.0 if motion.lent == lent else 0.0, LENT_RATE * clampf(motion.time - _clock, 0.0, StaffMotion.LONGEST))
		_clock = motion.time
		alpha *= _lit
		if _lit > 0.0:
			_keep_colour()
	_draw_at(alpha, size)


## How far it is in its cast's moment now (0 none of it, 1 whole).
func cast_share(motion: StaffMotion) -> float:
	var since: float = motion.since_cast()
	if since >= cast_in + cast_for + cast_out or (of_staff >= 0 and motion.staff != of_staff):
		return 0.0
	return minf(smoothstep(0.0, cast_in, since), 1.0 - smoothstep(cast_in + cast_for, cast_in + cast_for + cast_out, since))


## Its body's glow (`Sprite`'s modulate, over 1 as it winds up) taken off its own colour.
func _keep_colour() -> void:
	var body := get_parent() as CanvasItem
	if body != null:
		var glow: Color = body.modulate
		self_modulate = Color(1.0 / maxf(glow.r, 1.0), 1.0 / maxf(glow.g, 1.0), 1.0 / maxf(glow.b, 1.0), self_modulate.a)


func _draw_at(alpha: float, size: float) -> void:
	if alpha == _alpha and size == _size:
		return
	_alpha = alpha
	_size = size
	var shown: bool = alpha > 0.01 and size > 0.01
	if visible != shown:
		visible = shown
	if _springs != null:
		_springs.rows[_at + StaffSprings.Part.HIDDEN] = 0.0 if shown else 1.0
	if shown:
		self_modulate.a = alpha
		scale = rest_scale * size
