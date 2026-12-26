extends Node2D
## A lodger of the castle's cup as it is drawn (docs/milestones/wizards-castle.md, "Who lives in the cup"), as
## `lodger_moves.gd` has it move. It stands among the bodies of the world, right over its home (a body before the cup is
## over it, one behind it under both), and is drawn in four layers: the dark of the cup's mouth; its body, bent along a
## curve and darker the deeper it stands; the rim of its home over it (the home's own picture again, only the piece of it
## in front); and over the room's light its eyes, a little of its body, so it stands out from the brown of a hall by
## candle, and its words. A small pale lamp lights it as it comes up.
##
## View only: nothing in the game reads it.

const MovesScript := preload("res://gameplay/feel/lodger_moves.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")

const VIEW_ONLY: bool = true

## Over the room's light.
const OVER_Z: int = SpectacleScript.MOTE_Z + 1
## World pixels an art pixel.
const ART: float = 0.5
## The cup's mouth: its middle from the cup's feet (world pixels), where that is in the cup's picture, and (art pixels) half
## its width and height within the rim and out to where the rim is covered.
const MOUTH: Vector2 = Vector2(-26.0, -29.5)
const MOUTH_IN_ART: Vector2 = Vector2(30.0, 77.0)
const INNER: Vector2 = Vector2(16.0, 51.0)
const COVER: Vector2 = Vector2(25.0, 61.0)
## Where the middle between its eyes is (art pixels from the mouth's middle), and the way from its foot to it, down in the
## dark, over the rim and out; and what the way out bows round.
const EYES_DOWN: Vector2 = Vector2(3.0, 5.0)
const EYES_PEEK: Vector2 = Vector2(-3.0, -7.0)
const EYES_ROUND: Vector2 = Vector2(-10.0, -52.0)
const EYES_OUT: Vector2 = Vector2(-31.0, -64.0)
## How big it is drawn while it is in, deeper than the rim: it fits in the mouth.
const SMALL: float = 0.8
const TURN_DOWN: float = -0.2
const TURN_OUT: float = -0.4
## How far down in the mouth it is dark, over the rim and out (art pixels from the mouth's middle), and over how many.
const DEEP: Vector2 = Vector2(12.0, 4.0)
const DEEP_OVER: float = 34.0
## Where the piece of the rim before it begins and ends (radians round the mouth) once it is out: from the upper right,
## round by the right, to below. All of it is before it while it is in.
const RIM_FROM: float = -0.63
const RIM_TO: float = 1.95
const RIM_STEPS: int = 28
## The corners of an oval (an eye, the dark of the mouth).
const OVAL: int = 28
## The pieces its body is bent in, how much of it is laid over the room's light, and its lamp.
const PIECES: int = 14
const OVER_LIGHT: float = 0.34
const LAMP_REACH: float = 46.0
const LAMP_STRENGTH: float = 0.8
const LAMP_TINT: Color = Color(0.86, 0.93, 1.0)
const WHITE: Color = Color("f4f1ea")
const WHITE_SHADE: Color = Color("c3bfd2")
## Its words: their size, how far over its eyes, and how far they rise as they come.
const FONT_SIZE: int = 8
const WORDS_OVER: float = 34.0
const WORDS_RISE: float = 4.0
## A thread of smoke: its puffs, how far apart, how fast it rises (art pixels).
const PUFFS: int = 15
const PUFF_STEP: float = 2.6
const PUFF_SPEED: float = 9.0

var moves: MovesScript = null
var lodger: LodgerBase = null
## How much of what lies over the room's light is seen: less while a body stands before it (0 to 1).
var over: float = 1.0
## The home's own picture (null: none is laid over it).
var home: Texture2D = null

## What a frame draws with, made once: a quad's corners, their places on its picture and their shades, and an oval's edge,
## of radius 1 and as it is drawn.
var _corners: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _places: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _shades: PackedColorArray = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _round: PackedVector2Array = PackedVector2Array()
var _edge: PackedVector2Array = PackedVector2Array()
var _over_art: Node2D = Node2D.new()
var _lamp: BodyLamp = BodyLamp.new()
var _clock: float = 0.0
## Where its foot is and the way up it, for this frame's drawing (art pixels from the mouth's middle).
var _foot: Vector2 = Vector2.ZERO
var _up: Vector2 = Vector2.UP
var _long: float = 1.0
var _size: float = 1.0
var _swings: float = 0.0
var _swing_speed: float = 0.0
var _was_at: Vector2 = Vector2.ZERO


func _init() -> void:
	for corner in OVAL:
		_round.append(Vector2.from_angle(TAU * corner / OVAL))
	_edge = _round.duplicate()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over_art.name = "OverTheLight"
	_over_art.z_as_relative = false
	_over_art.z_index = OVER_Z
	_over_art.draw.connect(_draw_over)
	add_child(_over_art)
	_lamp.reach = LAMP_REACH
	_lamp.strength = LAMP_STRENGTH
	_lamp.tint = LAMP_TINT
	_lamp.flicker = 0.0
	_lamp.level = 0.0
	add_child(_lamp)


## `who` lives in the thing whose feet are at `at` (world pixels) and whose picture is `picture`, `seconds` after its room
## was won, its talk by `talk`.
func setup(who: LodgerBase, at: Vector2, picture: Texture2D, seconds: float, talk: int) -> void:
	lodger = who
	home = picture
	# Half a pixel before its home, so it is drawn right over it.
	position = at + Vector2(0.0, 0.5)
	moves = MovesScript.new(who, talk, seconds)
	_place()
	_was_at = eyes_at()


## A frame `delta` long; `to`: the way to whoever is nearest; `alarmed`: something passes too near; `covered`: a body stands
## before it; `crowded`: one stands where it would lean out.
func step(delta: float, to: Vector2, alarmed: bool, covered: bool, crowded: bool) -> void:
	_clock += delta
	moves.step(delta, to, alarmed, crowded)
	over = move_toward(over, 0.0 if covered else 1.0, delta * 5.0)
	_place()
	# What hangs on it swings after it.
	var moved: Vector2 = (eyes_at() - _was_at) / maxf(delta, 0.001)
	_was_at = eyes_at()
	_swing_speed += (-_swings * 60.0 - _swing_speed * 5.0 - moved.x * 0.35) * delta
	_swings = clampf(_swings + _swing_speed * delta, -1.1, 1.1)
	_lamp.position = MOUTH + eyes_at() * ART
	_lamp.ground = Vector2(0.0, -_lamp.position.y)
	_lamp.level = smoothstep(0.15, 0.6, moves.rise)
	queue_redraw()
	_over_art.queue_redraw()


## Where the middle between its eyes is (art pixels from the mouth's middle).
func eyes_at() -> Vector2:
	var rise: float = moves.rise
	if rise <= MovesScript.PEEKS:
		return EYES_DOWN.lerp(EYES_PEEK, rise / MovesScript.PEEKS)
	var out: float = (rise - MovesScript.PEEKS) / (MovesScript.OUT - MovesScript.PEEKS)
	return EYES_PEEK.lerp(EYES_ROUND, out).lerp(EYES_ROUND.lerp(EYES_OUT, out), out)


## Its eyes in the world.
func head() -> Vector2:
	return position + MOUTH + eyes_at() * ART


func _place() -> void:
	var out: float = smoothstep(MovesScript.PEEKS, MovesScript.OUT, moves.rise)
	_up = Vector2.UP.rotated(lerpf(TURN_DOWN, TURN_OUT, out) + moves.lean)
	_size = lerpf(SMALL, 1.0, out)
	_long = 1.0 + moves.stretch
	_foot = Vector2.ZERO
	_foot = eyes_at() - along(lodger.face)


## Where the point `at` of its body's picture is now (art pixels from the mouth's middle): along its bent stem.
func along(at: Vector2) -> Vector2:
	var picture: Vector2 = lodger.body.get_size()
	var high: float = (picture.y - 2.0 - at.y) * _size
	var share: float = high / picture.y
	var side: Vector2 = -_up.orthogonal()
	var bent: float = 2.0 * moves.bend * share
	return _foot + (_up * high + side * moves.bend * share * high) * _long + (side - _up * bent) * (at.x - picture.x * 0.5) * _size


## How bright the point `at` (art pixels from the mouth's middle) is: darker the deeper it stands, and all of it dark while
## it is down; clear where nobody sees it any more.
func _lit(at: Vector2) -> Color:
	var out: float = smoothstep(MovesScript.PEEKS, MovesScript.OUT, moves.rise)
	var deep: float = (at.y - lerpf(DEEP.x, DEEP.y, out)) / DEEP_OVER
	var light: float = (1.0 - 0.75 * clampf(deep, 0.0, 1.0)) * smoothstep(0.12, 0.42, moves.rise)
	return Color(light, light, light, (1.0 - smoothstep(0.85, 1.1, deep)) * smoothstep(0.1, 0.28, moves.rise))


func _draw() -> void:
	if moves == null or moves.open <= 0.0 and moves.rise <= 0.0:
		return
	draw_set_transform(MOUTH, 0.0, Vector2(ART, ART))
	# The dark of its home: darker than the picture's, so it stands out from it.
	draw_colored_polygon(_oval(Vector2.ZERO, INNER), Color(Palette.OUTLINE, 0.6 * smoothstep(0.0, 0.6, moves.time - MovesScript.EYES_AT + 0.6)))
	_draw_smoke(self, 1.0)
	_draw_body(self, 1.0)
	_draw_rim()
	draw_set_transform(Vector2.ZERO)


## Over the room's light: a little of its body, its eyes and its words.
func _draw_over() -> void:
	if moves == null or moves.open <= 0.0 and moves.rise <= 0.0:
		return
	_over_art.draw_set_transform(MOUTH, 0.0, Vector2(ART, ART))
	# Only once it is over the rim: what lies over the light has no rim before it.
	var out: float = smoothstep(0.62, 0.95, moves.rise)
	_draw_body(_over_art, OVER_LIGHT * out * over)
	_draw_eyes(_over_art, over)
	_over_art.draw_set_transform(Vector2.ZERO)
	var shown: float = smoothstep(0.0, 1.0, moves.shown)
	var at: Vector2 = MOUTH + eyes_at() * ART + Vector2(0.0, -WORDS_OVER + WORDS_RISE * (1.0 - shown))
	FolkSpeech.draw(_over_art, moves.line, at, shown, FONT_SIZE)


## Its body along its stem in PIECES pieces, and what hangs on it, on `canvas`, `alpha` of it.
func _draw_body(canvas: CanvasItem, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var picture: Vector2 = lodger.body.get_size()
	var left: Vector2 = along(Vector2.ZERO)
	var right: Vector2 = along(Vector2(picture.x, 0.0))
	for piece in PIECES:
		var from: float = picture.y * piece / PIECES
		var to: float = picture.y * (piece + 1) / PIECES
		var next_left: Vector2 = along(Vector2(0.0, to))
		var next_right: Vector2 = along(Vector2(picture.x, to))
		var above: Color = _lit((left + right) * 0.5)
		var below: Color = _lit((next_left + next_right) * 0.5)
		above.a *= alpha
		below.a *= alpha
		if above.a > 0.0 or below.a > 0.0:
			_quad(left, right, next_right, next_left)
			_places[0] = Vector2(0.0, from / picture.y)
			_places[1] = Vector2(1.0, from / picture.y)
			_places[2] = Vector2(1.0, to / picture.y)
			_places[3] = Vector2(0.0, to / picture.y)
			_shades[0] = above
			_shades[1] = above
			_shades[2] = below
			_shades[3] = below
			canvas.draw_polygon(_corners, _shades, _places, lodger.body)
		left = next_left
		right = next_right
	for part: LodgerPart in lodger.parts:
		var at: Vector2 = along(part.at)
		var turn: float = _swings + part.swings * sin(_clock * TAU / part.seconds) + moves.lean * 0.4
		var shade: Color = _lit(at + Vector2(0.0, part.texture.get_height()))
		shade.a *= alpha
		canvas.draw_set_transform(MOUTH + at * ART, turn, Vector2(ART, ART) * _size)
		canvas.draw_texture(part.texture, -part.hangs_by, shade)
	canvas.draw_set_transform(MOUTH, 0.0, Vector2(ART, ART))


## The piece of its home's rim that is before it: all of it while it is in, its near side once it is out.
func _draw_rim() -> void:
	if home == null:
		return
	var out: float = smoothstep(MovesScript.PEEKS, 0.66, moves.rise)
	var ends: float = lerpf(RIM_FROM + TAU, RIM_TO, out)
	var picture: Vector2 = home.get_size()
	_shades.fill(Color.WHITE)
	for at in RIM_STEPS:
		var a: Vector2 = Vector2.from_angle(lerpf(RIM_FROM, ends, float(at) / RIM_STEPS))
		var b: Vector2 = Vector2.from_angle(lerpf(RIM_FROM, ends, float(at + 1) / RIM_STEPS))
		_quad(a * INNER, b * INNER, b * COVER, a * COVER)
		for corner in 4:
			_places[corner] = (_corners[corner] + MOUTH_IN_ART) / picture
		draw_polygon(_corners, _shades, _places, home)


func _draw_eyes(canvas: CanvasItem, alpha: float) -> void:
	if moves.open <= 0.0 or alpha <= 0.0:
		return
	var size: Vector2 = lodger.eye_size * _size * (1.0 + 0.14 * moves.startle)
	var ink := Color(Palette.OUTLINE, alpha)
	# Down in the dark only their white is seen.
	var line: float = 1.4 * smoothstep(0.12, 0.42, moves.rise)
	for eye in 2:
		var side: float = eye * 2.0 - 1.0
		var at: Vector2 = along(lodger.face + Vector2(side * lodger.eyes_apart, 0.0))
		var high: float = size.y * moves.open
		if high < 0.7:
			canvas.draw_line(at - Vector2(size.x, 0.0), at + Vector2(size.x, 0.0), ink, 1.6)
			continue
		if line > 0.0:
			canvas.draw_colored_polygon(_oval(at, Vector2(size.x + line, high + line)), ink)
		canvas.draw_colored_polygon(_oval(at, Vector2(size.x, high)), Color(WHITE_SHADE, alpha))
		canvas.draw_colored_polygon(_oval(at - Vector2(0.0, high * 0.1), Vector2(size.x, high * 0.9)), Color(WHITE, alpha))
		var pupil: Vector2 = Vector2(2.4, minf(3.3, high)) * (1.0 - 0.3 * moves.startle)
		var sees: Vector2 = at + moves.look * Vector2(2.2, 2.6) * moves.open
		canvas.draw_colored_polygon(_oval(sees, pupil), ink)
		if high > 4.0:
			canvas.draw_rect(Rect2(sees + Vector2(-1.6, -2.4), Vector2(1.5, 1.5)), Color(WHITE, alpha))
		if line > 0.0:
			_draw_brow(canvas, at, side, size, alpha * line / 1.4)


## The brow over the eye at `at`: down to the middle as it is cross, up as it is worried or startled.
func _draw_brow(canvas: CanvasItem, at: Vector2, side: float, size: Vector2, alpha: float) -> void:
	var temper: float = lerpf(lodger.temper, -0.8, moves.startle)
	var middle: Vector2 = at + Vector2(0.0, -size.y - 4.6 - 2.6 * moves.startle - 1.2 * moves.shown * absf(sin(_clock * 5.5)))
	var along_brow := Vector2(5.0, -2.4 * temper * side)
	canvas.draw_line(middle - along_brow * 1.12, middle + along_brow * 1.12, Color(Palette.OUTLINE, alpha), 5.0)
	canvas.draw_line(middle - along_brow, middle + along_brow, Color(lodger.brows, alpha), 2.6)


## A thread of smoke out of it, wavering up, thinner the higher.
func _draw_smoke(canvas: CanvasItem, alpha: float) -> void:
	if lodger.smoke.a <= 0.0:
		return
	var from: Vector2 = along(lodger.smokes_at)
	var seen: float = smoothstep(0.55, 0.95, moves.rise) * alpha
	var goes: float = fmod(_clock * PUFF_SPEED, PUFF_STEP)
	for puff in PUFFS:
		var up: float = puff * PUFF_STEP + goes
		var share: float = up / (PUFFS * PUFF_STEP)
		var at: Vector2 = from + Vector2(sin(up * 0.22 - _clock * 1.6) * 5.0 * share + sin(_clock * 0.7) * 5.0 * share * share, -up)
		canvas.draw_circle(at, lerpf(1.7, 0.9, share), Color(lodger.smoke, lodger.smoke.a * seen * (1.0 - share) * minf(up / 3.0, 1.0)))


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	_corners[0] = a
	_corners[1] = b
	_corners[2] = c
	_corners[3] = d


## An oval round `at`, in the one array kept for it: draw it before asking for the next.
func _oval(at: Vector2, radii: Vector2) -> PackedVector2Array:
	for corner in OVAL:
		_edge[corner] = at + _round[corner] * radii
	return _edge
