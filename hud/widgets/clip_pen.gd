extends RefCounted
## Draws on another canvas cut to a room of its own (HUD redesign H3): a part drawn on a canvas that
## is not its own control, so no `clip_contents` cuts it, and that must stay inside its room (a staff
## tile's strip, drawn on its panel's live layer while it unrolls). Filled rects and textures only (a
## texture is cut by its source region, so an icon half out shows its half), each at the pen's `alpha`
## (a part cross-fading); it answers `draw_rect` as a CanvasItem does, so `HudArt`'s parts draw through
## it unchanged.
##
##     pen.begin(live_layer, origin, Rect2(0, 0, unrolled, tall))
##     HudArt.tile(pen, box, lit, base)
##
## Display only. Made once by its owner and begun again for each draw; allocates nothing.

## The canvas drawn on (a CanvasItem, or anything with its `draw_rect` and `draw_texture_rect_region`:
## the tests' recorder), where the room's (0, 0) lands on it, and the room (in the room's coordinates).
var _target: Object = null
var _origin: Vector2 = Vector2.ZERO
var _room: Rect2 = Rect2()
## What everything drawn is multiplied by (1: as given).
var _alpha: float = 1.0


## Draw on `target` with the room's coordinates' (0, 0) at `origin`, cut to `room`, at `alpha`.
func begin(target: Object, origin: Vector2, room: Rect2, alpha: float = 1.0) -> void:
	_target = target
	_origin = origin
	_room = room
	_alpha = alpha


## Draw what follows at `alpha` (until the next `begin`): a part of the room fading on its own.
func set_alpha(alpha: float) -> void:
	_alpha = alpha


func alpha() -> float:
	return _alpha


## `rect` (the room's coordinates) filled in `color`, cut to the room. Only filled rects are drawn.
func draw_rect(rect: Rect2, color: Color, filled: bool = true, _width: float = -1.0) -> void:
	assert(filled, "a ClipPen draws filled rects only")
	var cut: Rect2 = rect.intersection(_room)
	if cut.size.x <= 0.0 or cut.size.y <= 0.0:
		return
	_target.draw_rect(Rect2(cut.position + _origin, cut.size), Color(color, color.a * _alpha))


## `texture` drawn over `rect` (the room's coordinates) in `modulate`, cut to the room by its source
## region.
func draw_texture_rect(texture: Texture2D, rect: Rect2, _tile: bool = false, modulate: Color = Color.WHITE) -> void:
	var cut: Rect2 = rect.intersection(_room)
	if cut.size.x <= 0.0 or cut.size.y <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var scale: Vector2 = texture.get_size() / rect.size
	var source := Rect2((cut.position - rect.position) * scale, cut.size * scale)
	_target.draw_texture_rect_region(texture, Rect2(cut.position + _origin, cut.size), source, Color(modulate, modulate.a * _alpha))
