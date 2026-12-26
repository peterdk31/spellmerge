class_name Graves
extends RefCounted
## Where dead bosses are buried (`EnemyBase.burial`, `BossBurial`) and what their graves are still to
## leave (`BossBurial.leaves`: a prop, stood by Flow once it is due and nobody is in its way). Pure rules
## and Flow's state (hashed, snapshotted); the prop, once it stands, is a prop as any other. And where every
## dead boss's drops lie, buried or not (`fell`): the portal home opens clear of them.

## The clear ground round a grave (px): what stands on it can be walked round, so it closes no way.
const ROOM: float = 28.0
## How far from where it died a boss's grave is looked for (px), and the step it is looked in.
const REACH: float = 96.0
const STEP: float = 12.0
## How far a body must be from the ground of what rises (px).
const BODY_CLEAR: float = 3.0

## A row a grave: the room it is in, its place (the world's pixels), whose it is (an actor id, as it was)
## and its burial's prop, style and seconds to go.
var rooms: PackedInt32Array = PackedInt32Array()
var places: PackedVector2Array = PackedVector2Array()
var actors: PackedInt32Array = PackedInt32Array()
var props: Array[StringName] = []
var styles: Array[StringName] = []
var left: PackedFloat32Array = PackedFloat32Array()
## Whether each was told (`Events.boss_buried`).
var told: PackedByteArray = PackedByteArray()
## Where each boss that fell in the run dropped what it had (the world's pixels).
var drops: PackedVector2Array = PackedVector2Array()


func clear() -> void:
	rooms.clear()
	places.clear()
	actors.clear()
	props.clear()
	styles.clear()
	left.clear()
	told.clear()
	drops.clear()


## A boss fell, its drops laid round `at`.
func fell(at: Vector2) -> void:
	drops.append(at)


## The boss that was `actor` is buried at `at` in `room`, as `burial` says; with `bare` it leaves nothing.
func dig(actor: int, room: int, at: Vector2, burial: BossBurial, bare: bool) -> void:
	rooms.append(room)
	places.append(at)
	actors.append(actor)
	props.append(&"" if bare else burial.leaves)
	styles.append(burial.leaves_style)
	left.append(burial.leaves_after)
	told.append(0)


func remove(row: int) -> void:
	rooms.remove_at(row)
	places.remove_at(row)
	actors.remove_at(row)
	props.remove_at(row)
	styles.remove_at(row)
	left.remove_at(row)
	told.remove_at(row)


## The nearest place to `at` that `is_clear` ((at: Vector2) -> bool), in a fixed order out to `reach`, `step` apart; INF: none.
static func spot(at: Vector2, is_clear: Callable, reach: float = REACH, step: float = STEP) -> Vector2:
	if is_clear.call(at):
		return at
	var best: Vector2 = Vector2.INF
	var most: int = floori(reach / step)
	for y in range(-most, most + 1):
		for x in range(-most, most + 1):
			var there: Vector2 = at + Vector2(x, y) * step
			var near: float = there.distance_squared_to(at)
			if near <= reach * reach and near < best.distance_squared_to(at) and is_clear.call(there):
				best = there
	return best


## Whether there is clear ground everywhere within `room` of `at` (`RoomGrid.circle_blocked` looks at the rim
## of a big circle alone: a small stone inside it is missed).
static func room_round(at: Vector2, grid: RoomGrid, room: float = ROOM) -> bool:
	if grid.circle_blocked(at, room, true):
		return false
	var cell: float = float(RoomGrid.WALL_CELL)
	var most: int = floori(room / cell)
	for y in range(-most, most + 1):
		for x in range(-most, most + 1):
			var off: Vector2 = Vector2(x, y) * cell
			if off.length_squared() <= room * room and grid.circle_blocked(at + off, 1.0, true):
				return false
	return true


## Whether a body `radius` round at `at` is out of the way of `ground` (the box what rises stands on).
static func out_of_the_way(at: Vector2, radius: float, ground: Rect2) -> bool:
	var near: Vector2 = at.clamp(ground.position, ground.end)
	return near.distance_to(at) >= radius + BODY_CLEAR
