extends Node2D
## The rings of Pulses made of smoke (a void ring of a staff that `throws_clods`): over the motes every ring has
## (`pulse_rings.gd`), a wheel of balls of black smoke on its edge, each with a violet rim and an ember, so it reads as a
## thing that hits on a dark floor and in the dark. A ball goes out as far as its part of the ring does: it shrinks away
## where a wall or a body stopped that. Drawn by Feel from one typed read of the live rings a frame
## (`SpellsView.pulses`); it keeps nothing and allocates nothing.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const VIEW_ONLY: bool = true
const BALL: Texture2D = preload("res://art/smoke/ball@2x.png")
const FRAMES: int = 8
const FPS: float = 11.0
## The look bits of a smoke ring: a clod's, and void's.
const SMOKE: int = ProjectilesScript.LOOK_CLOD | (1 << (ProjectilesScript.LOOK_PULL - 1))
## The balls of a ring; how big one is as it sets out (a share), whole at this radius (px); how fast the wheel turns
## (radians a second); and how far past where it was stopped a ball is gone (px).
const BALLS: int = 14
const SMALL: float = 0.45
const WHOLE_AT: float = 34.0
const TURNS: float = 0.9
const GONE: float = 12.0

var _view: PulseView = null
var _clock: float = 0.0
var _drew: bool = false


func _init() -> void:
	name = "SmokeRings"
	top_level = true
	z_index = ProjectilesScript.DRAW_Z - 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func step(view: PulseView, delta: float) -> void:
	_clock += delta
	_view = view
	var some: bool = false
	for r in view.rings if view != null else 0:
		some = some or is_smoke(view.look[r])
	if some or _drew:
		queue_redraw()
	_drew = some


static func is_smoke(look: int) -> bool:
	return look & SMOKE == SMOKE and ProjectilesScript.is_clod(look)


## How big ball `n` of ring `r` is now (a share; 0: it is gone).
static func size_of(view: PulseView, r: int, way: Vector2) -> float:
	var past: float = maxf(view.radius[r] - view.stop_toward(r, way), 0.0)
	return lerpf(SMALL, 1.0, clampf(view.radius[r] / WHOLE_AT, 0.0, 1.0)) * (1.0 - clampf(past / GONE, 0.0, 1.0))


func _draw() -> void:
	if _view == null:
		return
	var frame: Vector2 = Vector2(BALL.get_width() / float(FRAMES), BALL.get_height())
	for r in _view.rings:
		if not is_smoke(_view.look[r]):
			continue
		for n in BALLS:
			var way: Vector2 = Vector2.from_angle(float(n) / BALLS * TAU + _clock * TURNS)
			var share: float = size_of(_view, r, way)
			if share <= 0.0:
				continue
			var out: float = minf(_view.radius[r], _view.stop_toward(r, way))
			var size: Vector2 = frame * share / float(ArtDetail.DETAIL)
			var at: Vector2 = _view.centre[r] + way * out
			draw_texture_rect_region(BALL, Rect2(at - size * 0.5, size), Rect2(Vector2(frame.x * posmod(int(_clock * FPS) + n * 3, FRAMES), 0.0), frame))
