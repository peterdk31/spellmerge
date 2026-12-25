extends Node2D
## The piles of Runedust on the floor (meta progression MP5b, docs/milestones/meta-progression.md,
## "Where it comes from"): each pile the Rewards area says lies somewhere (`dust_pile_changed`) is
## drawn there, on the floor under the bodies: a glittering heap of old runes' dust
## (`art/meta/dust_pile@2x.svg`, 2x detail, drawn at half size: 30 × 24 pixels, MP5d's 1.5 times the
## first heap's, so it is easy to spot on the dark crypt floor), its glints twinkling in turn, a soft
## glow of Ice light breathing round it and on the floor under it, and motes of Runedust rising off it
## (`MOTES` a pile, for at most `MOST_MOTE_PILES` piles: a fixed few, drawn as single pixels, never a
## particle system). It comes in by growing from its foot, eased (`COME_SECONDS`), and goes as it is
## taken by rising, shrinking and fading into a puff of its own sparks (`GO_SECONDS`), so a pile never
## pops in or out (docs/STYLE.md, "Smooth": continuous scaling and fades in what moves, blur and glow
## for effects only; the art stays crisp).
##
## A child of Feel, in world space. View only, on real time: never state, nothing in the game reads
## it. It allocates only as piles come and go.

const EventsScript := preload("res://core/events/events.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const ART: Texture2D = preload("res://art/meta/dust_pile@2x.svg")

## Under the bodies, as the items on the ground.
const Z: int = 0
## Its art's detail: art pixels a world pixel.
const DETAIL: float = 2.0
## Where its art's foot is, in art pixels from its top-left (the middle of the heap's base).
const FOOT: Vector2 = Vector2(29.0, 44.0)
## How long it takes to grow in whole, and to go, in seconds.
const COME_SECONDS: float = 0.3
const GO_SECONDS: float = 0.35
## How high it rises as it goes, in pixels.
const GO_RISE: float = 6.0
## Its glints (art pixels on the heap, as drawn) and how fast they twinkle in turn.
const GLINTS: PackedVector2Array = [Vector2(26, 13), Vector2(32, 13), Vector2(16, 21), Vector2(35, 28), Vector2(9, 31), Vector2(25, 36), Vector2(47, 33), Vector2(39, 35)]
const TWINKLE_RATE: float = 1.6
const GLINT: Color = Color("f4f1ea")
const SPARK: Color = Color("c4f6f2")
const SHADOW: Color = Color(0.05, 0.04, 0.08, 0.35)
## Its glow (an effect, so soft: docs/STYLE.md, "Smooth"), breathing slowly: rings of Ice light on the
## floor, flattened, and a fainter halo round the heap itself, centred `HALO_UP` pixels over its foot.
const GLOW: Color = Color(0.31, 0.84, 0.86, 0.2)
const GLOW_RADII: PackedFloat32Array = [24.0, 18.0, 12.0, 7.0]
const GLOW_FLAT: float = 0.45
const GLOW_RATE: float = 0.7
const HALO: Color = Color(0.31, 0.84, 0.86, 0.07)
const HALO_RADII: PackedFloat32Array = [20.0, 14.0, 9.0]
const HALO_UP: float = 9.0
## Its motes: how many rise off a pile at once, how long one takes to rise and fade (seconds), how high
## it rises and how far it sways (pixels), and how many piles draw theirs at most (the
## first in the order they came: piles are few, a boss's or a lair's; the rest are drawn without).
const MOTES: int = 6
const MOTE_SECONDS: float = 1.6
const MOTE_RISE: float = 18.0
const MOTE_SWAY: float = 1.5
const MOST_MOTE_PILES: int = 8
## Where motes start, across the heap's width (pixels from its foot's middle) and up from its foot.
const MOTE_SPREAD: float = 11.0
const MOTE_START_UP: float = 4.0

## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: drawn
## everywhere).
var unseen: UnseenMaskScript = null
## By pile number: [where, how far it has come in (0 to 1), whether it goes].
var _piles: Dictionary = {}
var _clock: float = 0.0
## The piles gone this frame (reused: no allocation a frame).
var _gone: Array[int] = []


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.dust_pile_changed, _on_dust_pile_changed)


## How many piles it draws, going ones too (for tests).
func count() -> int:
	return _piles.size()


## How many piles it draws that still lie there (for tests).
func lying() -> int:
	var found: int = 0
	for pile: int in _piles:
		if not bool((_piles[pile] as Array)[2]):
			found += 1
	return found


func _on_dust_pile_changed(pile: int, at: Vector2, _amount: int, there: bool) -> void:
	if there:
		if _piles.has(pile) and not bool((_piles[pile] as Array)[2]):
			# Said again (a restore): it keeps how far it has come in, never growing in anew.
			(_piles[pile] as Array)[0] = at
		else:
			_piles[pile] = [at, 0.0, false]
	elif _piles.has(pile):
		# Going: from how far it had come.
		(_piles[pile] as Array)[2] = true
	queue_redraw()


func _process(delta: float) -> void:
	if _piles.is_empty():
		return
	_clock += delta
	_gone.clear()
	for pile: int in _piles:
		var row: Array = _piles[pile]
		if bool(row[2]):
			row[1] = float(row[1]) - delta / GO_SECONDS
			if float(row[1]) <= 0.0:
				_gone.append(pile)
		else:
			row[1] = minf(float(row[1]) + delta / COME_SECONDS, 1.0)
	for pile: int in _gone:
		_piles.erase(pile)
	queue_redraw()


func _draw() -> void:
	var size: Vector2 = ART.get_size()
	var drawn_motes: int = 0
	for pile: int in _piles:
		var row: Array = _piles[pile]
		var at: Vector2 = row[0] as Vector2
		if unseen != null and unseen.hides(at.round()):
			continue
		var come: float = float(row[1])
		var going: bool = bool(row[2])
		# Coming: grown from its foot, eased out with a touch of overshoot; going: shrinking as it rises.
		var grow: float = _ease_back(come) if not going else come
		var rise: float = (1.0 - come) * GO_RISE if going else 0.0
		var alpha: float = come if going else 1.0
		var scale_now: float = grow / DETAIL
		var breath: float = 0.75 + 0.25 * sin((_clock * GLOW_RATE + float(pile) * 0.31) * TAU)
		draw_set_transform(at + Vector2(0.0, -1.0), 0.0, Vector2(grow, grow * GLOW_FLAT))
		for radius: float in GLOW_RADII:
			draw_circle(Vector2.ZERO, radius, Color(GLOW, GLOW.a * alpha * breath))
		draw_set_transform(Vector2.ZERO)
		for radius: float in HALO_RADII:
			draw_circle(at + Vector2(0.0, -HALO_UP * grow), radius * grow, Color(HALO, HALO.a * alpha * breath))
		draw_rect(Rect2(at + Vector2(-12.0, -0.5) * grow, Vector2(24.0, 1.5) * grow), Color(SHADOW, SHADOW.a * alpha))
		var foot: Vector2 = at + Vector2(0.0, -rise)
		draw_set_transform(foot, 0.0, Vector2(scale_now, scale_now))
		draw_texture_rect(ART, Rect2(-FOOT, size), false, Color(1.0, 1.0, 1.0, alpha))
		# Its glints twinkle in turn (one art pixel each, over the art).
		for i in GLINTS.size():
			var phase: float = fmod(_clock * TWINKLE_RATE + float(i) * 0.37 + float(pile) * 0.53, 1.0)
			if phase < 0.18:
				draw_rect(Rect2(GLINTS[i] - FOOT, Vector2.ONE), Color(GLINT, alpha * (1.0 - phase / 0.18)))
		draw_set_transform(Vector2.ZERO)
		if drawn_motes < MOST_MOTE_PILES:
			drawn_motes += 1
			_draw_motes(foot, pile, alpha * minf(grow, 1.0))
		if going:
			# A puff of its sparks rising off it.
			var spread: float = (1.0 - come) * 7.0
			for i in 5:
				var side: float = float(i - 2)
				draw_rect(Rect2(foot + Vector2(side * spread * 0.6, -4.0 - spread * (1.0 + absf(side) * 0.2)), Vector2(1.0, 1.0)), Color(SPARK, alpha))


## The motes rising off the pile `pile` whose foot is at `foot`, at `alpha`: each its own phase of one
## rise (`MOTE_SECONDS`), from its own spot over the heap, swaying a little, fading in and out, Spark
## at its start and Ice as it thins; one pixel each, at whole pixels.
func _draw_motes(foot: Vector2, pile: int, alpha: float) -> void:
	for i in MOTES:
		var own: float = float(i) * 0.618 + float(pile) * 0.271
		var phase: float = fmod(_clock / MOTE_SECONDS + own, 1.0)
		var across: float = (fmod(own * 7.13, 1.0) * 2.0 - 1.0) * MOTE_SPREAD
		var sway: float = sin((phase * 2.0 + own) * TAU) * MOTE_SWAY
		var spot: Vector2 = foot + Vector2(across * (1.0 - phase * 0.5) + sway, -MOTE_START_UP - phase * MOTE_RISE)
		# In over its first fifth, out over the rest.
		var fade: float = minf(phase * 5.0, 1.0) * (1.0 - phase)
		draw_rect(Rect2(spot.round(), Vector2.ONE), Color(SPARK if phase < 0.4 else GLOW, alpha * fade))


## Eased out with a slight overshoot (0 to 1, past 1 a moment, ending at 1).
static func _ease_back(t: float) -> float:
	var c: float = 1.4
	var u: float = t - 1.0
	return 1.0 + (c + 1.0) * u * u * u + c * u * u
