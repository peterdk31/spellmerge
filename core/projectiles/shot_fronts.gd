class_name ShotFronts
extends RefCounted
## The fronts that stop rays (`ProjectileManager.fronts`): each an arc a body holds up before it, round its
## middle, that a beam, a zap or a chain's jump of another team ends at when it comes in from that side. The body
## lays its own at every step it is up (gameplay/actor `FrontGuard`) and lifts it as it goes down; flying shots it
## stops itself. A ray asks `cut` for each piece of its path only while one is laid (`ProjectileRays`), so with
## none (`live` 0) nothing is walked.
##
## State (hashed, in snapshots): a front laid at one step is met by the rays of the next. Allocates nothing once
## its rows have grown.

const DERIVED: Array[StringName] = [&"found"]

## How many are laid now.
var live: int = 0
## A row a front: the actor whose it is, its team, its middle, the way it faces, its half arc (radians) and how
## far out it is (px); and where a ray's hit was last stopped on it, INF once told (`take_struck`).
var _actor: PackedInt32Array = PackedInt32Array()
var _team: PackedInt32Array = PackedInt32Array()
var _at: PackedVector2Array = PackedVector2Array()
var _aim: PackedVector2Array = PackedVector2Array()
var _half: PackedFloat64Array = PackedFloat64Array()
var _reach: PackedFloat64Array = PackedFloat64Array()
var _struck: PackedVector2Array = PackedVector2Array()
## The damage that what it stopped since would have done (`take_dealt`).
var _dealt: PackedFloat64Array = PackedFloat64Array()
## The row the last `cut` met (scratch, read right after the call).
var found: int = -1


## True while it is as a fresh one is: the state walk then hashes it as one leaf (core/sim/state_walk.gd).
func idle() -> bool:
	return live == 0


## The front of `actor` (of `team`) stands round `at`, `reach` px out, `half_arc` radians either side of `aim`.
func lay(actor: int, team: int, at: Vector2, aim: Vector2, half_arc: float, reach: float) -> void:
	var row: int = _actor.find(actor)
	if row < 0:
		row = live
		live += 1
		_actor.append(actor)
		_team.append(team)
		_at.append(at)
		_aim.append(aim)
		_half.append(half_arc)
		_reach.append(reach)
		_struck.append(Vector2.INF)
		_dealt.append(0.0)
		return
	_team[row] = team
	_at[row] = at
	_aim[row] = aim
	_half[row] = half_arc
	_reach[row] = reach


func lift(actor: int) -> void:
	var row: int = _actor.find(actor) if live > 0 else -1
	if row < 0:
		return
	live -= 1
	_actor.remove_at(row)
	_team.remove_at(row)
	_at.remove_at(row)
	_aim.remove_at(row)
	_half.remove_at(row)
	_reach.remove_at(row)
	_struck.remove_at(row)
	_dealt.remove_at(row)


func clear() -> void:
	live = 0
	_actor.clear()
	_team.clear()
	_at.clear()
	_aim.clear()
	_half.clear()
	_reach.clear()
	_struck.clear()
	_dealt.clear()


## The actor of row `row`.
func actor_at(row: int) -> int:
	return _actor[row]


## How far along the piece `a` to `b` (0 to 1) of a ray of `team`, `width` px either side, the first front stops
## it (-1: none; `found` is its row). A ray that comes in from the side or from behind is inside then and is not
## stopped as it goes out. `starts`: the ray begins at `a`, and one that begins inside, on the front's side, is
## stopped there if it goes inward. `spared` is an actor whose front it passes (-1: none).
func cut(a: Vector2, b: Vector2, width: float, team: int, starts: bool, spared: int = -1) -> float:
	found = -1
	var best: float = -1.0
	var way: Vector2 = b - a
	var length_sq: float = way.length_squared()
	for row in live:
		if _team[row] == team or _actor[row] == spared:
			continue
		var out: float = _reach[row] + maxf(width, 0.0)
		var from: Vector2 = a - _at[row]
		var along: float = 0.0
		var past: float = from.length_squared() - out * out
		if past <= 0.0:
			if not starts or from.dot(way) >= 0.0:
				continue
		else:
			var closing: float = -from.dot(way)
			if closing <= 0.0 or length_sq <= 0.0:
				continue
			var under: float = closing * closing - length_sq * past
			if under < 0.0:
				continue
			along = (closing - sqrt(under)) / length_sq
			if along > 1.0:
				continue
		if best >= 0.0 and along >= best:
			continue
		var enters: Vector2 = from + way * along
		if not enters.is_zero_approx() and absf(DMath.angle_to(_aim[row], enters)) > _half[row] + maxf(width, 0.0) / out:
			continue
		best = along
		found = row
	return best


## Whether the front of row `row`, not `team`'s own, is between its body and what strikes from `from`: `from` is
## on its side. `beyond`: only from outside its reach (an explosion on the body itself is past it).
func covers(row: int, team: int, from: Vector2, beyond: bool) -> bool:
	if _team[row] == team:
		return false
	var out: Vector2 = from - _at[row]
	if out.is_zero_approx() or (beyond and out.length_squared() < _reach[row] * _reach[row]):
		return false
	return absf(DMath.angle_to(_aim[row], out)) <= _half[row]


## Where the front of row `row` is met by what strikes from `from`: its reach out, that way.
func edge(row: int, from: Vector2) -> Vector2:
	return _at[row] + _at[row].direction_to(from) * _reach[row]


## A ray's hit was stopped on row `row` at `at`, that would have done `damage`.
func strike(row: int, at: Vector2, damage: float = 0.0) -> void:
	_struck[row] = at
	_dealt[row] += damage


## The damage stopped on `actor`'s front since this was last asked.
func take_dealt(actor: int) -> float:
	var row: int = _actor.find(actor) if live > 0 else -1
	if row < 0:
		return 0.0
	var damage: float = _dealt[row]
	_dealt[row] = 0.0
	return damage


## Where a ray's hit was stopped on `actor`'s front since this was last asked (INF: none).
func take_struck(actor: int) -> Vector2:
	var row: int = _actor.find(actor) if live > 0 else -1
	if row < 0:
		return Vector2.INF
	var at: Vector2 = _struck[row]
	_struck[row] = Vector2.INF
	return at
