extends Node2D
## The bells (the Bell card, content/spells/carriers/bell/; the owner, 2026-12-24: "for 3 seconds
## nobody and no shot gets in or out", "When hitting the bell, shockwaves comes
## out of it"), drawn by Feel from one typed read of them a frame (`SpellsView.bells`, a `BellView`):
## nothing here is simulated, and the game plays the same without it.
##
## Each bell is, in turn:
## - **its fall**: its shadow growing on the floor and a ring in its spell's colour closing on its rim,
##   the bell coming down out of the dark over it, faster and faster;
## - **its landing**: it squashes on the floor and springs back (its thud is its card's `shown_cue`);
## - **its stand**: drawn whole under the bodies (`FLOOR_Z`) and see-through over them (`AIR_Z`,
##   `VEIL`), so who is shut in is seen, and seen to be in it. Struck, it rocks away from the blow and
##   back, its runes flare, and its cracks show more the more worn it is;
## - **its ring of sound**: crisp rings run out from its rim, as far as they hurt (`BellView.wave`);
## - **its end**: its rim lifts off the floor and it rises and fades.
##
## Its art is `art/vfx/bell/` (tools/bell_art.py): the bell, its runes (tinted: its element's colour,
## else its caster's ramp's) and its cracks, one over the other. Nothing is allocated a frame.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const LobLooksScript := preload("res://gameplay/feel/lob_looks.gd")
const BELL: Texture2D = preload("res://art/vfx/bell/bell@2x.svg")
const RUNES: Texture2D = preload("res://art/vfx/bell/bell_runes@2x.svg")
const CRACKS: Texture2D = preload("res://art/vfx/bell/bell_cracks@2x.svg")

const VIEW_ONLY: bool = true

const FLOOR_Z: int = ProjectilesScript.FLOOR_DRAW_Z
const AIR_Z: int = ProjectilesScript.DRAW_Z - 1
## The sprites' size, the middle of the bell's rim in them and that rim's radius, world pixels
## (tools/bell_art.py: SIZE, CENTRE, RIM), and how far below the middle its rim's front is: what it
## stands, squashes and rocks on.
const SIZE: Vector2 = Vector2(64.0, 80.0)
const CENTRE: Vector2 = Vector2(32.0, 52.0)
const RIM: float = 27.0
const FOOT: float = 20.0
## How much of the bell shows over the bodies once it stands, and the seconds it takes to clear.
const VEIL: float = 0.42
const VEIL_TIME: float = 0.3
## The seconds its runes take to flare and its new cracks to open, struck.
const STRIKE_IN: float = 0.05
## How high it falls from, and the share of its fall it fades in over.
const FALL_FROM: float = 190.0
const FALL_SEEN: float = 0.3
## Its landing's squash: how much, and the seconds it springs back over.
const SQUASH: float = 0.14
const SQUASH_TIME: float = 0.22
## Struck, it rocks: how far (radians), how fast and how soon it is still, and how far it is shoved.
const ROCK: float = 0.13
const ROCK_RATE: float = 21.0
const ROCK_STILL: float = 5.0
const SHOVE: float = 3.0
## How far toward white its runes glow while it is quiet.
const RUNES_LIT: float = 0.3
## Ending, how high it lifts.
const LIFT: float = 30.0
## Its shadow's darkness, and its landing ring's strength and how much wider it starts.
const SHADOW_ALPHA: float = 0.5
const MARK_ALPHA: float = 0.8
const MARK_FROM: float = 1.5
## The rings of sound: how far behind the first each comes, its line's width and its strength.
const RINGS_BACK: PackedFloat32Array = [0.0, 5.0, 9.0]
const RINGS_WIDE: PackedFloat32Array = [2.0, 1.0, 0.5]
## How much wider each bell stacked on it makes them, and how wide at most.
const RINGS_STACK: float = 0.35
const RINGS_MOST: float = 2.0
const RINGS_ALPHA: PackedFloat32Array = [1.0, 0.7, 0.45]
const RING_POINTS: int = 72

## The bells drawn this frame (the view read in `step`; the empty one for none).
var _none: BellView = BellView.new()
var _view: BellView = _none
## The node that draws what is over the bodies.
var _over: Node2D = null
## How many bells the last frame drew: the view is the same object each frame, refilled.
var _drawn: int = 0
## Each bell's colour this frame.
var _colour: PackedColorArray = PackedColorArray()


func _init() -> void:
	name = "BellLooks"
	z_index = FLOOR_Z
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_index = AIR_Z
	_over.z_as_relative = false
	_over.draw.connect(_draw_over)
	add_child(_over)


## Draws the bells of `view` this frame, in the ramp `ramp_of` gives a bell's caster.
func step(view: BellView, ramp_of: Callable) -> void:
	_view = view if view != null else _none
	if _view.bells == 0 and _drawn == 0:
		return
	_drawn = _view.bells
	if _colour.size() < _view.bells:
		_colour.resize(_view.bells)
	for r in _view.bells:
		_colour[r] = LobLooksScript.colour_of(_view.core[r], int(ramp_of.call(_view.caster[r])))
	queue_redraw()
	_over.queue_redraw()


## How high bell `r` of `view` is drawn over its spot: falling, or lifting off.
static func height_of(view: BellView, r: int) -> float:
	if view.fallen[r] < 1.0:
		return FALL_FROM * (1.0 - view.fallen[r] * view.fallen[r])
	return LIFT * view.over[r] * view.over[r]


## How much of bell `r` of `view` shows, 0 to 1: it fades in as it falls and out as it lifts off.
static func shown_of(view: BellView, r: int) -> float:
	return clampf(view.fallen[r] / FALL_SEEN, 0.0, 1.0) * (1.0 - smoothstep(0.35, 1.0, view.over[r]))


## How much of it shows over the bodies: all in the air, `VEIL` once it stands.
static func veil_of(view: BellView, r: int) -> float:
	return shown_of(view, r) * lerpf(1.0, VEIL, smoothstep(0.0, VEIL_TIME, view.age[r]))


## How far bell `r` of `view` leans (radians): away from what struck it, then back and forth.
static func lean_of(view: BellView, r: int) -> float:
	if view.struck[r] < 0.0:
		return 0.0
	var side: float = view.way[r].x if absf(view.way[r].x) > 0.25 else 0.25 * (-1.0 if view.way[r].x < 0.0 else 1.0)
	return side * ROCK * sin(view.struck[r] * ROCK_RATE) * exp(-view.struck[r] * ROCK_STILL)


## How much its cracks show, 0 to 1: the more the more worn, opening as it is struck.
static func cracks_of(view: BellView, r: int) -> float:
	var opened: float = clampf(view.struck[r] / STRIKE_IN, 0.0, 1.0)
	return lerpf(sqrt(view.worn_was[r]), sqrt(view.worn[r]), opened)


## How far toward white its runes glow: up as it is struck, then back.
static func flare_of(view: BellView, r: int) -> float:
	if view.struck[r] < 0.0:
		return RUNES_LIT
	return maxf(RUNES_LIT, clampf(view.struck[r] / STRIKE_IN, 0.0, 1.0) * exp(-view.struck[r] * 7.0))


## The floor's part: each bell's shadow, the ring closing on its rim as it falls, and the bell itself
## under the bodies once it stands.
func _draw() -> void:
	for r in _view.bells:
		var at: Vector2 = _view.at[r]
		var fallen: float = _view.fallen[r]
		var radius: float = _view.radius[r]
		var gone: float = 1.0 - _view.over[r]
		draw_circle(at, radius * lerpf(0.35, 1.0, fallen * fallen), Color(Palette.OUTLINE, SHADOW_ALPHA * fallen * gone), true, -1.0, false)
		if fallen < 1.0:
			var tint: Color = _colour[r]
			draw_arc(at, radius * lerpf(MARK_FROM, 1.0, fallen), 0.0, TAU, RING_POINTS, Color(tint, MARK_ALPHA * smoothstep(0.0, 0.3, fallen) * (1.0 - smoothstep(0.85, 1.0, fallen))), 1.0, false)
		else:
			_bell(self, r, shown_of(_view, r))


## What is over the bodies: each bell in the air or as a veil, and its rings of sound.
func _draw_over() -> void:
	for r in _view.bells:
		_bell(_over, r, veil_of(_view, r))
		if _view.wave[r] > 0.0:
			_rings(r)


## Bell `r` on `item`, `alpha` of it: its iron, its cracks and its runes.
func _bell(item: Node2D, r: int, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var grown: float = _view.radius[r] / RIM
	var foot := Vector2(0.0, FOOT * grown)
	var struck: float = _view.struck[r]
	var shove: float = SHOVE * sin(minf(struck * 14.0, PI)) if struck >= 0.0 else 0.0
	var spring: float = SQUASH * (1.0 - clampf(_view.age[r] / SQUASH_TIME, 0.0, 1.0)) if _view.fallen[r] >= 1.0 else 0.0
	# The squash comes on with the blow, not before it: in within two frames, then out.
	spring *= smoothstep(0.0, 0.034, _view.age[r])
	var place: Vector2 = _view.at[r] + foot + _view.way[r] * shove - Vector2(0.0, height_of(_view, r))
	item.draw_set_transform((place * 2.0).round() * 0.5, lean_of(_view, r), Vector2(1.0 + spring * 0.6, 1.0 - spring) * grown)
	var box := Rect2(-CENTRE - Vector2(0.0, FOOT), SIZE)
	item.draw_texture_rect(BELL, box, false, Color(1.0, 1.0, 1.0, alpha))
	var cracks: float = cracks_of(_view, r)
	if cracks > 0.0:
		item.draw_texture_rect(CRACKS, box, false, Color(1.0, 1.0, 1.0, alpha * cracks))
	item.draw_texture_rect(RUNES, box, false, Color(_colour[r].lerp(Palette.WHITE_HOT, flare_of(_view, r)), alpha))
	item.draw_set_transform(Vector2.ZERO)


## Bell `r`'s rings of sound: the first as far out as it hurts, two fainter close behind it.
func _rings(r: int) -> void:
	var fade: float = 1.0 - _view.wave_share[r] * _view.wave_share[r]
	var more: float = minf(1.0 + RINGS_STACK * float(_view.stack[r] - 1), RINGS_MOST)
	for n in RINGS_BACK.size():
		var wide: float = _view.wave[r] - RINGS_BACK[n]
		if wide < _view.radius[r]:
			return
		var tint: Color = _colour[r].lerp(Palette.WHITE_HOT, 0.6 * (1.0 - _view.wave_share[r])) if n == 0 else _colour[r]
		_over.draw_arc(_view.at[r], wide, 0.0, TAU, RING_POINTS, Color(tint, fade * RINGS_ALPHA[n]), RINGS_WIDE[n] * more, false)


## How many bells it drew this frame (tests).
func drawn() -> int:
	return _drawn
