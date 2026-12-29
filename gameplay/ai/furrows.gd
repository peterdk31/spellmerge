class_name Furrows
extends Node2D
## Straight furrows scratched into the lawn, drawn (`FurrowLook` tells it): each grows from where it was begun to where
## its tine is now, lies a while and fades: brown soil, one edge in the light, the turf it threw up along it. Where a
## flower bed lies in its way it ends at that bed's border and goes on behind it (`beds`).
##
## A wave of turf runs along a furrow with the shot that flies over it (`surge`), and a blow leaves a dent (`dent`).
##
## They lie on the floor, under the bodies. The lists are of a fixed size: the oldest goes first, and nothing is drawn
## anew while they only lie there.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

const MOST: int = 48
const DENTS: int = 4
## A dent sinks in within so long (s).
const SINKS: float = 0.1
## The most beds one furrow is cut by.
const GAPS: int = 4
## How long each lies and how long it fades (s), and half its width (px).
const LIES: float = 2.6
const FADES: float = 0.8
## One its wave has run along is spent: it fades so long after (s), so those still to come are read at a glance.
const SPENT: float = 0.15
const WIDE: float = 3.0
## It is drawn in lengths of so many px, no two as wide.
const APART: float = 10.0
const SOIL := Color(0.38, 0.255, 0.165)
const DEEP := Color(0.27, 0.17, 0.115)
## Its edge the light falls on, and the turf thrown up along it.
const LIT := Color(0.66, 0.49, 0.31)
const CLODS: Array[Color] = [Color(0.49, 0.62, 0.27), Color(0.45, 0.31, 0.2), Color(0.23, 0.33, 0.15)]
## The wave: how long and how high (px), a clod so many px, and what it is of: its shade, its soil, its grass and the
## light on that.
const WAVE: float = 84.0
const HIGH: float = 15.0
const CLOD: float = 5.0
const SHADE := Color(0.14, 0.2, 0.09, 0.5)
const WAVE_SOIL := Color(0.45, 0.3, 0.19)
const GRASS := Color(0.53, 0.68, 0.27)
const GLEAM := Color(0.78, 0.89, 0.44)

## The floor no tine goes into (the world).
var beds: Array[Rect2] = []

var _from: PackedVector2Array = PackedVector2Array()
var _to: PackedVector2Array = PackedVector2Array()
var _age: PackedFloat32Array = PackedFloat32Array()
## Where the wave on each is (px along it; below 0: none).
var _crest: PackedFloat32Array = PackedFloat32Array()
## The stretches of each that lie in a bed (px from its start: from, to).
var _gaps: PackedVector2Array = PackedVector2Array()
var _gap_count: PackedInt32Array = PackedInt32Array()
var _next: int = 0
var _dent_at: PackedVector2Array = PackedVector2Array()
var _dent_wide: PackedFloat32Array = PackedFloat32Array()
var _dent_age: PackedFloat32Array = PackedFloat32Array()
var _next_dent: int = 0
var _drawn: bool = false
## The waves are drawn by themselves, over all of it: while they run the rest is not drawn anew.
var _waves := Node2D.new()


func _init() -> void:
	top_level = true
	z_as_relative = false
	z_index = RoomBase.FLOOR_Z + 1
	_from.resize(MOST)
	_to.resize(MOST)
	_age.resize(MOST)
	_age.fill(INF)
	_crest.resize(MOST)
	_crest.fill(-1.0)
	_gaps.resize(MOST * GAPS)
	_gap_count.resize(MOST)
	_dent_at.resize(DENTS)
	_dent_wide.resize(DENTS)
	_dent_age.resize(DENTS)
	_dent_age.fill(INF)
	_waves.draw.connect(_draw_waves)
	add_child(_waves)


## A tine goes in at `at`: its furrow, for `grow`.
func begin(at: Vector2) -> int:
	var row: int = _next
	_next = (_next + 1) % MOST
	_from[row] = at
	_to[row] = at
	_age[row] = 0.0
	_crest[row] = -1.0
	_gap_count[row] = -1
	return row


## The tine of furrow `row` is at `at` now.
func grow(row: int, at: Vector2) -> void:
	if _to[row] != at:
		_to[row] = at
		_age[row] = 0.0
		if _gap_count[row] < 0:
			_find_gaps(row)
		queue_redraw()


## A wave of turf runs along furrow `row` from its start (`run_on`).
func surge(row: int) -> void:
	_crest[row] = 0.0
	_age[row] = 0.0
	_waves.queue_redraw()


## The wave on furrow `row` runs `far` px on, until all of it is past its end.
func run_on(row: int, far: float) -> void:
	if not is_surging(row):
		return
	_crest[row] += far
	if _crest[row] > length_of(row) + WAVE:
		_crest[row] = -1.0
		spend(row)
	_waves.queue_redraw()


## Nothing comes along furrow `row` any more: it fades soon.
func spend(row: int) -> void:
	_age[row] = maxf(_age[row], LIES - SPENT)


## A blow lands at `at`, `wide` px across.
func dent(at: Vector2, wide: float) -> void:
	if _is_in_bed(at):
		return
	_dent_at[_next_dent] = at
	_dent_wide[_next_dent] = wide
	_dent_age[_next_dent] = 0.0
	_next_dent = (_next_dent + 1) % DENTS
	queue_redraw()


## Whether furrow `row`, grown to `at`, would be more than `most` px off the line it began on, or longer than `length`.
func is_bent(row: int, at: Vector2, most: float, length: float) -> bool:
	var so_far: Vector2 = _to[row] - _from[row]
	if so_far.length_squared() >= length * length:
		return true
	return so_far.length_squared() > 16.0 and absf(so_far.normalized().cross(at - _to[row])) > most


func step(delta: float) -> void:
	var live: bool = false
	var moving: bool = false
	for row in MOST:
		if _age[row] < LIES + FADES:
			_age[row] += delta
			live = true
			moving = moving or _age[row] > LIES
	for n in DENTS:
		if _dent_age[n] < LIES + FADES:
			_dent_age[n] += delta
			live = true
			moving = moving or _dent_age[n] > LIES or _dent_age[n] < SINKS + delta
	if moving or (_drawn and not live):
		queue_redraw()
	_drawn = live


## How many lie there, and how long they are together (px).
func lying() -> int:
	var found: int = 0
	for row in MOST:
		found += 1 if _age[row] < LIES + FADES else 0
	return found


## How many waves run, and how many dents lie there.
func surging() -> int:
	var found: int = 0
	for row in MOST:
		found += 1 if _crest[row] >= 0.0 and _age[row] < LIES + FADES else 0
	return found


func is_surging(row: int) -> bool:
	return _crest[row] >= 0.0 and _age[row] < LIES + FADES


func dents() -> int:
	var found: int = 0
	for age in _dent_age:
		found += 1 if age < LIES + FADES else 0
	return found


func length_of(row: int) -> float:
	return _from[row].distance_to(_to[row])


func start_of(row: int) -> Vector2:
	return _from[row]


## Where the wave on furrow `row` is (the world), Vector2.INF with none, or while it passes a bed.
func crest_of(row: int) -> Vector2:
	return Vector2.INF if is_over_bed(row) else front_of(row)


## Whether the wave on furrow `row` passes a flower bed now: nothing of the lawn rises there.
func is_over_bed(row: int) -> bool:
	return _crest[row] >= 0.0 and _is_cut(row, _crest[row])


## How far the wave on furrow `row` has come (the world), over a bed too; Vector2.INF with none.
func front_of(row: int) -> Vector2:
	var far: float = _crest[row]
	if far < 0.0 or far > length_of(row):
		return Vector2.INF
	return _from[row] + (_to[row] - _from[row]).normalized() * far


## Whether furrow `row` is broken off by a bed `far` px along it.
func _is_cut(row: int, far: float) -> bool:
	for n in _gap_count[row]:
		var gap: Vector2 = _gaps[row * GAPS + n]
		if far >= gap.x and far <= gap.y:
			return true
	return false


## Whether the way from `from` to `to` goes through no bed.
func is_free(from: Vector2, to: Vector2) -> bool:
	var length: float = from.distance_to(to)
	for bed in beds:
		var gap: Vector2 = _through(bed, from, (to - from) / maxf(length, 0.001))
		if gap.y > gap.x and gap.y > 0.0 and gap.x < length:
			return false
	return true


func _is_in_bed(at: Vector2) -> bool:
	for bed in beds:
		if bed.has_point(at):
			return true
	return false


## Where the line furrow `row` runs on goes into a bed and out again.
func _find_gaps(row: int) -> void:
	_gap_count[row] = 0
	var way: Vector2 = (_to[row] - _from[row]).normalized()
	for bed in beds:
		var gap: Vector2 = _through(bed, _from[row], way)
		if gap.y > gap.x and gap.y > 0.0 and _gap_count[row] < GAPS:
			_gaps[row * GAPS + _gap_count[row]] = gap
			_gap_count[row] += 1


## How far along `way` from `at` the line goes into `box` and out of it (out before in: it misses it).
static func _through(box: Rect2, at: Vector2, way: Vector2) -> Vector2:
	var found := Vector2(-INF, INF)
	for axis in 2:
		if absf(way[axis]) < 0.0001:
			if at[axis] < box.position[axis] or at[axis] > box.end[axis]:
				return Vector2.ZERO
			continue
		var a: float = (box.position[axis] - at[axis]) / way[axis]
		var b: float = (box.end[axis] - at[axis]) / way[axis]
		found = Vector2(maxf(found.x, minf(a, b)), minf(found.y, maxf(a, b)))
	return found


func _draw() -> void:
	for n in DENTS:
		_draw_dent(n)
	for row in MOST:
		_draw_furrow(row)


func _draw_waves() -> void:
	for row in MOST:
		if is_surging(row):
			_draw_wave(row)


func _draw_furrow(row: int) -> void:
	var there: float = 1.0 - smoothstep(LIES, LIES + FADES, _age[row])
	var length: float = length_of(row)
	if there <= 0.0 or length < 1.0:
		return
	draw_set_transform(_from[row], (_to[row] - _from[row]).angle())
	var up: float = -1.0 if _to[row].x >= _from[row].x else 1.0
	var pieces: int = ceili(length / APART)
	for n in pieces:
		var at: float = n * APART
		var long: float = minf(APART, length - at)
		if _is_cut(row, at) or _is_cut(row, at + long):
			continue
		var rough: float = _rough(row, n)
		# (It goes in and comes out narrow, at a bed too.)
		var ends: bool = n == 0 or n == pieces - 1 or _is_cut(row, at - APART) or _is_cut(row, at + long + APART)
		var wide: float = _half(WIDE * lerpf(0.7, 1.15, rough) * (0.55 if ends else 1.0))
		draw_rect(Rect2(at, -wide, long, wide * 2.0), Color(SOIL, there))
		draw_rect(Rect2(at, minf(up * wide, up * (wide - 1.5)), long, 1.5), Color(DEEP, there))
		draw_rect(Rect2(at, minf(-up * wide, -up * (wide - 1.0)), long * lerpf(0.5, 1.0, rough), 1.0), Color(LIT, there))
		# Turf and crumbs lie along it, on both sides.
		for side in 2:
			var roll: float = _rough(row + 7, n * 2 + side)
			var lump := Vector2(_half(2.0 + 3.0 * roll), _half(1.5 + 1.5 * rough))
			var off: float = (1.0 if side == 0 else -1.0) * (wide + 1.0 + 3.0 * _rough(row + 3, n * 2 + side))
			draw_rect(Rect2(Vector2(at + roll * (long - lump.x), off - lump.y * 0.5), lump), Color(CLODS[int(roll * 97.0) % CLODS.size()], there))


## The lawn itself rises where the wave is: clods with the grass still on them, highest at its front, sinking behind.
func _draw_wave(row: int) -> void:
	var way: Vector2 = (_to[row] - _from[row]).normalized()
	var aside: Vector2 = way.orthogonal()
	var length: float = length_of(row)
	var first: int = ceili((_crest[row] - WAVE) / CLOD)
	var last: int = floori(_crest[row] / CLOD)
	for n in range(maxi(first, 0), last + 1):
		var far: float = n * CLOD
		if far > length or _is_cut(row, far):
			continue
		var behind: float = (_crest[row] - far) / WAVE
		var up: float = smoothstep(0.0, 0.14, behind) * (1.0 - smoothstep(0.2, 1.0, behind))
		if up < 0.06:
			continue
		var roll: float = _rough(row + 11, n)
		var foot: Vector2 = _from[row] + way * far + aside * (roll - 0.5) * 5.0
		var other: float = _rough(row + 23, n)
		var high: float = _half(HIGH * up * lerpf(0.35, 1.2, other))
		var wide: float = _half(lerpf(7.0, 13.0, roll) * lerpf(0.6, 1.0, up))
		foot = Vector2(_half(foot.x), _half(foot.y))
		_waves.draw_rect(Rect2(foot + Vector2(-wide * 0.5 + 1.0, -1.0), Vector2(wide + 2.0, 4.0)), SHADE)
		_waves.draw_rect(Rect2(foot + Vector2(-wide * 0.5, -high), Vector2(wide, high + 1.0)), WAVE_SOIL)
		# (Its shaded side parts it from the clod before it; one in four was turned over, its soil up.)
		_waves.draw_rect(Rect2(foot + Vector2(wide * 0.5 - 1.5, -high), Vector2(1.5, high + 0.5)), DEEP)
		var up_side: Color = LIT if roll > 0.75 else GRASS
		_waves.draw_rect(Rect2(foot + Vector2(-wide * 0.5 - 0.5, -high - 2.0), Vector2(wide + 0.5, 3.0)), up_side)
		_waves.draw_rect(Rect2(foot + Vector2(-wide * 0.5 + 0.5, -high - 3.0), Vector2(_half(wide * 0.55), 1.5)), GLEAM if roll <= 0.75 else SOIL)
		if other > 0.45 and roll <= 0.75:
			# Blades stand up out of it.
			_waves.draw_rect(Rect2(foot + Vector2(_half(wide * (roll - 0.4)), -high - 6.0), Vector2(1.0, 4.0)), GRASS)
			_waves.draw_rect(Rect2(foot + Vector2(_half(wide * (roll - 0.4)) + 2.5, -high - 5.0), Vector2(1.0, 3.0)), GLEAM)


## A hollow pressed into the lawn, its far wall in the dark and its near rim in the light, clods thrown out round it.
func _draw_dent(n: int) -> void:
	var there: float = 1.0 - smoothstep(LIES, LIES + FADES, _dent_age[n])
	if there <= 0.0:
		return
	var wide: float = _dent_wide[n] * sunk(_dent_age[n])
	draw_set_transform(_dent_at[n])
	var rows: int = maxi(ceili(wide * 0.5 / 1.5), 1)
	for k in range(-rows, rows + 1):
		var across: float = float(k) / float(rows)
		var half: float = _half(wide * 0.5 * sqrt(maxf(1.0 - across * across, 0.0)) * lerpf(0.88, 1.06, _rough(n + 60, k)))
		if half < 1.0:
			continue
		var colour: Color = DEEP if across < -0.35 else (LIT if across > 0.78 else SOIL)
		draw_rect(Rect2(-half, k * 0.95, half * 2.0, 1.0), Color(colour, there))
	for k in 14:
		var turn: float = TAU * (float(k) + 0.6 * _rough(n + 80, k)) / 14.0
		var far: float = wide * lerpf(0.52, 0.74, _rough(n + 81, k))
		var lump := Vector2(_half(2.0 + 4.0 * _rough(n + 82, k)), _half(2.0 + 1.5 * _rough(n + 83, k)))
		draw_rect(Rect2(Vector2(cos(turn), sin(turn) * 0.62) * far - lump * 0.5, lump), Color(CLODS[k % CLODS.size()], there))


## How much of its size a dent has `age` seconds after its blow.
static func sunk(age: float) -> float:
	return smoothstep(0.0, SINKS, age)


## To a whole art pixel (half a px of the world).
static func _half(px: float) -> float:
	return roundf(px * 2.0) * 0.5


## A roll of its own for piece `n` of furrow `row`: drawn only.
static func _rough(row: int, n: int) -> float:
	return fposmod(sin(float(row * 41 + n) * 12.9898) * 43758.5453, 1.0)
