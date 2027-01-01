extends RefCounted
## The draw of a card as a player sees it (docs/milestones/staffsmith.md): the icons of cards that could come up run past
## and settle on the one that did. It spins from the press until the card is known, then slows to it and stops there
## exactly. A look only: which card it is was decided before. Steps by the seconds it is given.

## Cards past a second while it spins, the least it spins, and how many more run past as it slows.
const SPEED: float = 20.0
const LEAST: float = 0.35
const SLOWING: int = 6

var _icons: Array[Texture2D] = []
## The one that stood there before (null: none), and the one drawn.
var _first: Texture2D = null
var _last: Texture2D = null
## Where it is, in cards; where it stops (below 0: the card is not known yet) and from where it slows.
var _at: float = 0.0
var _end: float = -1.0
var _from: float = 0.0
var _seconds: float = 0.0


## Starts with `first`, then through `icons` in any order.
static func through(icons: Array[Texture2D], first: Texture2D = null) -> RefCounted:
	var made: RefCounted = new()
	made.set(&"_icons", icons)
	made.set(&"_first", first)
	return made


## The card is known: it slows to `icon`.
func settle_on(icon: Texture2D) -> void:
	_last = icon


func step(delta: float) -> void:
	_seconds += delta
	if _end >= 0.0:
		# The same speed as it had, then ever less: 1 - (1 - x)^3 starts at three times its mean.
		var share: float = minf((_seconds - LEAST) * SPEED / (3.0 * (_end - _from)), 1.0)
		_at = lerpf(_from, _end, 1.0 - pow(1.0 - share, 3.0)) if share < 1.0 else _end
		return
	_at += delta * SPEED
	if _last != null and _seconds >= LEAST:
		_from = _at
		_end = floorf(_at) + SLOWING
		_seconds = LEAST


func is_over() -> bool:
	return _end >= 0.0 and _at >= _end


## Draws it on `target` in the square `cell`: the card now and the next, each cut at the cell's edges.
func draw(target: CanvasItem, cell: Rect2) -> void:
	var first: int = floori(_at)
	var gone: float = (_at - first) * cell.size.y
	_draw_part(target, _icon_at(first), Rect2(cell.position, Vector2(cell.size.x, cell.size.y - gone)), Rect2(0.0, gone, cell.size.x, cell.size.y - gone), cell.size)
	if gone > 0.0:
		_draw_part(target, _icon_at(first + 1), Rect2(cell.position + Vector2(0.0, cell.size.y - gone), Vector2(cell.size.x, gone)), Rect2(0.0, 0.0, cell.size.x, gone), cell.size)


## The icon of card `n` of the way: the last is the one drawn.
func _icon_at(n: int) -> Texture2D:
	if _end >= 0.0 and n >= int(_end):
		return _last
	if n == 0:
		return _first
	return _icons[n % _icons.size()] if not _icons.is_empty() else null


static func _draw_part(target: CanvasItem, icon: Texture2D, to: Rect2, part: Rect2, side: Vector2) -> void:
	if icon != null:
		var scale: Vector2 = icon.get_size() / side
		target.draw_texture_rect_region(icon, to, Rect2(part.position * scale, part.size * scale))
