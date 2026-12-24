class_name BrokenEarth
extends Node2D
## The earth broken open round the foot of a body that comes up out of it (`SpawnStyle.breaks`): a low mound
## with crumbs on it, drawn in front of the body where it is cut at the floor, and the hole and the crumbs
## behind it (`draw_back`, on the floor's own look). It breaks as the body's mark stage goes, crumbles while the
## body rises, and settles over SETTLES seconds once it stands. A node of the world the body is in, a little in
## front of it, so whoever stands before it stands before its earth too.
##
## View only: nothing in the game reads it; `SpawnLook` makes, steps and frees it, and `BurrowLook` where a body that
## went under the ground comes up.

const VIEW_ONLY: bool = true

const SETTLES: float = 0.9
## The mound's height at its middle (px), its crumbs, and how high they hop while the body rises (px).
const HIGH: float = 5.0
const CRUMBS: int = 16
const HOP: float = 2.0
const FLAT: float = 0.34
const THROWN: int = 18
## A crest's rim is so far on the way to white from the floor's light shade; its dust: the puffs, how high they drift (px).
const RIM: float = 0.6
## How much of the rim shows over the room's dark (`draw_crest`).
const GLINT: float = 0.5
const DUST: int = 9
const DRIFT: float = 11.0

## How wide it is broken each way (px), the floor's shades (light, base, shadow), how far it is broken
## (0 to 1), how much the body stirs it (0 to 1).
var wide: float = 0.0
## Its mound this many times as high.
var heaped: float = 1.0
var shades: PackedColorArray = SpawnLook.NO_FLOOR
var broken: float = 0.0
var stirred: float = 0.0
## How far its crest is lit and dusty (0 to 1), so it is found at once on a dark floor: a body steered under it.
var crest: float = 0.0
## How much of it is left once the body stands (1: all); set to go on whenever it is not `held`.
var left: float = 1.0
## Seconds since clods were thrown out of it (under 0: none were).
var thrown: float = -1.0
var held: bool = true
var _clock: float = 0.0


## The body is `share` through its spawn as `style` times it.
func follow(share: float, style: SpawnStyle) -> void:
	broken = smoothstep(0.0, style.mark_end, share)
	stirred = broken * (1.0 - smoothstep(style.close_from, 1.0, share))
	left = 1.0


## False once it is all settled.
func step(delta: float) -> bool:
	_clock += delta
	if thrown >= 0.0:
		thrown += delta
	if not held:
		stirred = 0.0
		left -= delta / SETTLES
	queue_redraw()
	return left > 0.0


## How much of it there is now (0 to 1).
func amount() -> float:
	return broken * smoothstep(0.0, 1.0, left)


func _draw() -> void:
	var much: float = amount()
	if much <= 0.0:
		return
	# It grows out from its middle, and settles back to it.
	var spread: float = lerpf(0.3, 1.0, much)
	var lit: float = crest * smoothstep(0.0, 1.0, left)
	var rim: Color = shades[0].lerp(Color.WHITE, RIM * lit)
	var face: Color = shades[1].lerp(shades[0], 0.6 * lit)
	var x: float = -floorf(wide * spread)
	while x < wide * spread:
		var high: float = _high(x / spread) * much
		if high >= 0.5:
			var low: float = high * FLAT
			draw_rect(Rect2(x, -high, 0.5, high + low), shades[1])
			if lit > 0.0:
				draw_rect(Rect2(x, -high, 0.5, roundf(high) * 0.5), face)
			draw_rect(Rect2(x, -high, 0.5, 0.5), rim)
			if lit > 0.0:
				draw_rect(Rect2(x, -high + 0.5, 0.5, 0.5), shades[1].lerp(rim, lit))
			draw_rect(Rect2(x, low - 0.5, 0.5, 1.0), shades[2])
		x += 0.5
	for n in CRUMBS / 2:
		_crumb(self, Vector2.ZERO, n * 2, much)
	if lit > 0.0:
		_draw_dust(rim, lit * much)
	if thrown >= 0.0:
		_draw_thrown()


## Its crest's rim again on `on`, over the room's dark, or a dark room hides it.
func draw_crest(on: CanvasItem) -> void:
	var much: float = amount()
	var lit: float = crest * smoothstep(0.0, 1.0, left)
	if lit <= 0.0 or much <= 0.0:
		return
	var rim := Color(shades[0].lerp(Color.WHITE, RIM), GLINT * lit)
	var spread: float = lerpf(0.3, 1.0, much)
	var x: float = -floorf(wide * spread)
	while x < wide * spread:
		var high: float = _high(x / spread) * much
		if high >= 0.5:
			on.draw_rect(Rect2(global_position + Vector2(x, -high), Vector2(0.5, 1.0)), rim)
		x += 0.5


## The dust off its crest: crisp puffs that drift up, grow and go, each over and over at its own pace.
func _draw_dust(colour: Color, much: float) -> void:
	for n in DUST:
		var beat: float = fposmod(_clock * lerpf(1.0, 1.7, EntranceLook.roll(n, 41)) + EntranceLook.roll(n, 42), 1.0)
		var out: float = (EntranceLook.roll(n, 43) * 2.0 - 1.0) * wide * lerpf(0.7, 1.1, beat)
		var size: float = roundf(lerpf(1.0, 3.0, beat) * 2.0) * 0.5
		var at: Vector2 = (Vector2(out, -_high(clampf(out, -wide, wide)) * much - DRIFT * beat) * 2.0).round() * 0.5
		draw_rect(Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), Color(colour, 0.75 * much * sin(beat * PI)))


## The clods thrown out of it: each flies its arc, lies where it fell and goes as the earth settles.
func _draw_thrown() -> void:
	for n in THROWN:
		var flies: float = lerpf(0.3, 0.55, EntranceLook.roll(n, 31))
		var t: float = minf(thrown / flies, 1.0)
		var way: float = TAU * (float(n) + EntranceLook.roll(n, 32)) / THROWN
		var far: float = wide * lerpf(0.8, 2.3, EntranceLook.roll(n, 33))
		var high: float = lerpf(9.0, 26.0, EntranceLook.roll(n, 34)) * 4.0 * t * (1.0 - t)
		var at := Vector2(cos(way) * far * t, sin(way) * far * 0.5 * t - high)
		var size: float = roundf(lerpf(1.5, 4.0, EntranceLook.roll(n, 35)) * smoothstep(0.0, 0.6, left) * 2.0) * 0.5
		if size > 0.0:
			EntranceLook.clod(self, (at * 2.0).round() * 0.5, size, shades)


## The hole behind the body, `open` of the way (0 to 1), and the crumbs up round it, on `on`.
func draw_back(on: CanvasItem, open: float = 1.0) -> void:
	var much: float = amount() * open
	if much <= 0.0:
		return
	var across: float = wide * 0.85 * much
	var high: float = across * 0.42
	var y: float = -high + 0.25
	while y < high:
		var half: float = roundf(across * sqrt(maxf(1.0 - (y / high) * (y / high), 0.0)) * 2.0) * 0.5
		on.draw_rect(Rect2(global_position.x - half, global_position.y - 2.0 + y, half * 2.0, 0.5), shades[2].darkened(SpawnLook.MARK_DARKEN))
		y += 0.5
	for n in CRUMBS / 2:
		_crumb(on, global_position, n * 2 + 1, much)


## The mound's height `x` px from its middle, uneven.
func _high(x: float) -> float:
	var out: float = absf(x) / wide
	var rough: float = 0.72 + 0.28 * sin(x * 1.1 + 0.6) * sin(x * 0.47 + 2.0)
	return HIGH * heaped * sqrt(maxf(1.0 - out * out, 0.0)) * rough


## Crumb `n`: an odd one behind the body, an even one before it.
func _crumb(on: CanvasItem, from: Vector2, n: int, much: float) -> void:
	var out: float = EntranceLook.roll(n, 1) * 2.0 - 1.0
	var size: float = roundf(lerpf(1.0, 3.0, EntranceLook.roll(n, 2)) * much * 2.0) * 0.5
	if size <= 0.0:
		return
	var behind: bool = n % 2 == 1
	var y: float = -wide * 0.34 * much * sqrt(1.0 - out * out) if behind else lerpf(0.5, 2.5, EntranceLook.roll(n, 3)) - _high(out * wide) * 0.5 * much
	var hop: float = HOP * stirred * absf(sin(_clock * lerpf(7.0, 12.0, EntranceLook.roll(n, 4)) + float(n)))
	EntranceLook.clod(on, ((from + Vector2(out * wide * lerpf(0.3, 1.1, much), y - hop)) * 2.0).round() * 0.5, size, shades)
