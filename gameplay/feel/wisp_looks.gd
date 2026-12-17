extends Node2D
## The wisps (the Wisp Swarm card, content/spells/carriers/wisps/; the owner, 2026-12-16: "a loose
## cloud of many tiny, weak motes that drift and flock toward nearby enemies"), drawn by Feel from one
## typed read of them a frame (`SpellsView.wisps`, a `WispView`): nothing here is simulated, and the
## game plays the same without it.
##
## Each wisp is a soft, flickering mote of light, never a straight streak:
## - **its glow**, a soft halo round it (an effect's softness, docs/STYLE.md, "Smooth") in its core
##   colour, breathing and flickering at its own phase;
## - **its body**, a small bright dot in its core colour with a white-hot middle;
## - **its spark**, a speck that circles it, so a hovering cloud swirls even where it stands;
## - **its trail**, its cards' tail motes laid by distance behind it (`births`), as a shot lays its tail.
##
## Nothing pops: a new wisp fades in over FADE_IN seconds from nothing, and a spent one (its row
## FADING, `WispView.fade`) fades out as it swells a little. Its hit is its card's `impact_cue`, its
## end its `end_cue`. Nothing is allocated once its lists are as long as the most wisps seen.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")

const VIEW_ONLY: bool = true

## Where the wisps are drawn among the rest: in the air with the shots.
const AIR_Z: int = ProjectilesScript.DRAW_Z - 1
## Seconds a new wisp takes to fade in.
const FADE_IN: float = 0.18
## Its glow's radius and strength, its body's radius and its white-hot middle's (world pixels).
const GLOW: float = 5.0
const GLOW_ALPHA: float = 0.22
const HALO: float = 2.6
const HALO_ALPHA: float = 0.55
const BODY: float = 1.3
## How much a spent wisp swells as it fades out (a share of its size).
const SWELL: float = 0.6
## Its flicker: how deep (a share of its light) and how fast (radians a second, and a second rate
## beside it so it never repeats plainly).
const FLICKER: float = 0.3
const FLICKER_RATE: float = 17.0
const FLICKER_RATE_2: float = 7.3
## Its spark: how far round it circles, how fast (radians a second) and how big.
const SPARK_RING: float = 3.2
const SPARK_RATE: float = 9.0
const SPARK: float = 0.6
## Pixels of flight for each tail mote of its trail.
const TRAIL_STEP: float = 4.0

## The wisps drawn this frame (the view read in `step`; the empty one for none).
var _none: WispView = WispView.new()
var _view: WispView = _none
## How many wisps `step` made ready to draw (what `_draw` draws, whatever the view holds by then).
var _count: int = 0
## The wisps drawn last frame: how many, their ids and where each was; and this frame's.
var _last_count: int = 0
var _last_id: PackedInt64Array = PackedInt64Array()
var _last_at: PackedVector2Array = PackedVector2Array()
var _next_id: PackedInt64Array = PackedInt64Array()
var _next_at: PackedVector2Array = PackedVector2Array()
## Each wisp's colour this frame: its element's, or its caster's ramp's when it has none.
var _colour: PackedColorArray = PackedColorArray()


func _init() -> void:
	name = "WispLooks"
	z_index = AIR_Z
	z_as_relative = false


## Draws the wisps of `view` this frame, their trails into `births` (null: none), in the ramp
## `ramp_of` gives a wisp's caster.
func step(view: WispView, ramp_of: Callable, births: BirthsScript) -> void:
	_view = view if view != null else _none
	if _next_id.size() < _view.wisps:
		_next_id.resize(_view.wisps)
		_next_at.resize(_view.wisps)
	if _colour.size() < _view.wisps:
		_colour.resize(_view.wisps)
	for r in _view.wisps:
		var ramp: int = int(ramp_of.call(_view.caster[r]))
		_colour[r] = colour_of(_view.core[r], ramp)
		var at: Vector2 = _view.at[r]
		var was: Vector2 = _drawn_at(r, _view.id[r], at)
		_next_id[r] = _view.id[r]
		_next_at[r] = at
		if births != null and _view.fade[r] <= 0.0:
			_trail(r, was, at, ramp, births)
	var ids: PackedInt64Array = _last_id
	var ats: PackedVector2Array = _last_at
	_last_id = _next_id
	_last_at = _next_at
	_next_id = ids
	_next_at = ats
	_last_count = _view.wisps
	_count = _view.wisps
	queue_redraw()


## The colour a wisp tinted `tint` (white: no element) of a caster of `ramp` is drawn in: its
## element's, else its caster's ramp's (a seat's hat colour, the enemies' Blight).
static func colour_of(tint: Color, ramp: int) -> Color:
	if not tint.is_equal_approx(Color.WHITE):
		return Color(tint.r, tint.g, tint.b, 1.0)
	return ProjectilesScript.ramp_color(ramp)


## How strongly wisp `r` of `view` is drawn now, 0 to 1: faded in from its birth, out once spent.
static func strength(view: WispView, r: int) -> float:
	return smoothstep(0.0, FADE_IN, view.age[r]) * (1.0 - smoothstep(0.0, 1.0, view.fade[r]))


## Wisp `r`'s flicker now, about 1 (its own phase from its id).
static func flicker(view: WispView, r: int) -> float:
	var phase: float = float(view.id[r] % 64) * 0.731
	var t: float = view.age[r]
	return 1.0 - FLICKER * (0.5 + 0.25 * sin(t * FLICKER_RATE + phase) + 0.25 * sin(t * FLICKER_RATE_2 + phase * 2.1))


## Where the wisp `id` (row `r` this frame) was drawn last frame, or `now` for one new this frame.
## Its row last frame first: the view lists them in the same order while none starts or ends.
func _drawn_at(r: int, id: int, now: Vector2) -> Vector2:
	if r < _last_count and _last_id[r] == id:
		return _last_at[r]
	for i in _last_count:
		if _last_id[i] == id:
			return _last_at[i]
	return now


## Wisp `r`'s trail since last frame: its cards' tail motes along the way it came.
func _trail(r: int, was: Vector2, at: Vector2, ramp: int, births: BirthsScript) -> void:
	var length: float = was.distance_to(at)
	if not (length > 0.0):
		return
	var back: Vector2 = (was - at) / length
	var code: int = ProjectilesScript.tail_code(_view.id[r])
	for n in births.roll(length / TRAIL_STEP):
		if not births.add(at.lerp(was, births.dice()), back, code, ramp, _view.look[r], _colour[r], _view.tag[r]):
			return


func _draw() -> void:
	for r in mini(_count, _view.wisps):
		var power: float = strength(_view, r)
		if power <= 0.0:
			continue
		var light: float = power * flicker(_view, r)
		var size: float = 1.0 + SWELL * _view.fade[r]
		var at: Vector2 = _view.at[r]
		var tint: Color = _colour[r]
		draw_circle(at, GLOW * size, Color(tint.r, tint.g, tint.b, GLOW_ALPHA * light), true, -1.0, true)
		draw_circle(at, HALO * size, Color(tint.r, tint.g, tint.b, HALO_ALPHA * light), true, -1.0, true)
		draw_circle(at, BODY, Color(Palette.WHITE_HOT, light), true, -1.0, true)
		var turn: float = _view.age[r] * SPARK_RATE + float(_view.id[r] % 16) * 0.39
		var spark: Vector2 = at + Vector2(cos(turn), sin(turn)) * SPARK_RING * size
		draw_circle(spark, SPARK, Color(tint.r, tint.g, tint.b, 0.8 * light), true, -1.0, true)


## How many wisps it drew this frame (tests).
func drawn() -> int:
	return _view.wisps
