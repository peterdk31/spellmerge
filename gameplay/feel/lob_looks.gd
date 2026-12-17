extends Node2D
## The lobs in the air (the Lob card, content/spells/carriers/lob/; the owner, 2026-12-16: "An arcing
## shot thrown over enemies and low walls, its landing shadow on the floor"), drawn by Feel from one
## typed read of them a frame (`SpellsView.lobs`, a `LobView`): nothing here is simulated, and the
## game plays the same without it.
##
## Each lob is three things:
## - **its ball**, up its arc over its shadow, as high as one gravity throws it (`AirRules.height_at`,
##   a leap's arc: a longer throw rises higher), drawn above the bodies and the walls it flies over
##   (`_balls`, at the shots' draw order): an outline, its core colour and a white-hot middle, crisp,
##   at whole art pixels, and a trail of its cards' tail motes behind it (`births`), laid by distance
##   as a shot lays its tail, and its fuse's thin smoke (the smoke plumes naming the `lob` carrier,
##   `PlumeKind.carriers`, `content/plumes/lob_fuse.tres`; `plumes`);
## - **its shadow** on the floor under it, smaller and fainter the higher it is (`AirRules.shadow_share`);
## - **its landing**, a ring on the floor as wide as it bursts, in its core colour, that fades in as
##   it is thrown and closes in on the spot as it comes down, so a foe (and its caster) sees where it
##   will burst before it does.
##
## Its shadow and landing are on the floor (under the bodies, `FLOOR_Z`), its ball in the air
## (`AIR_Z`). Its burst is its card's `end_cue`, played where it lands (`carrier_ended`). Nothing is
## allocated once its lists are as long as the most lobs seen.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const PlumesScript := preload("res://gameplay/feel/plumes.gd")

const VIEW_ONLY: bool = true

## Where its floor marks and its ball are drawn among the rest: on the floor, under every body (as a
## pool lies), and in the air with the shots.
const FLOOR_Z: int = ProjectilesScript.FLOOR_DRAW_Z
const AIR_Z: int = ProjectilesScript.DRAW_Z - 1
## The ball's radius and its white-hot middle's, world pixels (an art pixel is half of one).
const BALL: float = 3.5
const BALL_CORE: float = 1.5
## Its shadow at full size (on the floor): its width and height, and how dark.
const SHADOW_SIZE: Vector2 = Vector2(7.0, 3.0)
const SHADOW_ALPHA: float = 0.6
## Its landing ring: how strong it is as it lands (it fades in from nothing as it is thrown), how wide
## its line, and how much wider than its burst it starts (it closes in to the burst as it comes down).
const MARK_ALPHA: float = 0.7
const MARK_LINE: float = 1.0
const MARK_FROM: float = 1.35
## Pixels of flight for each tail mote of its trail.
const TRAIL_STEP: float = 3.0

## The carrier its balls are, to the smoke plumes (`PlumeKind.carriers`).
const CARRIER: StringName = &"lob"

## The smoke plumes its balls trail (Feel's spectacle's; null: none).
var plumes: PlumesScript = null
## The lobs drawn this frame (the view read in `step`; the empty one for none).
var _none: LobView = LobView.new()
var _view: LobView = _none
## The node that draws the balls in the air.
var _balls: Node2D = null
## The lobs drawn last frame: how many, their ids and where each ball was drawn; and this frame's.
var _last_count: int = 0
var _last_id: PackedInt64Array = PackedInt64Array()
var _last_at: PackedVector2Array = PackedVector2Array()
var _next_id: PackedInt64Array = PackedInt64Array()
var _next_at: PackedVector2Array = PackedVector2Array()
## Each lob's colour this frame: its element's, or its caster's ramp's when it has none.
var _colour: PackedColorArray = PackedColorArray()


func _init() -> void:
	name = "LobLooks"
	z_index = FLOOR_Z
	_balls = Node2D.new()
	_balls.name = "Balls"
	_balls.z_index = AIR_Z
	_balls.z_as_relative = false
	_balls.draw.connect(_draw_balls)
	add_child(_balls)


## Draws the lobs of `view` this frame, their trails into `births` (null: none), in the ramp
## `ramp_of` gives a lob's caster; each ball that moved trails its smoke (`plumes`) for `seconds`.
func step(view: LobView, ramp_of: Callable, births: BirthsScript, seconds: float = 0.0) -> void:
	_view = view if view != null else _none
	if _next_id.size() < _view.lobs:
		_next_id.resize(_view.lobs)
		_next_at.resize(_view.lobs)
	if _colour.size() < _view.lobs:
		_colour.resize(_view.lobs)
	for r in _view.lobs:
		var ramp: int = int(ramp_of.call(_view.caster[r]))
		_colour[r] = colour_of(_view.core[r], ramp)
		var at: Vector2 = ball_at(_view, r)
		var was: Vector2 = _drawn_at(_view.id[r], at)
		_next_id[r] = _view.id[r]
		_next_at[r] = at
		if births != null:
			_trail(r, was, at, ramp, births)
		if plumes != null and was != at:
			plumes.trail(CARRIER, at, (was - at).normalized(), seconds)
	var ids: PackedInt64Array = _last_id
	var ats: PackedVector2Array = _last_at
	_last_id = _next_id
	_last_at = _next_at
	_next_id = ids
	_next_at = ats
	_last_count = _view.lobs
	queue_redraw()
	_balls.queue_redraw()


## The colour a lob tinted `tint` (white: no element) of a caster of `ramp` is drawn in: its
## element's, else its caster's ramp's (a seat's hat colour, the enemies' Blight).
static func colour_of(tint: Color, ramp: int) -> Color:
	if not tint.is_equal_approx(Color.WHITE):
		return Color(tint.r, tint.g, tint.b, 1.0)
	return ProjectilesScript.ramp_color(ramp)


## Where lob `r` of `view`'s ball is drawn now: up its arc over its shadow, at whole art pixels.
static func ball_at(view: LobView, r: int) -> Vector2:
	var at: Vector2 = view.ground(r) + Vector2(0.0, -view.height(r))
	return (at * 2.0).round() * 0.5


## Where the ball of lob `id` was drawn last frame, or `now` for one new this frame.
func _drawn_at(id: int, now: Vector2) -> Vector2:
	for i in _last_count:
		if _last_id[i] == id:
			return _last_at[i]
	return now


## Lob `r`'s trail since last frame: its cards' tail motes along the way its ball came.
func _trail(r: int, was: Vector2, at: Vector2, ramp: int, births: BirthsScript) -> void:
	var length: float = was.distance_to(at)
	if not (length > 0.0):
		return
	var core: Color = _colour[r]
	var back: Vector2 = (was - at) / length
	var code: int = ProjectilesScript.tail_code(_view.id[r])
	for n in births.roll(length / TRAIL_STEP):
		if not births.add(at.lerp(was, births.dice()), back, code, ramp, _view.look[r], core, _view.tag[r]):
			return


## The floor's part: each lob's landing ring and its shadow.
func _draw() -> void:
	for r in _view.lobs:
		var tint: Color = _colour[r]
		var share: float = _view.share[r]
		var wide: float = _view.radius[r] * lerpf(MARK_FROM, 1.0, share)
		var mark := Color(tint.r, tint.g, tint.b, MARK_ALPHA * smoothstep(0.0, 0.35, share))
		draw_arc(_view.to[r], wide, 0.0, TAU, 32, mark, MARK_LINE, false)
		draw_circle(_view.to[r], 1.0, mark, true, -1.0, false)
		var size: float = AirRules.shadow_share(_view.height(r))
		var ground: Vector2 = (_view.ground(r) * 2.0).round() * 0.5
		draw_set_transform(ground, 0.0, Vector2(SHADOW_SIZE.x, SHADOW_SIZE.y) * size)
		draw_circle(Vector2.ZERO, 1.0, Color(Palette.OUTLINE, SHADOW_ALPHA * size), true, -1.0, false)
		draw_set_transform(Vector2.ZERO)


## The air's part: each lob's ball.
func _draw_balls() -> void:
	for r in _view.lobs:
		var at: Vector2 = ball_at(_view, r)
		_balls.draw_circle(at, BALL + 0.5, Palette.OUTLINE, true, -1.0, false)
		_balls.draw_circle(at, BALL, _colour[r], true, -1.0, false)
		_balls.draw_circle(at + Vector2(-0.5, -0.5), BALL_CORE, Palette.WHITE_HOT, true, -1.0, false)


## How many lobs it drew this frame (tests).
func drawn() -> int:
	return _view.lobs
