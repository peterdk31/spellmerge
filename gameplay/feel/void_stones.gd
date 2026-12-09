class_name VoidStones
extends Node2D
## The stepping stones of light under a Void Step's wearer on the void (the owner, 2026-12-09: "faint
## stepping stones of light appear under your feet as you go and fade behind you"). View only: nothing
## in the game reads it; it reads each seat's own body's view row (`BodyView.is_on_void`, the Mover's
## `on_void`: the wearer standing over the void) and where the body is drawn (`ActorsView.place_of`).
##
## **The stones:** while a seat's body stands on the void, a stone lies under its feet; once it has
## walked SPACING from the last one, another is laid there, a little to the side of its way, left and
## right in turn, as footsteps. The stone under its feet stays lit; every other fades behind it.
##
## **Smooth** (docs/STYLE.md, "Smooth"): a stone fades in over FADE_IN and out over FADE_OUT, never
## popping; a faint shimmer runs over the lit ones (SHIMMER, on real time). Its art is crisp: SHAPE in
## art pixels at 2x detail (`ArtDetail.DETAIL`), the Void material's two lighter shades and Bone light (docs/STYLE.md, "Palette"), whole art pixels on the art grid. The body's shadow and its light
## are drawn over it as anywhere (`body_shadows.gd`, the light grid), so they carry over.
##
## A child of Feel, top level (world space), over the light as the motes are; Feel steps it once a frame
## (`step`). At most MAX_STONES; nothing is allocated once made.

const ActorsScript := preload("res://core/actors/actors.gd")

const VIEW_ONLY: bool = true

## Over the light's apply, as the motes are (Spectacle's MOTE_Z): a stone is light of its own, never
## darkened by the dark of the void round it. Drawn a little below the feet (FOOT_DROP), so it lies
## under the body's own drawing.
const Z: int = 16
const FOOT_DROP: float = 3.0
const SEATS: int = 4
## How far a body walks from its last stone before the next is laid, in pixels.
const SPACING: float = 11.0
## How far a stone lies to the side of the way walked, left and right in turn, in pixels.
const SIDE: float = 2.5
## Seconds a stone takes to light, and to fade once its wearer has walked off it.
const FADE_IN: float = 0.12
const FADE_OUT: float = 1.1
## How bright a lit stone is at most (faint: the void shows through), and how far the shimmer dips it.
const BRIGHT: float = 0.8
const SHIMMER: float = 0.12
## The shimmer's speed, in turns a second, and how far apart in its turn two stones are by their place.
const SHIMMER_SPEED: float = 0.7
const SHIMMER_SPREAD: float = 0.045
## At most this many stones at once (32 a seat, more than a wearer lays in FADE_OUT at a dash); a full
## pool takes the faintest.
const MAX_STONES: int = 128
## One art pixel in world pixels (2x detail).
const ART: float = 1.0 / ArtDetail.DETAIL
## The stone, in art pixels, its middle on the feet: r its rim (Void base), b its body (Void light),
## l its lit top and w a glint (Bone light), . nothing: light on the dark, so it reads over the void.
const SHAPE: PackedStringArray = [
	".....rrrrrr.....",
	"...rrllllllrr...",
	".rrlllwlbbbbbrr.",
	"rllbbbbbbbbbbbbr",
	"rbbbbbbbbbbbbbbr",
	".rrbbbbbbbbbbrr.",
	"...rrrrrrrrrr...",
]
const COLOURS: Dictionary[String, Color] = {
	"r": Color("a0309a"),
	"b": Color("e08ad8"),
	"l": Color("f4f1ea"),
	"w": Color("f4f1ea"),
}

## Each stone: where it lies (world pixels, on the art grid), how lit it is (0 to 1), and the seat
## whose wearer laid it (-1: a free slot).
var _at: PackedVector2Array = PackedVector2Array()
var _lit: PackedFloat32Array = PackedFloat32Array()
var _seat: PackedInt32Array = PackedInt32Array()
## By seat: its current stone (the one under its feet; -1: none) and which side the next goes to.
var _under: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _side: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
var _clock: float = 0.0
var _count: int = 0
## SHAPE's drawn art pixels, worked out once: each one's corner from the stone's middle and its colour.
var _cells: PackedVector2Array = PackedVector2Array()
var _cell_colours: PackedColorArray = PackedColorArray()


func _init() -> void:
	name = "VoidStones"
	_at.resize(MAX_STONES)
	_lit.resize(MAX_STONES)
	_seat.resize(MAX_STONES)
	_seat.fill(-1)
	var corner: Vector2 = -Vector2(SHAPE[0].length(), SHAPE.size()) * 0.5 * ART
	for y in SHAPE.size():
		for x in SHAPE[y].length():
			var key: String = SHAPE[y][x]
			if key != ".":
				_cells.append(corner + Vector2(x, y) * ART)
				_cell_colours.append(COLOURS[key])


func _ready() -> void:
	top_level = true
	z_index = Z


## How many stones lie now (lit or fading; for tests).
func count() -> int:
	return _count


## Stone `index`'s place and light (for tests): its seat's current stone first (`current_of`).
func at_of(index: int) -> Vector2:
	return _at[index]


func lit_of(index: int) -> float:
	return _lit[index]


## Seat `seat`'s current stone, under its feet (-1: none).
func current_of(seat: int) -> int:
	return _under[seat]


## Every stone gone at once (a new world: nothing of the last one stays).
func clear() -> void:
	_seat.fill(-1)
	_lit.fill(0.0)
	_under.fill(-1)
	_count = 0
	queue_redraw()


## Once a frame, `real_delta` real seconds on: a stone laid under each wearer on the void who walked
## SPACING from its last, the one under its feet lit, every other fading.
func step(actor_table: ActorsScript, real_delta: float) -> void:
	var dt: float = maxf(real_delta, 0.0)
	_clock += dt
	var table: ActorsView = actor_table.view if actor_table != null else null
	for seat in SEATS:
		var body: Actor = null
		if table != null:
			var id: int = table.home_of_seat(seat)
			body = table.node_of(id) as Actor if id != ActorsScript.NONE else null
		if body == null or not body.is_inside_tree() or body.seen == null or not body.seen.is_on_void():
			_under[seat] = -1
			continue
		var feet: Vector2 = table.place_of(body)
		var under: int = _under[seat]
		if under >= 0 and _seat[under] == seat:
			if feet.distance_to(_at[under]) < SPACING:
				continue
			_lay(seat, feet, _at[under])
		else:
			_lay(seat, feet, feet)
	var drawn: bool = _count > 0
	for i in MAX_STONES:
		if _seat[i] < 0:
			continue
		var seat: int = _seat[i]
		if _under[seat] == i:
			_lit[i] = minf(_lit[i] + dt / FADE_IN, 1.0)
		else:
			_lit[i] -= dt / FADE_OUT
			if _lit[i] <= 0.0:
				_seat[i] = -1
				_lit[i] = 0.0
				_count -= 1
	if drawn:
		queue_redraw()


## A stone for seat `seat` under `feet`, beside the way walked from `last` (left and right in turn).
func _lay(seat: int, feet: Vector2, last: Vector2) -> void:
	var way: Vector2 = feet - last
	var side: Vector2 = Vector2(-way.y, way.x).normalized() * SIDE * _side[seat] if way.length_squared() > 0.0 else Vector2.ZERO
	_side[seat] = -_side[seat]
	var slot: int = _free_slot()
	if _seat[slot] < 0:
		_count += 1
	_at[slot] = ((feet + side + Vector2(0.0, FOOT_DROP)) / ART).round() * ART
	_lit[slot] = 0.0
	_seat[slot] = seat
	_under[seat] = slot


## A free slot, else the faintest stone no wearer stands on.
func _free_slot() -> int:
	var faintest: int = -1
	for i in MAX_STONES:
		if _seat[i] < 0:
			return i
		if _under[_seat[i]] == i:
			continue
		if faintest < 0 or _lit[i] < _lit[faintest]:
			faintest = i
	return faintest if faintest >= 0 else 0


func _draw() -> void:
	var pixel := Vector2(ART, ART)
	for i in MAX_STONES:
		if _seat[i] < 0 or _lit[i] <= 0.0:
			continue
		var turn: float = _clock * SHIMMER_SPEED + (_at[i].x + _at[i].y) * SHIMMER_SPREAD
		var alpha: float = _lit[i] * BRIGHT * (1.0 - SHIMMER * (0.5 + 0.5 * sin(turn * TAU)))
		for c in _cells.size():
			var colour: Color = _cell_colours[c]
			colour.a = alpha
			draw_rect(Rect2(_at[i] + _cells[c], pixel), colour)
