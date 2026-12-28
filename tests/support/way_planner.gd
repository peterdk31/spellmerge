extends RefCounted
## The best walk through shots whose places are known tick by tick: for asking whether a pattern has a way out at all
## (tests/bots/wizard_perfect.gd). What was seen is kept with `saw`, then `plan` looks at every place that can be walked
## to in time and gives the walk that keeps clearest.

## The ticks between two looks, and a step of the walk (a whole number of looks).
const LOOK: int = 2
const STEP: int = 4
const WAYS: int = 16
## The size of a cell of the danger map, and of the squares of which one walk each is kept (pixels).
const CELL: float = 4.0
const KEPT: float = 7.0
## How much farther off than a hit a shot is held to be deadly, and how far off it still counts (pixels).
const SURE: float = 1.5
const NEAR: float = 9.0
const DEADLY: float = 1000.0

var box := Rect2()
var wide: int = 0
var high: int = 0
## 1 where a wizard's feet may stand, by cell of `box`.
var free := PackedByteArray()
## The shots seen, by look: x, y, radius each.
var seen: Array[PackedFloat32Array] = []


## The ground a wizard as big as `radius` may stand on, of `grid` in `within`.
func lay(grid: RoomGrid, within: Rect2, radius: float) -> void:
	box = within
	wide = ceili(box.size.x / CELL)
	high = ceili(box.size.y / CELL)
	free.resize(wide * high)
	for y in high:
		for x in wide:
			free[y * wide + x] = int(not grid.circle_blocked(box.position + Vector2(x + 0.5, y + 0.5) * CELL, radius, true))


## Nobody walks in `rect` (world pixels).
func shut(rect: Rect2) -> void:
	var from: Vector2i = Vector2i(((rect.position - box.position) / CELL).floor()).max(Vector2i.ZERO)
	var to: Vector2i = Vector2i(((rect.end - box.position) / CELL).ceil()).min(Vector2i(wide, high))
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			free[y * wide + x] = 0


func saw(shots: PackedFloat32Array) -> void:
	seen.append(shots)


## The ways (0 to WAYS - 1 round, WAYS: stand) to walk from `feet`, one each STEP ticks, over what was seen. `hurt`: the
## middle of its hurt circle from its feet, and how big it is; `speed` in pixels a tick. It would like to stand `far`
## (least and most) from `heart`. The last of it is how many steps it lives.
func plan(feet: Vector2, body: Vector2, hurt: float, speed: float, heart: Vector2, far: Vector2) -> PackedInt32Array:
	var way := PackedVector2Array()
	for i in WAYS:
		way.append(Vector2.from_angle(TAU * i / WAYS) * speed * STEP)
	way.append(Vector2.ZERO)
	@warning_ignore("integer_division")
	var looks: int = STEP / LOOK
	@warning_ignore("integer_division")
	var steps: int = seen.size() / looks
	var at := PackedVector2Array([feet])
	var worth := PackedFloat32Array([0.0])
	var from: Array[PackedInt32Array] = []
	var by: Array[PackedInt32Array] = []
	var kept_wide: int = ceili(box.size.x / KEPT) + 1
	var lived: int = 0
	var best: int = 0
	for step in steps:
		var maps: Array[PackedFloat32Array] = []
		for look in looks:
			maps.append(_danger(seen[step * looks + look], body, hurt))
		var place: Dictionary[int, int] = {}
		var next := PackedVector2Array()
		var next_worth := PackedFloat32Array()
		var next_from := PackedInt32Array()
		var next_by := PackedInt32Array()
		for i in at.size():
			for w in WAYS + 1:
				var to: Vector2 = at[i] + way[w]
				var here: float = worth[i] + (0.0 if w == WAYS else 0.02)
				for look in looks:
					var on: Vector2 = (at[i].lerp(to, float(look + 1) / looks) - box.position) / CELL
					if on.x < 0.0 or on.y < 0.0 or on.x >= wide or on.y >= high or free[int(on.y) * wide + int(on.x)] == 0:
						here = DEADLY
						break
					here += maps[look][int(on.y) * wide + int(on.x)]
				if here >= DEADLY:
					continue
				var key: int = int((to.y - box.position.y) / KEPT) * kept_wide + int((to.x - box.position.x) / KEPT)
				var row: int = place.get(key, -1)
				if row < 0:
					place[key] = next.size()
					next.append(to)
					next_worth.append(here)
					next_from.append(i)
					next_by.append(w)
				elif here < next_worth[row]:
					next[row] = to
					next_worth[row] = here
					next_from[row] = i
					next_by[row] = w
		if next.is_empty():
			break
		at = next
		worth = next_worth
		from.append(next_from)
		by.append(next_by)
		lived += 1
	var least: float = INF
	for i in at.size():
		var off: float = at[i].distance_to(heart)
		var cost: float = worth[i] + maxf(far.x - off, 0.0) * 0.3 + maxf(off - far.y, 0.0) * 0.1
		if cost < least:
			least = cost
			best = i
	var out := PackedInt32Array()
	out.resize(lived)
	for step in range(lived - 1, -1, -1):
		out[step] = by[step][best]
		best = from[step][best]
	out.append(lived)
	return out


## What each place of the feet costs at a look: DEADLY where a shot hits, more the nearer one passes.
func _danger(shots: PackedFloat32Array, body: Vector2, hurt: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(wide * high)
	@warning_ignore("integer_division")
	for shot in shots.size() / 3:
		var at: Vector2 = (Vector2(shots[shot * 3], shots[shot * 3 + 1]) - body - box.position) / CELL
		var hit: float = (shots[shot * 3 + 2] + hurt + SURE) / CELL
		var reach: float = hit + NEAR / CELL
		for y in range(maxi(int(at.y - reach), 0), mini(int(at.y + reach) + 1, high)):
			for x in range(maxi(int(at.x - reach), 0), mini(int(at.x + reach) + 1, wide)):
				var off: float = at.distance_to(Vector2(x + 0.5, y + 0.5))
				if off < reach:
					out[y * wide + x] += DEADLY if off < hit else (reach - off) * 0.15
	return out
