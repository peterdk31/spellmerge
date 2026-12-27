class_name StaffMarks
extends Node2D
## The short marks round a player's staff that say what just happened to it
## (docs/milestones/player-looks.md): grains (the dust of a skid, a dash's landing, the puffs of a cast it could not pay, what
## an element leaves on the head after a cast, the sparks of joy), a bow on the side a blow came from, and
## the light that leaves its head as it is downed and comes back as it gets up. Dust and smoke are Stone,
## a cast's grains its own tint, the rest its player's light shade; all over within a second.
##
## One fixed pool of GRAINS a staff, drawn as plain rects, so they join the batch of the reticle beside it
## (no draw call of their own). Drawn only while something plays; nothing allocates.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

const OUTLINE_COLOR: Color = Color("14121f")
const SMOKE: Color = Color("a39fb8")
## The grains a staff has: a new one takes the oldest one's place.
const GRAINS: int = 16
## What a grain does: it flies on slowing down (dust, sparks), rises (smoke), falls to the floor and lies
## there (a drip), or jumps about where it is (a crackle).
enum Kind { FLY, RISE, DRIP, CRACKLE, SNORE }
## Pulled down (px/s²), by kind; a flying one slows by DRAG a second.
const PULL: Array[float] = [0.0, -30.0, 240.0, 0.0, 0.0]
const DRAG: float = 5.0
const CRACKLE_RATE: float = 30.0
## The bow: its seconds, its radius from the body's middle and how far it is pushed on by its end
## (px), half its width (radians), its thickness at the start (px) and how many rects it is.
const BLOW_TIME: float = 0.24
const BLOW_RADIUS: float = 18.0
const BLOW_ON: float = -3.0
const BLOW_HALF: float = 0.55
const BLOW_WIDTH: float = 2.0
const BLOW_POINTS: int = 7
## The head's light: its seconds, how high it goes and how wide it is (px).
const LIGHT_TIME: float = 0.6
const LIGHT_RISE: float = 20.0
const LIGHT_SIZE: float = 6.0
## The dial of a rest round its feet (`dial`): its half width and height on the floor, its beads and how big one is.
const DIAL: Vector2 = Vector2(15.0, 7.5)
const DIAL_FADE: float = 0.15
const DIAL_BEADS: int = 24
const DIAL_BEAD: float = 2.0

## Whether anything plays: it is stepped only while it does.
var playing: bool = false

var _colour: Color = Color.WHITE
var _middle: Vector2 = Vector2.ZERO
var _blow_left: float = 0.0
var _blow_angle: float = 0.0
var _light_left: float = 0.0
var _light_at: Vector2 = Vector2.ZERO
var _light_leaves: bool = true
## The dial: how much of it is left, and how much it shows.
var _dial_left: float = 0.0
var _dial_shown: float = 0.0
## What the dial was told since the last step; untold, it fades.
var _dial_told: float = 0.0
## The grains, in the world: where each is and goes, its seconds left and in all, its size (px), kind, colour and floor.
var _at: PackedVector2Array = PackedVector2Array()
var _go: PackedVector2Array = PackedVector2Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _life: PackedFloat32Array = PackedFloat32Array()
var _size: PackedFloat32Array = PackedFloat32Array()
var _kind: PackedByteArray = PackedByteArray()
var _tint: PackedColorArray = PackedColorArray()
var _floor: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
## Where the body stood as last stepped (the world), and a count that sets grains apart (no dice).
var _origin: Vector2 = Vector2.ZERO
var _turn: float = 0.0


func _init() -> void:
	name = "Marks"
	_at.resize(GRAINS)
	_go.resize(GRAINS)
	_left.resize(GRAINS)
	_life.resize(GRAINS)
	_size.resize(GRAINS)
	_kind.resize(GRAINS)
	_tint.resize(GRAINS)
	_floor.resize(GRAINS)


## Its player's light shade, and the middle of the body the marks are round (from its feet).
func dress(colour: Color, middle: Vector2) -> void:
	_colour = colour
	_middle = middle


## A blow from the side `from` (a unit vector out of the body).
func blow(from: Vector2) -> void:
	if from.is_zero_approx():
		return
	_blow_angle = from.angle()
	_blow_left = BLOW_TIME
	playing = true


## A cough at the tip `at` (from the feet).
func cough(origin: Vector2, at: Vector2) -> void:
	throw(origin, at, Vector2(0.0, -26.0), 1.6, 4, Kind.RISE, SMOKE, 0.5, 1.75)


## Dust from the feet, thrown the way it skids.
func skid(origin: Vector2, way: Vector2) -> void:
	throw(origin, Vector2(0.0, -1.0) + way * 5.0, Vector2(way.x * 80.0, way.y * 50.0 - 14.0), 1.3, 7, Kind.FLY, SMOKE, 0.42, 2.0)


## A ring of dust thrown out over the floor, as a dash comes down.
func ring(origin: Vector2) -> void:
	for n in 8:
		var way: Vector2 = Vector2.from_angle(TAU * float(n) / 8.0)
		_put(origin + way * 3.0, Vector2(way.x * 85.0, way.y * 40.0), Kind.FLY, SMOKE if n % 2 == 0 else _colour, 0.34, 2.0, origin.y)


## Sparks in its player's colour, up and out of `at` (from the feet).
func sparks(origin: Vector2, at: Vector2) -> void:
	throw(origin, at, Vector2(0.0, -75.0), 2.4, 8, Kind.FLY, _colour, 0.55, 1.5)


## The head's light bursts from `at` (from the feet) and leaves, or comes back down into it.
func light_out(origin: Vector2, at: Vector2) -> void:
	_light(at, true)
	throw(origin, at, Vector2(0.0, -34.0), 2.8, 6, Kind.DRIP, _colour, 0.6, 1.5)


func light_in(at: Vector2) -> void:
	_light(at, false)


## A dial of beads on the floor round its feet with `left` of them still there (0 to 1), as much as `shown`: how long it
## still rests. Told each step while it shows; it fades once no longer told.
func dial(left: float, shown: float) -> void:
	_dial_left = left
	_dial_told = shown
	playing = true


## `count` grains of `kind` from `at` (from the feet), going `go` (px/s) fanned over `spread` radians.
func throw(origin: Vector2, at: Vector2, go: Vector2, spread: float, count: int, kind: Kind, colour: Color, seconds: float, size: float) -> void:
	for n in count:
		# Golden angles in place of dice: no two bursts alike, none lopsided.
		_turn = fmod(_turn + 0.618034, 1.0)
		var share: float = (float(n) + 0.5) / float(count) - 0.5
		var way: Vector2 = go.rotated(share * spread)
		# Apart from the first frame: each a little further out, faster and smaller than the last.
		_put(origin + at + way.normalized() * (1.0 + 5.0 * _turn), way * (0.45 + 0.9 * _turn), kind, colour, seconds * (0.65 + 0.35 * _turn), size * (1.15 - 0.5 * _turn), origin.y)


## Nothing plays any more (a snapshot put its body elsewhere).
func clear() -> void:
	_left.fill(0.0)
	_blow_left = 0.0
	_light_left = 0.0
	_dial_shown = 0.0
	_dial_told = 0.0
	playing = false
	queue_redraw()


func step(delta: float, origin: Vector2) -> void:
	_origin = origin
	_blow_left = maxf(_blow_left - delta, 0.0)
	_light_left = maxf(_light_left - delta, 0.0)
	_dial_shown = maxf(_dial_told, move_toward(_dial_shown, 0.0, delta / DIAL_FADE))
	_dial_told = 0.0
	var plays: bool = _blow_left > 0.0 or _light_left > 0.0 or _dial_shown > 0.0
	var slows: float = 1.0 - minf(DRAG * delta, 1.0)
	for i in GRAINS:
		if _left[i] <= 0.0:
			continue
		_left[i] -= delta
		plays = true
		var kind: int = _kind[i]
		var go: Vector2 = _go[i] * (slows if kind != Kind.DRIP else 1.0)
		go.y += PULL[kind] * delta
		var at: Vector2 = _at[i] + go * delta
		if kind == Kind.DRIP and at.y > _floor[i]:
			at.y = _floor[i]
			go = Vector2.ZERO
		_go[i] = go
		_at[i] = at
	# The last one clears what was drawn.
	playing = plays
	queue_redraw()


func _put(at: Vector2, go: Vector2, kind: Kind, colour: Color, seconds: float, size: float, floor_y: float) -> void:
	_at[_next] = at
	_go[_next] = go
	_kind[_next] = kind
	_tint[_next] = colour
	_left[_next] = seconds
	_life[_next] = seconds
	_size[_next] = size
	_floor[_next] = floor_y
	_next = (_next + 1) % GRAINS
	playing = true


func _light(at: Vector2, leaves: bool) -> void:
	_light_at = at
	_light_leaves = leaves
	_light_left = LIGHT_TIME
	playing = true


func _draw() -> void:
	if not playing:
		return
	if _dial_shown > 0.0:
		_draw_dial()
	for i in GRAINS:
		if _left[i] > 0.0:
			_draw_grain(i)
	if _blow_left > 0.0:
		_draw_blow(_blow_left / BLOW_TIME)
	if _light_left > 0.0:
		_draw_light(1.0 - _light_left / LIGHT_TIME)


## A grain shrinks away to nothing; smoke swells first; a crackle jumps.
func _draw_grain(i: int) -> void:
	var left: float = _left[i] / _life[i]
	var at: Vector2 = _at[i] - _origin
	var half: float = _size[i] * minf(left * 1.6, 1.0) * 0.5
	if _kind[i] == Kind.RISE:
		half *= 1.6 - 0.6 * left
	elif _kind[i] == Kind.CRACKLE:
		var beat: float = floorf(_left[i] * CRACKLE_RATE) + float(i) * 2.4
		at += Vector2(sin(beat * 12.9), cos(beat * 7.7)) * 5.0
		draw_rect(Rect2(at - Vector2(half * 2.6, 0.25), Vector2(half * 5.2, 0.5)), _tint[i])
	var pixel: float = 1.0 / ArtDetail.DETAIL
	if _kind[i] == Kind.SNORE:
		_draw_snore((at / pixel).round() * pixel, half, _tint[i])
		return
	half = maxf(roundf(half / pixel) * pixel, pixel * 0.5)
	draw_rect(Rect2((at / pixel).round() * pixel - Vector2(half, half), Vector2(half, half) * 2.0), _tint[i])


## A letter z about `at`, `half` px to each side, over its dark edge.
func _draw_snore(at: Vector2, half: float, colour: Color) -> void:
	for edge in 2:
		var thick: float = 1.0 if edge == 1 else 2.0
		var tint: Color = colour if edge == 1 else OUTLINE_COLOR
		var points := Vector2(half, half)
		draw_line(at + Vector2(-points.x, -points.y), at + Vector2(points.x, -points.y), tint, thick)
		draw_line(at + Vector2(points.x, -points.y), at + Vector2(-points.x, points.y), tint, thick)
		draw_line(at + Vector2(-points.x, points.y), at + points, tint, thick)


## The beads go out one after the other from the top round, each shrinking away as its turn comes.
func _draw_dial() -> void:
	for n in DIAL_BEADS:
		var share: float = clampf(_dial_left * DIAL_BEADS - float(DIAL_BEADS - 1 - n), 0.0, 1.0)
		var at: Vector2 = Vector2.from_angle(TAU * float(n) / DIAL_BEADS - PI * 0.5) * DIAL
		var size: float = DIAL_BEAD * share * _dial_shown
		var back: float = (size + 1.0) * _dial_shown
		draw_rect(Rect2(at - Vector2(back, back) * 0.5, Vector2(back, back)), OUTLINE_COLOR)
		if size > 0.0:
			draw_rect(Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), _colour)


## The bow thins and is pushed into the body as it goes (`left`: 1 to 0).
func _draw_blow(left: float) -> void:
	var radius: float = BLOW_RADIUS + BLOW_ON * (1.0 - left)
	var half: float = BLOW_HALF * (0.55 + 0.45 * left)
	var step_on: float = 2.0 * half / float(BLOW_POINTS - 1)
	var length: float = radius * step_on + 0.5
	var colour: Color = _colour.lerp(Color.WHITE, left)
	for edge in 2:
		for n in BLOW_POINTS:
			var angle: float = _blow_angle - half + step_on * n
			# Thick in its middle, thin at its ends.
			var width: float = BLOW_WIDTH * left * (1.0 - 0.7 * absf(float(n) / float(BLOW_POINTS - 1) * 2.0 - 1.0)) + (1.0 if edge == 0 else 0.0)
			draw_set_transform(_middle + Vector2.from_angle(angle) * radius, angle)
			draw_rect(Rect2(-width * 0.5, -length * 0.5, width, length), OUTLINE_COLOR if edge == 0 else colour)
	draw_set_transform(Vector2.ZERO)


## A star of light with four rays: up and gone, or down and in.
func _draw_light(gone: float) -> void:
	var up: float = gone if _light_leaves else 1.0 - gone
	var size: float = LIGHT_SIZE * (1.0 - gone * gone if _light_leaves else smoothstep(0.0, 0.3, gone) * (1.0 - smoothstep(0.85, 1.0, gone)))
	if size < 0.5:
		return
	var at: Vector2 = _light_at + Vector2(sin(up * 6.0) * 2.0, -LIGHT_RISE * up)
	draw_rect(Rect2(at - Vector2(size, 0.5), Vector2(size * 2.0, 1.0)), _colour)
	draw_rect(Rect2(at - Vector2(0.5, size), Vector2(1.0, size * 2.0)), _colour)
	var core: float = size * 0.35
	draw_rect(Rect2(at - Vector2(core, core), Vector2(core, core) * 2.0), _colour)
	draw_rect(Rect2(at - Vector2(core, core) * 0.6, Vector2(core, core) * 1.2), Color.WHITE)
