class_name RibbonPart
extends BodyPart
## A strip of cloth tied to a body by one end (a bandage's loose end, a pennant): a chain of points that its tie
## pulls along, so it trails, hangs, and cracks like a whip as its body swings round. It has no art: it is drawn
## from its numbers, crisp, light and dark by the way it lies.
##
## - `length`, `wide`: px; `joints`: how many pieces it bends in.
## - `falls`: px a second² it is pulled down; `drag`: how fast the air stops it (a share a second); `stirs`: px a
##   second² the air moves it by; `flies`: how hard it ripples as its tie is pulled along (a share of that speed),
##   so that it flies, and is never a stiff strip. It dies down once its tie is still.
## - `unrolls`: px it is longer by the end of a wind-up, rolled up again after.
## - `winds`: as its body's phase begins its free end is carried so many times round the point `winds_round` (px
##   from its tie) between the seconds `winds_in`, `winds_wide` px out: it ties up what the phase brings
##   (`PhasedPart`).
##
## Drawn only, as every part. Nothing here allocates but as it is made.

@export var length: float = 30.0
@export var wide: float = 3.5
@export_range(2, 16) var joints: int = 8
@export var falls: float = 260.0
@export var drag: float = 2.6
@export var stirs: float = 40.0
@export var flies: float = 26.0
@export var unrolls: float = 0.0
@export var winds: float = 0.0
@export var winds_in: Vector2 = Vector2(0.0, 1.0)
@export var winds_wide: Vector2 = Vector2(26.0, 10.0)
@export var winds_round: Vector2 = Vector2.ZERO
@export var light: Color = Color.WHITE
@export var dark: Color = Color(0.7, 0.7, 0.7)
@export var outline: Color = Color(0.1, 0.08, 0.12)

## How often the chain's lengths are put right a step, the longest step, and how far its tie may go in one before
## it is taken as moved there (px: a blink, a room's start).
const PULLS: int = 3
## The wave its flight makes: radians a second, radians from one point to the next; and the speed it is highest at.
const WAVES := Vector2(26.0, 1.1)
const FASTEST: float = 600.0
## How fast the wave dies down (a share a second).
const CALMS: float = 5.0
const LONGEST: float = 1.0 / 30.0
const MOVED: float = 90.0
## How fast it unrolls and rolls up (a share a second).
const ROLLS: float = 7.0

var _at: PackedVector2Array = PackedVector2Array()
var _was: PackedVector2Array = PackedVector2Array()
var _clock: float = -1.0
var _unrolled: float = 0.0
## How fast its tie was pulled along, dying down (px/s).
var _pulled: float = 0.0
var _wound_since: float = NAN


func take_phase(look: PhaseLook, at_once: bool = false) -> void:
	super.take_phase(look, at_once)
	if winds != 0.0 and not at_once:
		_wound_since = -1.0


func forget_phases() -> void:
	super.forget_phases()
	_wound_since = NAN


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var delta: float = minf(body.time - _clock, LONGEST) if _clock >= 0.0 else 0.0
	_clock = body.time
	_unrolled = lerpf(_unrolled, body.acted, 1.0 - exp(-delta * ROLLS))
	var tie: Vector2 = global_position
	if _at.is_empty() or _at[0].distance_to(tie) > MOVED:
		_hang(tie)
	if delta > 0.0:
		_step(tie, delta, body.time)
		_wind(tie, body.time)
	queue_redraw()


## Its points, from its tie to its free end (the world), for tests.
func points() -> PackedVector2Array:
	return _at


func _hang(tie: Vector2) -> void:
	_at.resize(joints + 1)
	_was.resize(joints + 1)
	for i in joints + 1:
		_at[i] = tie + Vector2(0.0, length * float(i) / float(joints))
		_was[i] = _at[i]


func _step(tie: Vector2, delta: float, time: float) -> void:
	var keeps: float = exp(-drag * delta)
	_pulled = maxf(minf(tie.distance_to(_at[0]) / delta, FASTEST), _pulled * exp(-delta * CALMS))
	for i in range(1, _at.size()):
		var now: Vector2 = _at[i]
		var air := Vector2(sin(time * 2.3 + float(i) * 0.7 + phase * TAU), 0.0) * stirs
		var gone: Vector2 = now - _was[i]
		# Across the way it lies, a wave that runs down it: the faster it is pulled, the higher.
		var across: Vector2 = (now - _at[i - 1]).normalized().orthogonal()
		air += across * sin(time * WAVES.x - float(i) * WAVES.y) * _pulled * flies * float(i) / float(joints)
		_at[i] = now + gone * keeps + (Vector2(0.0, falls) + air) * delta * delta
		_was[i] = now
	_at[0] = tie
	_was[0] = tie
	var piece: float = (length + unrolls * _unrolled) / float(joints)
	for turn in PULLS:
		for i in range(1, _at.size()):
			var away: Vector2 = _at[i] - _at[i - 1]
			var far: float = away.length()
			if far <= piece:
				continue
			var over: Vector2 = away * ((far - piece) / far)
			if i == 1:
				_at[i] -= over
			else:
				_at[i] -= over * 0.5
				_at[i - 1] += over * 0.5


## Its free half carried round its tie as its phase winds it.
func _wind(tie: Vector2, time: float) -> void:
	if is_nan(_wound_since):
		return
	if _wound_since < 0.0:
		_wound_since = time
	var share: float = (time - _wound_since - winds_in.x) / maxf(winds_in.y - winds_in.x, 0.001)
	if share < 0.0:
		return
	if share >= 1.0:
		_wound_since = NAN
		return
	var hold: float = sin(share * PI)
	for i in range(1, _at.size()):
		var along: float = float(i) / float(joints)
		var angle: float = (share * winds - along * 0.45) * TAU
		var to: Vector2 = tie + winds_round + Vector2(cos(angle), sin(angle)) * winds_wide * (0.4 + 0.6 * along)
		_at[i] = _at[i].lerp(to, clampf(hold * 1.6, 0.0, 1.0) * along)


func has_picture() -> bool:
	return not _at.is_empty()


## It goes down with its body as it hung.
func last_picture() -> Sprite2D:
	var copy := Sprite2D.new()
	var hung: PackedVector2Array = global_transform.affine_inverse() * _at
	copy.draw.connect(_draw_strip.bind(copy, hung, wide, light, dark, outline))
	return copy


func _draw() -> void:
	if _at.size() < 2:
		return
	draw_set_transform_matrix(global_transform.affine_inverse())
	_draw_strip(self, _at, wide, light, dark, outline)


## The strip along `places`, drawn on `on`: shared with what it leaves, which outlives it.
static func _draw_strip(on: CanvasItem, places: PackedVector2Array, broad: float, lit_colour: Color, dark_colour: Color, edge_colour: Color) -> void:
	for i in range(1, places.size()):
		on.draw_line(places[i - 1], places[i] + (places[i] - places[i - 1]).normalized(), edge_colour, _wide_at(i, places.size(), broad) + 2.0)
	for i in range(1, places.size()):
		var way: Vector2 = places[i] - places[i - 1]
		if way.length_squared() < 0.01:
			continue
		# A piece lying one way is lit, the other way shaded: it reads as turning over.
		var lit: float = 0.5 + 0.5 * sin(way.angle() * 2.0 + float(i) * 0.9)
		var along: Vector2 = way.normalized()
		var across: float = _wide_at(i, places.size(), broad)
		on.draw_line(places[i - 1], places[i] + along * 0.5, dark_colour, across)
		if lit > 0.3:
			# Lit along its upper edge, over more of it the more it faces up.
			var edge: Vector2 = along.orthogonal() * (-1.0 if along.x < 0.0 else 1.0) * across * (0.5 - 0.35 * lit)
			on.draw_line(places[i - 1] + edge, places[i] + edge, lit_colour, across * 0.7 * lit)


## How wide its piece `i` of so many places is: it frays towards its free end.
static func _wide_at(i: int, many: int, broad: float) -> float:
	return broad * (1.0 - 0.45 * pow(float(i) / float(many - 1), 3.0))
