extends RefCounted
## The glimmers a body comes apart into as it vanishes, and is while it is gone: each leaves the place in the
## body it was as the dissolve's edge passes it (`body_dissolve.gd`), drifts in a small swarm round where
## the body is, the lighter ones trailing after it as it is steered, and is home again as the body comes
## together. As the time runs out the swarm draws in, so all see where and when it comes back; a soft light
## lies on the floor there meanwhile. Each leaves the body in the body's own colour and turns to that of its
## spells in the swarm, which tells a foe's from a friend's: a wizard's are both its player's.
##
## Where each is follows from how far gone the body is and the clock alone, but for its trailing.
## `fade_look.gd` keeps one a body and draws them. View only.

const BodyDissolveScript := preload("res://gameplay/feel/body_dissolve.gd")
const GLOW: GradientTexture2D = preload("res://gameplay/feel/wind_glow.tres")

## How many: a wizard's, and the most of a big body's (one more every so many pixels of its height).
const LEAST: int = 26
const MOST: int = 48
const PIXELS_EACH: float = 3.0
## How fast each comes after the body (shares a second): the slowest and the fastest.
const TRAILS: float = 9.0
const LEADS: float = 30.0
## A step longer than this (px) is a jump, not a way gone.
const JUMP: float = 48.0
## The share of the way gone each takes from its place in the body into the swarm.
const LOOSENS: float = 0.28
## The swarm's reach (px) and how much a body's width adds, how flat it is, and how close it is drawn in
## at the end, from this share of its time on.
const REACH: float = 9.0
const REACH_WIDE: float = 0.35
const FLAT: float = 0.75
const DRAWN_IN: float = 0.45
const DRAWS_IN_FROM: float = 0.45
## Seconds the swarm of one that died takes to go out, and how much wider it is by then.
const GOES_OUT: float = 0.45
const SCATTERS: float = 1.5
const DARK: Color = Color("14121f")

var feet: Vector2 = Vector2.ZERO
## The colour of the swarm, and of the body they leave.
var tint: Color = Color.WHITE
var body_tint: Color = Color.WHITE
var clock: float = 0.0
## How far gone its body is, how far through its time away, and the seconds since it died (below 0: it lives).
var gone: float = 0.0
var through: float = 0.0
var dead_for: float = -1.0
var _tall: float = 0.0
var _wide: float = 0.0
## Each one's middle: where it takes the body to be.
var _after: PackedVector2Array = PackedVector2Array()


## A swarm for a body standing at `at`, `wide` pixels to a side and `tall` high.
func _init(at: Vector2, wide: float, tall: float) -> void:
	feet = at
	_wide = wide
	_tall = tall
	_after.resize(clampi(LEAST + int((tall - 32.0) / PIXELS_EACH), LEAST, MOST))
	_after.fill(at)


## A number of glimmer `at`'s own, 0 to 1 (its `which`-th).
static func own(at: int, which: int) -> float:
	return fposmod((float(at) + 0.5) * (0.6180339887 + 0.1387 * float(which)) + 0.317 * float(which), 1.0)


## On by `delta` seconds, its body at `to`.
func step(to: Vector2, delta: float) -> void:
	clock += delta
	if dead_for >= 0.0:
		dead_for += delta
	if to.distance_to(feet) > JUMP:
		_after.fill(to)
	feet = to
	for at in _after.size():
		_after[at] = _after[at].lerp(to, 1.0 - exp(-delta * lerpf(TRAILS, LEADS, own(at, 3))))


func count() -> int:
	return _after.size()


## True once the swarm of a dead body is out.
func is_out() -> bool:
	return dead_for >= GOES_OUT


## How much is left of the swarm: whole but after its body's death.
func left() -> float:
	return 1.0 - smoothstep(0.0, 1.0, dead_for / GOES_OUT) if dead_for >= 0.0 else 1.0


## How far glimmer `at` is from its place in the body (0) into the swarm (1).
func loose(at: int) -> float:
	var from: float = BodyDissolveScript.freed_at(own(at, 1)) - 0.1
	return smoothstep(from, from + LOOSENS, gone)


## How far the swarm reaches now.
func reach() -> float:
	var drawn_in: float = 1.0 - DRAWN_IN * smoothstep(DRAWS_IN_FROM, 1.0, through)
	return (REACH + _wide * REACH_WIDE) * drawn_in * (1.0 + SCATTERS * (1.0 - left()))


## Where glimmer `at` is now, in the world.
func place(at: int) -> Vector2:
	var out: float = loose(at)
	var home: Vector2 = feet + Vector2((own(at, 2) - 0.5) * 2.0 * _wide, -own(at, 1) * _tall)
	var turn: float = TAU * own(at, 4) + clock * lerpf(1.4, 3.6, own(at, 5)) * (1.0 if at % 2 == 0 else -1.0)
	var far: float = reach() * (0.25 + 0.75 * sqrt(own(at, 0)))
	var drift := Vector2(cos(turn) * far, sin(turn) * far * FLAT + sin(clock * 2.3 + float(at)) * 1.5)
	# On its way it rises, as light let go does.
	var rise := Vector2(sin(clock * 3.0 + float(at)) * 2.0, -9.0) * sin(PI * out)
	return home.lerp(_after[at] + Vector2(0.0, -minf(_tall * 0.4, 40.0)) + drift, out) + rise


## Draw it on `item`: the light on the floor, then the glimmers, each with a dark rim, the big ones white
## in their middle.
func draw(item: CanvasItem) -> void:
	var there: float = smoothstep(0.0, 1.0, gone) * left()
	var wide: float = (reach() + 8.0) * 1.5
	item.draw_texture_rect(GLOW, Rect2(feet - Vector2(wide, wide * 0.45), Vector2(wide * 2.0, wide * 0.9)), false, Color(tint, 0.5 * there))
	item.draw_texture_rect(GLOW, Rect2(feet + Vector2(-wide, -minf(_tall * 0.4, 40.0) - wide), Vector2(wide, wide) * 2.0), false, Color(tint, 0.28 * there))
	for pass_at in 2:
		for at in _after.size():
			var seen: float = smoothstep(0.0, 0.2, loose(at)) * left()
			if seen <= 0.0:
				continue
			var half: float = 0.5 + 0.5 * float(at % 3)
			var here: Vector2 = place(at)
			var twinkle: float = 0.8 + 0.2 * sin(clock * lerpf(5.0, 9.0, own(at, 6)) + float(at))
			if pass_at == 0:
				item.draw_rect(_square(here, half + 0.5), Color(DARK, 0.6 * seen))
				continue
			item.draw_rect(_square(here, half), Color(body_tint.lerp(tint, loose(at)), seen * twinkle))
			if at % 3 == 2:
				item.draw_rect(_square(here, half - 0.5), Color(1.0, 1.0, 1.0, seen * twinkle))


static func _square(middle: Vector2, half: float) -> Rect2:
	return Rect2(middle - Vector2(half, half), Vector2(half, half) * 2.0)
