class_name LineMarks
extends Node2D
## What a thrown line does to the ground and the air round it, drawn (`LineLook` tells it): the furrow somebody
## dragged ploughs and the sand off their heels (`drag`), the ring and the splash where a hook comes down (`land`),
## the arc of light a whirled hook leaves with the sand it lifts (`whirl`), what drips from a wet hook (`drip`), and
## the ring as a bent rod springs back (`ring`). Where the sea's water lies it throws water, not sand (`is_wet`).
##
## The marks lie on the floor, under the bodies; the drops and the arc fly over them. Every list is of a fixed size:
## the oldest goes first, and nothing is allocated as it plays. Drawn only.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

const SAND: Array[Color] = [Color("e6d3a0"), Color("b89a62"), Color("8a6f44")]
const WATER: Array[Color] = [Color("f4f1ea"), Color("6fdcc0"), Color("1e9c8c")]
const LIGHT := Color("fff3a6")
## What all of it is edged with, so that it shows on bright sand as on dark.
const EDGE := Color("4a3520")
const EDGED: float = 0.6
const GROOVE := Color("3e2f1c")
## The furrow: its points, how far apart (px), how long each lies and how long it fades (s), and half its width.
const FURROW: int = 96
const APART: float = 4.0
const LIES: float = 1.5
const FADES: float = 0.7
const WIDE: float = 4.0
## The arc: its points, how long each shines (s) and how thick it starts (px).
const ARC: int = 72
const SHINES: float = 0.24
const THICK: float = 6.0
## A whirl told no further for so long (s) is over: the next starts an arc of its own.
const WHIRLS: float = 0.05
## How finely the way between two steps of a whirl is drawn (px), and the most points for it.
const FINE: float = 7.0
const FINEST: int = 8
## The drops, the rings, and how fast drops fall (px a second a second).
const DROPS: int = 120
const RINGS: int = 6
const RING_LIFE: float = 0.38
const FALLS: float = 420.0

var _over: Node2D = null
var _furrow_at: PackedVector2Array = PackedVector2Array()
var _furrow_age: PackedFloat32Array = PackedFloat32Array()
## The point each goes on from (-1: none; two may be ploughed at once, so not always the one before it).
var _furrow_from: PackedInt32Array = PackedInt32Array()
## How wide it is there (a share): no two alike, and narrow where it starts.
var _furrow_wide: PackedFloat32Array = PackedFloat32Array()
var _furrow_next: int = 0
## Where each hook's furrow has come to, and its last point.
var _last: PackedVector2Array = PackedVector2Array()
var _last_point: PackedInt32Array = PackedInt32Array()
var _arc_at: PackedVector2Array = PackedVector2Array()
var _arc_age: PackedFloat32Array = PackedFloat32Array()
## Whether each point goes on from the one before it.
var _arc_joined: PackedByteArray = PackedByteArray()
var _arc_next: int = 0
var _drop_at: PackedVector2Array = PackedVector2Array()
var _drop_way: PackedVector2Array = PackedVector2Array()
## How high over the floor each is, and how fast it rises.
var _drop_high: PackedVector2Array = PackedVector2Array()
var _drop_age: PackedFloat32Array = PackedFloat32Array()
var _drop_life: PackedFloat32Array = PackedFloat32Array()
var _drop_color: PackedColorArray = PackedColorArray()
var _drop_next: int = 0
var _ring_at: PackedVector2Array = PackedVector2Array()
var _ring_age: PackedFloat32Array = PackedFloat32Array()
var _ring_size: PackedFloat32Array = PackedFloat32Array()
var _ring_color: PackedColorArray = PackedColorArray()
var _ring_next: int = 0
var _rolls: int = 0
var _shown: bool = false
## The wave as it was last told (`Events.tide_told`), and how old it is.
var _tide: RoomTide = null
var _tide_corner: Vector2 = Vector2.ZERO
var _tide_inland: Vector2 = Vector2.ZERO
var _tide_along: Vector2 = Vector2.ZERO
var _tide_reaches: PackedFloat32Array = PackedFloat32Array()
var _tide_age: float = INF


func _init(over_z: int = 0) -> void:
	top_level = true
	z_as_relative = false
	z_index = RoomBase.FLOOR_Z + 1
	_furrow_at.resize(FURROW)
	_furrow_age.resize(FURROW)
	_furrow_age.fill(INF)
	_furrow_from.resize(FURROW)
	_furrow_from.fill(-1)
	_last_point.resize(Hooks.MOST)
	_furrow_wide.resize(FURROW)
	_last.resize(Hooks.MOST)
	_last.fill(Vector2.INF)
	_arc_at.resize(ARC)
	_arc_age.resize(ARC)
	_arc_joined.resize(ARC)
	_arc_age.fill(INF)
	for column: Variant in [_drop_at, _drop_way, _drop_high, _drop_age, _drop_life, _drop_color]:
		column.resize(DROPS)
	_drop_age.fill(INF)
	for column: Variant in [_ring_at, _ring_age, _ring_size, _ring_color]:
		column.resize(RINGS)
	_ring_age.fill(INF)
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_as_relative = false
	_over.z_index = over_z
	_over.draw.connect(_draw_over)
	add_child(_over)


## A wave comes in, or came to be so old.
func take_tide(tide: RoomTide, corner: Vector2, inland: Vector2, along: Vector2, reaches: PackedFloat32Array, seconds: float) -> void:
	_tide = tide
	_tide_corner = corner
	_tide_inland = inland
	_tide_along = along
	_tide_reaches = reaches
	_tide_age = seconds


func tide_moved(seconds: float) -> void:
	_tide_age = seconds


## Whether the sea's water lies on the floor at `at`: the sea itself, or as far in as the last wave came, till that
## is gone.
func is_wet(at: Vector2) -> bool:
	if _tide == null:
		return false
	var from: Vector2 = at - _tide_corner
	var far: float = from.dot(_tide_inland)
	if far < 0.0:
		return true
	var lane: int = floori(from.dot(_tide_along) / RoomTide.CELL)
	if lane < 0 or lane >= _tide_reaches.size() or far > _tide_reaches[lane]:
		return false
	var front: float = (_tide_age - _tide.warn) * _tide.speed
	return far <= front and _tide_age <= _tide.warn + _tide.seconds_past(_tide_reaches[lane]) + RoomTide.LEAVE


## Somebody is dragged on the line of hook `row`, their feet at `at` now; `way`: where to.
func drag(row: int, at: Vector2, way: Vector2) -> void:
	if _last[row] == Vector2.INF:
		_last[row] = at
		_add_furrow(row, at, -1)
		return
	var gone: float = _last[row].distance_to(at)
	if gone < APART:
		return
	var from: Vector2 = _last[row]
	var steps: int = mini(floori(gone / APART), 8)
	for n in steps:
		_add_furrow(row, from.lerp(at, float(n + 1) / steps), _last_point[row])
	_last[row] = at
	for n in 2:
		var side: Vector2 = way.orthogonal() * (1.0 if n == 0 else -1.0)
		_throw(at + side * 3.0, side * lerpf(20.0, 60.0, _roll()) + way * lerpf(-10.0, 50.0, _roll()), lerpf(60.0, 130.0, _roll()), 0.5)


func let_go(row: int) -> void:
	_last[row] = Vector2.INF


## A hook comes down at `at` (the floor), so hard (1: a cast's).
func land(at: Vector2, hard: float = 1.0) -> void:
	var wet: bool = is_wet(at)
	_add_ring(at, 20.0 * hard, WATER[0] if wet else SAND[0])
	if wet:
		_add_ring(at, 32.0 * hard, WATER[1])
	for n in roundi((22.0 if wet else 16.0) * hard):
		var out := Vector2.from_angle(_roll() * TAU) * Vector2(1.0, 0.6) * lerpf(20.0, 70.0, _roll())
		_throw(at, out, lerpf(80.0, 190.0 if wet else 150.0, _roll()), 0.8)


## A rod springs back: its tip rings at `at`.
func ring(at: Vector2, size: float) -> void:
	_add_ring(at, size, LIGHT)


## The whirled hook is at `at`, on its way round `middle`, `high` px over the floor.
func whirl(at: Vector2, middle: Vector2, high: float) -> void:
	var last: int = posmod(_arc_next - 1, ARC)
	if _arc_age[last] >= WHIRLS:
		_add_arc(at, false)
		return
	var from: Vector2 = _arc_at[last] - middle
	var to: Vector2 = at - middle
	var turn: float = angle_difference(from.angle(), to.angle())
	var steps: int = clampi(ceili(from.distance_to(to) / FINE), 1, FINEST)
	for n in steps:
		var share: float = float(n + 1) / steps
		_add_arc(middle + Vector2.from_angle(from.angle() + turn * share) * lerpf(from.length(), to.length(), share), true)
	_throw(at + Vector2(0.0, high), to.orthogonal().normalized() * -signf(turn) * lerpf(30.0, 90.0, _roll()), lerpf(50.0, 120.0, _roll()), 0.45)


func _add_arc(at: Vector2, joined: bool) -> void:
	_arc_at[_arc_next] = at
	_arc_age[_arc_next] = 0.0
	_arc_joined[_arc_next] = 1 if joined else 0
	_arc_next = (_arc_next + 1) % ARC


## A drop falls from a wet hook at `at`, so high over the floor.
func drip(at: Vector2, high: float) -> void:
	_add_drop(at + Vector2(0.0, high), Vector2.ZERO, high, 0.0, 0.6, WATER[1])


func step(delta: float) -> void:
	var live: bool = false
	for n in FURROW:
		_furrow_age[n] += delta
		live = live or _furrow_age[n] < LIES + FADES
	for n in ARC:
		_arc_age[n] += delta
		live = live or _arc_age[n] < SHINES
	for n in RINGS:
		_ring_age[n] += delta
		live = live or _ring_age[n] < RING_LIFE
	for n in DROPS:
		if _drop_age[n] >= _drop_life[n]:
			continue
		live = true
		_drop_age[n] += delta
		_drop_at[n] += _drop_way[n] * delta
		var high: Vector2 = _drop_high[n]
		high.y -= FALLS * delta
		high.x += high.y * delta
		if high.x <= 0.0:
			# It lies where it fell for the rest of its time.
			high = Vector2.ZERO
			_drop_way[n] = Vector2.ZERO
		_drop_high[n] = high
	if live or _shown:
		queue_redraw()
		_over.queue_redraw()
	_shown = live


## How many drops are in the air or lie there, and how long a furrow is there (points), for tests.
func live_drops() -> int:
	var found: int = 0
	for n in DROPS:
		found += 1 if _drop_age[n] < _drop_life[n] else 0
	return found


## The longest stretch between two points of a furrow as it is drawn (px).
func longest_stretch() -> float:
	var longest: float = 0.0
	for n in FURROW:
		if _furrow_from[n] >= 0 and _furrow_age[n] < LIES + FADES and _furrow_age[_furrow_from[n]] >= _furrow_age[n]:
			longest = maxf(longest, _furrow_at[n].distance_to(_furrow_at[_furrow_from[n]]))
	return longest


func furrow_points() -> int:
	var found: int = 0
	for n in FURROW:
		found += 1 if _furrow_age[n] < LIES + FADES else 0
	return found


## Dice of its own: drawn only.
func _roll() -> float:
	_rolls += 1
	return fposmod(sin(float(_rolls) * 12.9898) * 43758.5453, 1.0)


func _add_furrow(row: int, at: Vector2, from: int) -> void:
	_furrow_at[_furrow_next] = at
	_furrow_age[_furrow_next] = 0.0
	_furrow_from[_furrow_next] = from
	_last_point[row] = _furrow_next
	var before: float = _furrow_wide[from] if from >= 0 else 0.0
	_furrow_wide[_furrow_next] = minf(before + 0.3, lerpf(0.65, 1.15, _roll())) if from >= 0 else 0.2
	_furrow_next = (_furrow_next + 1) % FURROW


func _throw(at: Vector2, way: Vector2, up: float, life: float) -> void:
	var of: Array[Color] = WATER if is_wet(at) else SAND
	_add_drop(at, way, 1.0, up, life * lerpf(0.7, 1.2, _roll()), of[mini(int(_roll() * 3.0), 2)])


func _add_drop(at: Vector2, way: Vector2, high: float, up: float, life: float, color: Color) -> void:
	_drop_at[_drop_next] = at
	_drop_way[_drop_next] = way
	_drop_high[_drop_next] = Vector2(high, up)
	_drop_age[_drop_next] = 0.0
	_drop_life[_drop_next] = life
	_drop_color[_drop_next] = color
	_drop_next = (_drop_next + 1) % DROPS


func _add_ring(at: Vector2, size: float, color: Color) -> void:
	_ring_at[_ring_next] = at
	_ring_age[_ring_next] = 0.0
	_ring_size[_ring_next] = size
	_ring_color[_ring_next] = color
	_ring_next = (_ring_next + 1) % RINGS


func _draw() -> void:
	for n in FURROW:
		var before: int = _furrow_from[n]
		# (One younger than what goes on from it was taken for another since.)
		if before < 0 or _furrow_age[n] >= LIES + FADES or _furrow_age[before] < _furrow_age[n]:
			continue
		var from: Vector2 = _furrow_at[before]
		var to: Vector2 = _furrow_at[n]
		var there: float = 1.0 - smoothstep(LIES, LIES + FADES, _furrow_age[n])
		var across: Vector2 = (to - from).orthogonal().normalized() * WIDE
		var wide: float = _furrow_wide[n]
		draw_line(from, to, Color(GROOVE, 0.3 * there), WIDE * 2.0 * wide)
		draw_line(from, to, Color(GROOVE, 0.25 * there), WIDE * wide)
		# (The sand it throws up lies in lumps along it.)
		for side in 2:
			var lip: Vector2 = to + across * (wide + 0.25) * (1.0 if side == 0 else -1.0)
			var lump: float = 1.0 + fmod(wide * 37.0 + side * 1.3, 2.0)
			draw_rect(Rect2((lip - Vector2(lump, lump) * 0.5).snappedf(0.5), Vector2(lump + 1.0, lump)), Color(SAND[(n + side) % 2], 0.7 * there))
	# (The rings that lie on the floor.)
	for n in RINGS:
		if _ring_age[n] < RING_LIFE and _ring_color[n] != LIGHT:
			_draw_ring(self, n, 0.5)


func _draw_ring(on: CanvasItem, n: int, flat: float) -> void:
	var through: float = _ring_age[n] / RING_LIFE
	var wide: float = _ring_size[n] * (1.0 - (1.0 - through) * (1.0 - through))
	on.draw_set_transform(_ring_at[n], 0.0, Vector2(1.0, flat))
	on.draw_arc(Vector2.ZERO, wide, 0.0, TAU, 28, Color(EDGE, EDGED * (1.0 - through)), lerpf(5.0, 3.0, through))
	on.draw_arc(Vector2.ZERO, wide, 0.0, TAU, 28, Color(_ring_color[n], 1.0 - through), lerpf(3.0, 1.0, through))
	on.draw_set_transform(Vector2.ZERO)


func _draw_over() -> void:
	for n in ARC:
		var before: int = posmod(n - 1, ARC)
		if _arc_joined[n] == 0 or n == _arc_next or _arc_age[before] >= SHINES or _arc_age[n] >= SHINES:
			continue
		var left: float = 1.0 - _arc_age[before] / SHINES
		_over.draw_line(_arc_at[before], _arc_at[n], Color(EDGE, EDGED * left), THICK * left + 4.0)
	for n in ARC:
		var before: int = posmod(n - 1, ARC)
		if _arc_joined[n] == 0 or n == _arc_next or _arc_age[before] >= SHINES or _arc_age[n] >= SHINES:
			continue
		var left: float = 1.0 - _arc_age[before] / SHINES
		_over.draw_line(_arc_at[before], _arc_at[n], Color(LIGHT, 0.4 * left), THICK * left + 1.0)
		_over.draw_line(_arc_at[before], _arc_at[n], Color(WATER[0], 0.9 * left), maxf(THICK * 0.35 * left, 1.0))
	for n in RINGS:
		if _ring_age[n] < RING_LIFE and _ring_color[n] == LIGHT:
			_draw_ring(_over, n, 1.0)
	for n in DROPS:
		if _drop_age[n] >= _drop_life[n]:
			continue
		var left: float = 1.0 - _drop_age[n] / _drop_life[n]
		var side: float = 2.0 if n % 3 != 0 else 3.0
		var box := Rect2((_drop_at[n] - Vector2(0.0, _drop_high[n].x) - Vector2(side, side) * 0.5).snappedf(0.5), Vector2(side, side))
		_over.draw_rect(box.grow(0.5), Color(_drop_color[n].darkened(EDGED), minf(left * 3.0, 1.0)))
		_over.draw_rect(box, Color(_drop_color[n], minf(left * 3.0, 1.0)))
