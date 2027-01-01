class_name HeartwoodRise
extends Node2D
## The Heartwood a boss leaves as the view draws it (`boss_beaten`; kept staffs KS5, docs/milestones/kept-staffs.md): out
## of where it fell a knot of warm wood rises, hangs over the floor in a soft light while the party looks at it, and goes
## up and out. Its amount is the codex's line (hud/panels/codex_toast.gd).
##
## Smooth (docs/STYLE.md): one clock each, every part eased into the next. A child of Feel, top level, over the bodies;
## view only, on the view's clock.

const VIEW_ONLY: bool = true
const ART: Texture2D = preload("res://art/meta/heartwood@2x.png")
## Over the bodies, as `SendoffFlights`.
const Z: int = 19
## When each part ends (seconds from the boss's fall): its breaking is seen first.
const BREAKS: float = 0.9
const UP: float = 1.7
const HANGS: float = 3.6
const OVER: float = 4.3
## How high it hangs over the floor, how far up it goes as it leaves, and how far and how fast it bobs (px, a second).
const HIGH: float = 34.0
const LEAVES: float = 26.0
const BOB: float = 1.5
const BOB_RATE: float = 0.5
## Its light (an effect, so soft), ring by ring, and the motes as it comes and as it goes.
const GLOW: Color = Color("ffa23c")
const GLOW_RADII: PackedFloat32Array = [26.0, 23.0, 20.0, 17.0, 14.0, 11.0]
const GLOW_ALPHA: float = 0.07
const MOTES: int = 8

## Throws motes (`throw`: at, count, colour; invalid: none). Feel's.
var throw: Callable = Callable()
## Where each was left (world pixels) and its clock, by the same index.
var _at: PackedVector2Array = PackedVector2Array()
var _clock: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	top_level = true
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func leave(at: Vector2) -> void:
	_at.append(at)
	_clock.append(0.0)


## How many show (tests).
func count() -> int:
	return _at.size()


func clear() -> void:
	_at.clear()
	_clock.clear()
	queue_redraw()


func step(delta: float) -> void:
	if _at.is_empty():
		return
	for at in range(_at.size() - 1, -1, -1):
		var was: float = _clock[at]
		_clock[at] = was + maxf(delta, 0.0)
		for moment: float in [BREAKS, HANGS]:
			if was < moment and _clock[at] >= moment and throw.is_valid():
				throw.call(_at[at] - Vector2(0.0, height_at(moment)), MOTES, GLOW)
		if _clock[at] >= OVER:
			_at.remove_at(at)
			_clock.remove_at(at)
	queue_redraw()


## How high it is over the floor `seconds` after the boss fell.
static func height_at(seconds: float) -> float:
	var up: float = smoothstep(BREAKS, UP, seconds) * HIGH
	var gone: float = clampf((seconds - HANGS) / (OVER - HANGS), 0.0, 1.0)
	return up + sin(maxf(seconds - BREAKS, 0.0) * TAU * BOB_RATE) * BOB + gone * gone * LEAVES


## How much of it shows then (0 to 1).
static func strength_at(seconds: float) -> float:
	return smoothstep(BREAKS, BREAKS + 0.4, seconds) * (1.0 - smoothstep(HANGS, OVER, seconds))


func _draw() -> void:
	for at in _at.size():
		var strength: float = strength_at(_clock[at])
		if strength <= 0.0:
			continue
		var place: Vector2 = _at[at] - Vector2(0.0, height_at(_clock[at]))
		for radius in GLOW_RADII:
			draw_circle(place, radius, Color(GLOW, GLOW_ALPHA * strength), true, -1.0, true)
		var size: Vector2 = ArtDetail.size_of(ART) if ART != null else Vector2.ZERO
		draw_texture_rect(ART, Rect2(place - size * 0.5, size), false, Color(1.0, 1.0, 1.0, strength))
