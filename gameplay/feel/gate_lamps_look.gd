extends RefCounted
## A dark way's lamps, as `gate_band_looks.gd` draws them (open-world OW5b; the redraw of 2026-12-11):
## an iron brazier on a stone post, made to be lit.
##
## - **Unlit:** cold and sooty: dead coals and grey ash in its bowl, soot up its post, no light.
## - **Lighting** (`lit` 0 ... 1, `GateBandLooks.LIGHT_SECONDS`): a spark catches in the coals, the
##   coals take the glow, and a flame grows out of them, its glow (an effect) with it; the dark's
##   shader pushes the dark back and lays the light on the floor (`gate_dark.gdshader`).
## - **Lit:** a flickering flame in fire's shades, its heart white-hot, stepping through FLAME_FRAMES
##   at FLAME_FPS (pixel art's frames; its size eases), embers rising off it now and then.
##
## Drawn in world space round each lamp's place (whole art pixels, 2x detail), over the dark. Nothing
## is allocated a frame.

## One art pixel in world pixels (2x detail).
const ART: float = 1.0 / float(ArtDetail.DETAIL)
## The flame's frames and how fast it steps through them.
const FLAME_FRAMES: int = 4
const FLAME_FPS: float = 10.0
## The flame's width a frame (art pixels) and its height at full (art pixels).
const FLAME_WIDTH: PackedInt32Array = [6, 5, 6, 4]
const FLAME_HEIGHT: PackedInt32Array = [11, 13, 12, 14]
## How far the flame leans a frame (world pixels).
const FLAME_LEAN: PackedFloat32Array = [0.0, ART, 0.0, -ART]
## Which of the coals' art pixels are ash (the rest dead coal), in the bowl's mouth and on its top.
const COAL_ASH: PackedByteArray = [0, 1, 0, 0, 1, 1, 0, 1, 0, 0]
const COAL_TOP: PackedByteArray = [0, 0, 1, 0, 0, 1, 1, 0, 0, 1]
## How far a lit lamp's glow reaches (world pixels): an effect, soft.
const GLOW: float = 9.0
## Embers rising off a lit flame, how high (world pixels) and how long (seconds).
const EMBERS: int = 3
const EMBER_RISE: float = 8.0
const EMBER_LIFE: float = 1.1

var stone: PackedColorArray = Palette.shades_of(&"stone")
var fire: PackedColorArray = Palette.shades_of(&"fire")
var spark: PackedColorArray = Palette.shades_of(&"spark")
var oil: PackedColorArray = Palette.shades_of(&"oil")
var outline: Color = Palette.OUTLINE
var white_hot: Color = Palette.WHITE_HOT


## Draws the lamp standing at `at` (its bowl's middle), lit `lit` (0 ... 1), at `time` seconds, its
## number `lamp` (its flicker's own).
func draw(canvas: CanvasItem, at: Vector2, lit: float, time: float, lamp: int) -> void:
	var o: Vector2 = at.snapped(Vector2(ART, ART))
	_draw_stand(canvas, o, lit)
	_draw_bowl(canvas, o, lit)
	if lit > 0.0:
		_draw_flame(canvas, o, lit, time, lamp)


## The post and its foot: stone, lit on its left, its shadow cast down and right, soot up its front
## while it stands cold.
func _draw_stand(canvas: CanvasItem, o: Vector2, lit: float) -> void:
	var foot := Rect2(o + Vector2(-3.0, 4.0), Vector2(6.0, 2.0))
	var post := Rect2(o + Vector2(-1.0, 1.0), Vector2(2.0, 3.0))
	canvas.draw_rect(Rect2(foot.position + Vector2(ART * 2.0, ART * 2.0), foot.size), Color(outline, 0.5))
	canvas.draw_rect(Rect2(post.position + Vector2(ART * 3.0, ART), Vector2(post.size.x, post.size.y)), Color(outline, 0.4))
	canvas.draw_rect(foot.grow(ART), outline)
	canvas.draw_rect(post.grow(ART), outline)
	canvas.draw_rect(foot, stone[1])
	canvas.draw_rect(Rect2(foot.position, Vector2(foot.size.x, ART)), stone[2])
	canvas.draw_rect(Rect2(foot.position + Vector2(0.0, foot.size.y - ART), Vector2(foot.size.x, ART)), stone[0])
	canvas.draw_rect(post, stone[1])
	canvas.draw_rect(Rect2(post.position, Vector2(ART, post.size.y)), stone[2])
	canvas.draw_rect(Rect2(post.position + Vector2(post.size.x - ART, 0.0), Vector2(ART, post.size.y)), stone[0])
	# Soot: dark streaks up the post under the bowl, fading as the lamp is lit (the flame's light on it).
	var soot := Color(oil[0], 0.8 * (1.0 - lit * 0.6))
	canvas.draw_rect(Rect2(post.position + Vector2(ART, 0.0), Vector2(ART, ART * 3.0)), soot)
	canvas.draw_rect(Rect2(post.position + Vector2(ART * 2.0, 0.0), Vector2(ART, ART * 2.0)), soot)


## The iron bowl, its rim, and what is in it: dead coals and ash cold; coals glowing as it lights.
func _draw_bowl(canvas: CanvasItem, o: Vector2, lit: float) -> void:
	var bowl := Rect2(o + Vector2(-3.5, -1.0), Vector2(7.0, 2.5))
	var rim := Rect2(o + Vector2(-4.0, -1.5), Vector2(8.0, 1.0))
	canvas.draw_rect(Rect2(bowl.position + Vector2(ART, bowl.size.y), Vector2(bowl.size.x - ART * 2.0, ART)), outline)
	canvas.draw_rect(bowl.grow(ART), outline)
	canvas.draw_rect(rim.grow(ART), outline)
	canvas.draw_rect(bowl, stone[0])
	canvas.draw_rect(Rect2(bowl.position + Vector2(0.0, bowl.size.y - ART), Vector2(bowl.size.x, ART)), outline.lerp(stone[0], 0.4))
	# The bowl's iron bands, lit from the top-left.
	canvas.draw_rect(Rect2(bowl.position + Vector2(ART, ART), Vector2(ART, bowl.size.y - ART * 2.0)), stone[1])
	canvas.draw_rect(Rect2(bowl.position + Vector2(bowl.size.x * 0.5, ART), Vector2(ART, bowl.size.y - ART * 2.0)), stone[1].lerp(stone[0], 0.5))
	canvas.draw_rect(rim, stone[1])
	canvas.draw_rect(Rect2(rim.position, Vector2(rim.size.x - ART, ART)), stone[2])
	# The coals in the bowl's mouth: dead and ash-grey cold, glowing as it lights; the flame's light
	# on the rim.
	var coals := Rect2(rim.position + Vector2(ART * 2.0, -ART * 2.0), Vector2(rim.size.x - ART * 4.0, ART * 2.0))
	canvas.draw_rect(coals.grow(ART), outline)
	for c in int(coals.size.x / ART):
		var ash: bool = COAL_ASH[c % COAL_ASH.size()] != 0
		var cold: Color = stone[2].lerp(stone[1], 0.5) if ash else oil[0]
		var hot: Color = spark[1] if ash else fire[1]
		var top: Color = stone[1] if COAL_TOP[c % COAL_TOP.size()] != 0 else oil[0]
		var x: float = coals.position.x + float(c) * ART
		canvas.draw_rect(Rect2(Vector2(x, coals.position.y + ART), Vector2(ART, ART)), cold.lerp(hot, _share(lit, 0.0, 0.5)))
		canvas.draw_rect(Rect2(Vector2(x, coals.position.y), Vector2(ART, ART)), top.lerp(fire[0] if c % 2 == 0 else fire[1], _share(lit, 0.1, 0.6)))
	if lit > 0.0:
		canvas.draw_rect(Rect2(rim.position, Vector2(rim.size.x - ART, ART)), Color(spark[2], 0.6 * lit))


## The flame: grown by `lit` from a spark, flickering through its frames; its glow round it, and embers
## rising off it.
func _draw_flame(canvas: CanvasItem, o: Vector2, lit: float, time: float, lamp: int) -> void:
	var frame: int = (int(floorf(time * FLAME_FPS)) + lamp * 2) % FLAME_FRAMES
	var grown: float = _ease(_share(lit, 0.15, 1.0))
	var base: Vector2 = o + Vector2(0.0, -ART * 3.0)
	# The glow (an effect: soft rings, brightest as the spark catches).
	var catch: float = sin(PI * _share(lit, 0.0, 0.3))
	canvas.draw_circle(base + Vector2(0.0, -ART * 5.0), GLOW * (0.3 + 0.7 * grown), Color(fire[2], 0.1 * grown))
	if catch > 0.0:
		# The spark catching: a white-hot point and four rays.
		var spark_at: Vector2 = base - Vector2(0.0, ART * 2.0)
		var ray: float = ART * (1.0 + 3.0 * catch)
		canvas.draw_rect(Rect2(spark_at - Vector2(ART, ART), Vector2(ART, ART) * 2.0), Color(white_hot, catch))
		canvas.draw_rect(Rect2(spark_at - Vector2(ray, ART * 0.5), Vector2(ray * 2.0, ART)), Color(spark[2], catch * 0.8))
		canvas.draw_rect(Rect2(spark_at - Vector2(ART * 0.5, ray), Vector2(ART, ray * 2.0)), Color(spark[2], catch * 0.8))
	if grown <= 0.0:
		return
	var width: int = maxi(1, int(roundf(float(FLAME_WIDTH[frame]) * (0.4 + 0.6 * grown))))
	var height: int = maxi(1, int(roundf(float(FLAME_HEIGHT[frame]) * grown)))
	# Row by row from its foot up: widest a third of the way, tapering to its tip, leaning with the
	# frame; each row an outer fire shade, a body and a core.
	var lean: float = FLAME_LEAN[frame]
	for row in height:
		var t: float = float(row) / float(maxi(height - 1, 1))
		var half: float = float(width) * 0.5 * ART * (1.0 - pow(maxf(t - 0.3, 0.0) / 0.7, 1.4)) * (0.75 + 0.25 * minf(t / 0.3, 1.0))
		half = maxf(snappedf(half, ART), ART * 0.5)
		var y: float = base.y - float(row + 1) * ART
		var x: float = base.x + snappedf(lean * t * 2.0, ART)
		canvas.draw_rect(Rect2(Vector2(x - half - ART, y), Vector2(half * 2.0 + ART * 2.0, ART)), fire[0])
		canvas.draw_rect(Rect2(Vector2(x - half, y), Vector2(half * 2.0, ART)), fire[1])
		if half > ART and t < 0.8:
			canvas.draw_rect(Rect2(Vector2(x - half + ART, y), Vector2(half * 2.0 - ART * 2.0, ART)), fire[2])
		if half > ART * 2.0 and t < 0.45:
			canvas.draw_rect(Rect2(Vector2(x - ART, y), Vector2(ART * 2.0, ART)), spark[2] if t > 0.1 else white_hot)
	for e in EMBERS:
		var age: float = fposmod(time / EMBER_LIFE + float(e) / float(EMBERS) + float(lamp) * 0.37, 1.0)
		var drift: float = sin(age * 6.0 + float(e * 2 + lamp)) * ART * 2.0
		var at: Vector2 = base + Vector2(drift, -float(height) * ART * 0.6 - age * EMBER_RISE * grown)
		canvas.draw_rect(Rect2(at.snapped(Vector2(ART, ART)), Vector2(ART, ART)), Color(spark[2] if e % 2 == 0 else fire[2], (1.0 - age) * grown))


static func _share(t: float, from: float, to: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)


static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)
