extends Node2D
## The stagger meters in the world (the owner's decision of 2026-12-07, gameplay/combat/README.md,
## "Stagger"): a small bar under each body whose meter fills, and the daze over a dazed body's head.
##
## - **The bar:** under the feet of every body whose meter is not told on the bus (a wizard's shows in
##   its corner panel, a boss's under its bar at the top: the HUD's), while its meter has anything in
##   it: a 1 px outline round a Stone trough, the meter in Gold, and for a body that dazes a notch where
##   its next wind-up breaks. It fades in as the meter starts to fill and out once it has drained, its
##   fill easing to the meter's (docs/STYLE.md, "Smooth": nothing changes in one jump).
## - **The daze:** over the head of every dazed body (a boss's too), sparks circling while it lasts,
##   fading in as it begins and out as it ends.
##
## It reads Combat's view (`CombatView.staggered`, `stagger_row`, `node_of_row`) and each body's view
## row (`Actor.seen`), once a frame; it keeps nothing the simulation reads. A child of Feel, top level
## (world space). View only; allocates nothing after it is made.

const ActorsScript := preload("res://core/actors/actors.gd")

## Over the bodies, under the damage numbers.
const Z: int = 21
## The bar's top edge below the feet, and its inner size.
const BELOW: float = 5.0
const BAR_WIDTH: float = 16.0
const BAR_HEIGHT: float = 1.0
## The daze's sparks: how many, how far round the head (an ellipse, times the body's size), how far
## over its top (`BodyView.top`: over a staff's eyes; or, with none, over the feet of a 32 px body, times its size), and turns
## a second. A spark is a plus `SPARK` pixels across times the body's size (whole, at most 3 times),
## outlined, so it reads on any body.
const SPARKS: int = 4
const DAZE_WIDE: float = 10.0
const DAZE_TALL: float = 3.5
const DAZE_OVER: float = 5.0
const DAZE_TOP: float = -34.0
const DAZE_TURNS: float = 0.8
const SPARK: float = 3.0
## How fast a bar fades and its fill follows (a share of the way a second, eased: never a jump).
const FADE_RATE: float = 8.0
const FILL_RATE: float = 14.0
const OUTLINE_COLOR: Color = Color("14121f")
const TROUGH_COLOR: Color = Color("2b2840")
const METER_COLOR: Color = Color("f2c230")
const NOTCH_COLOR: Color = Color("f4f1ea")
const DAZE_COLOR: Color = Color("f2c230")

## The Combat whose view it reads (Feel's `combat`).
var combat: Node = null

## Rows shown (a fading bar or daze), and each row's drawn numbers: its bar's alpha, fill and notch,
## its daze's alpha and turn, where its feet and head are, and whether it draws a bar (not told).
var count: int = 0
var _rows: PackedInt32Array = PackedInt32Array()
var _shown_at: PackedInt32Array = PackedInt32Array()
var _alpha: PackedFloat32Array = PackedFloat32Array()
var _fill: PackedFloat32Array = PackedFloat32Array()
var _notch: PackedFloat32Array = PackedFloat32Array()
var _daze: PackedFloat32Array = PackedFloat32Array()
var _turn: PackedFloat32Array = PackedFloat32Array()
var _feet: PackedVector2Array = PackedVector2Array()
var _head: PackedFloat32Array = PackedFloat32Array()
var _size: PackedFloat32Array = PackedFloat32Array()
var _bar: PackedByteArray = PackedByteArray()
## How much of its body shows (`BodyView.fade_shown`): what is drawn of the row fades with it.
var _shows: PackedFloat32Array = PackedFloat32Array()
## Scratch: the rows Combat's view names this frame, and which of them were seen.
var _found: PackedInt32Array = PackedInt32Array()
var _seen: PackedByteArray = PackedByteArray()


func _init() -> void:
	var rows: int = ActorsScript.ACTORS
	_rows.resize(rows)
	_shown_at.resize(rows)
	_shown_at.fill(-1)
	_alpha.resize(rows)
	_fill.resize(rows)
	_notch.resize(rows)
	_daze.resize(rows)
	_turn.resize(rows)
	_feet.resize(rows)
	_head.resize(rows)
	_size.resize(rows)
	_bar.resize(rows)
	_shows.resize(rows)
	_found.resize(rows)
	_seen.resize(rows)


func _ready() -> void:
	top_level = true
	z_index = Z


## Once a frame, `delta` real seconds on: the meters Combat's view shows now, each bar and daze eased
## toward them; one whose meter emptied and daze ended fades out, then goes.
func step(delta: float) -> void:
	var view: CombatView = combat.get(&"view") as CombatView if combat != null else null
	var found: int = view.staggered(_found, true) if view != null else 0
	if found == 0 and count == 0:
		# Nothing shown: `_drop` of the last one had it drawn away.
		return
	var fade: float = minf(delta * FADE_RATE, 1.0)
	var follow: float = minf(delta * FILL_RATE, 1.0)
	for i in found:
		var row: int = _found[i]
		_seen[row] = 1
		if _shown_at[row] < 0:
			_shown_at[row] = count
			_rows[count] = row
			count += 1
			_alpha[row] = 0.0
			_daze[row] = 0.0
			_turn[row] = 0.0
			_fill[row] = 0.0
			_notch[row] = 1.0
	var i: int = 0
	while i < count:
		var row: int = _rows[i]
		var meter: Vector4 = view.stagger_row(row) if view != null and _seen[row] != 0 else Vector4(0.0, 1.0, 0.0, 0.0)
		var told: bool = view != null and view.stagger_told(row)
		_seen[row] = 0
		var node: Node2D = view.node_of_row(row) if view != null else null
		if node == null or not node.is_inside_tree():
			_drop(i)
			continue
		var body: Actor = node as Actor
		var size: float = body.seen.size if body != null else 1.0
		_bar[row] = 0 if told else 1
		_feet[row] = BodyView.drawn_of(node)
		var top: float = body.seen.top() if body != null else -INF
		_head[row] = -(top + DAZE_OVER) if is_finite(top) else DAZE_TOP * size
		_size[row] = size
		_shows[row] = body.seen.fade_shown() if body != null else 1.0
		var showing: bool = meter.x > 0.0
		_alpha[row] = lerpf(_alpha[row], 1.0 if showing else 0.0, fade)
		_fill[row] = lerpf(_fill[row], meter.x, follow)
		_notch[row] = lerpf(_notch[row], meter.y, follow) if meter.w > 0.0 else 1.0
		_daze[row] = lerpf(_daze[row], 1.0 if meter.z > 0.0 else 0.0, fade)
		_turn[row] = fposmod(_turn[row] + delta * DAZE_TURNS, 1.0)
		if not showing and meter.z <= 0.0 and _alpha[row] < 0.02 and _daze[row] < 0.02:
			_drop(i)
			continue
		i += 1
	queue_redraw()


## The rows shown, for tests: row `at`'s actor row, and its bar's and daze's alpha.
func row_of(at: int) -> int:
	return _rows[at]


func bar_alpha_of(row: int) -> float:
	return _alpha[row] if _shown_at[row] >= 0 and _bar[row] != 0 else 0.0


func daze_alpha_of(row: int) -> float:
	return _daze[row] if _shown_at[row] >= 0 else 0.0


## The height the daze goes round at over the feet of the body in `row` (y, up is negative; 0 with none).
func daze_height_of(row: int) -> float:
	return _head[row] if _shown_at[row] >= 0 else 0.0


func fill_of(row: int) -> float:
	return _fill[row] if _shown_at[row] >= 0 else 0.0


## Nothing shown (a new world).
func clear() -> void:
	while count > 0:
		_drop(count - 1)
	queue_redraw()


func _drop(i: int) -> void:
	var row: int = _rows[i]
	_shown_at[row] = -1
	count -= 1
	if i < count:
		_rows[i] = _rows[count]
		_shown_at[_rows[i]] = i


func _draw() -> void:
	for i in count:
		var row: int = _rows[i]
		var feet: Vector2 = _feet[row]
		if _bar[row] != 0 and _alpha[row] > 0.0:
			var a: float = _alpha[row] * _shows[row]
			var corner := Vector2(roundf(feet.x - BAR_WIDTH * 0.5) - 1.0, roundf(feet.y + BELOW))
			draw_rect(Rect2(corner, Vector2(BAR_WIDTH + 2.0, BAR_HEIGHT + 2.0)), Color(OUTLINE_COLOR, a))
			draw_rect(Rect2(corner + Vector2.ONE, Vector2(BAR_WIDTH, BAR_HEIGHT)), Color(TROUGH_COLOR, a))
			if _fill[row] > 0.0:
				draw_rect(Rect2(corner + Vector2.ONE, Vector2(BAR_WIDTH * _fill[row], BAR_HEIGHT)), Color(METER_COLOR, a))
			if _notch[row] < 1.0:
				draw_rect(Rect2(corner + Vector2(1.0 + roundf(BAR_WIDTH * _notch[row]), 0.0), Vector2(1.0, BAR_HEIGHT + 2.0)), Color(NOTCH_COLOR, a))
		if _daze[row] > 0.0:
			var colour := Color(DAZE_COLOR, _daze[row] * _shows[row])
			var edge := Color(OUTLINE_COLOR, _daze[row] * _shows[row])
			var scale: float = clampf(roundf(_size[row]), 1.0, 3.0)
			var long: float = SPARK * scale
			var thin: float = scale
			for s in SPARKS:
				var angle: float = TAU * (_turn[row] + float(s) / float(SPARKS))
				var at := feet + Vector2(cos(angle) * DAZE_WIDE * _size[row], _head[row] + sin(angle) * DAZE_TALL * _size[row])
				# A plus, outlined: a spark that reads on any body.
				draw_rect(Rect2(at - Vector2(thin * 0.5 + 1.0, long * 0.5 + 1.0), Vector2(thin + 2.0, long + 2.0)), edge)
				draw_rect(Rect2(at - Vector2(long * 0.5 + 1.0, thin * 0.5 + 1.0), Vector2(long + 2.0, thin + 2.0)), edge)
			for s in SPARKS:
				var angle: float = TAU * (_turn[row] + float(s) / float(SPARKS))
				var at := feet + Vector2(cos(angle) * DAZE_WIDE * _size[row], _head[row] + sin(angle) * DAZE_TALL * _size[row])
				draw_rect(Rect2(at - Vector2(thin * 0.5, long * 0.5), Vector2(thin, long)), colour)
				draw_rect(Rect2(at - Vector2(long * 0.5, thin * 0.5), Vector2(long, thin)), colour)
