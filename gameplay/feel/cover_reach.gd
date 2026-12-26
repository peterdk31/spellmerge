extends RefCounted
## Which rooms' cover each body found can walk (perf plan F3, docs/milestones/perf-plan.md): Feel's
## `cover_rooms.gd` sorts the first view's bodies once a frame (`sort`), and each view walks only its
## own (`cover.gd`'s `walk_only`), not every body found. A biome's 28 views each tested the 32 bodies
## a frame (the box of the 32 nearest spans most of a biome's rooms): 0.18 ms a frame, at rest.
##
## Each view's reach is its walk box (`CoverScript.walk_low` to `walk_high`: where a body's footprint may touch
## its cells, the test `_walk_bodies` makes), kept in buckets of `BUCKET` pixels so a body looks at
## the few views whose box shares its bucket; worked out again whenever a view is laid (`lay`, by
## the views' `flats_version`). A view's bodies keep the order they were found in.
##
## Last frame's lists are kept beside this frame's (`same_for`, `was_bodies`), so a view whose bodies all
## stand where they stood may sleep through it; when none found moved at all, nothing is sorted again.
##
## Nothing is allocated a frame: the lists are one array of `CoverScript.BODIES` a view, sized when
## a view is added. Pure view: nothing here is the game's.

const CoverScript := preload("res://gameplay/feel/cover.gd")

## A bucket's side (px): a room is a few of them.
const BUCKET: float = 512.0
## A bucket no view's box shares.
const NONE: PackedInt32Array = []

## The bodies each view walks: view `v`'s from `v * CoverScript.BODIES`, `counts[v]` of them.
var bodies: PackedVector2Array = PackedVector2Array()
var counts: PackedInt32Array = PackedInt32Array()
## The views that walk a body this frame (`counts` above 0): the first `reached_count`, in the order
## first reached.
var reached: PackedInt32Array = PackedInt32Array()
var reached_count: int = 0

## Whether the last `sort` found other bodies, or other places of them, than the one before.
var moved: bool = true
## The lists of the `sort` before this one, while `moved` (else this one's are the same).
var _was_bodies: PackedVector2Array = PackedVector2Array()
var _was_counts: PackedInt32Array = PackedInt32Array()
var _was_reached: PackedInt32Array = PackedInt32Array()
var _was_reached_count: int = 0
## The bodies last sorted, and whether the boxes were laid since.
var _found: PackedVector2Array = PackedVector2Array()
var _found_count: int = -1
var _laid: bool = true

## Each view's walk box (`lows[v]` to `highs[v]`; none for a view with no cell).
var _lows: PackedVector2Array = PackedVector2Array()
var _highs: PackedVector2Array = PackedVector2Array()
## The views whose box shares each bucket, by the bucket's corner (`_key`).
var _buckets: Dictionary[Vector2i, PackedInt32Array] = {}


## The views' walk boxes, from `views` (Feel's rooms' views, by number), anew.
func lay(views: Array[CoverScript]) -> void:
	_buckets.clear()
	var size: int = views.size()
	if counts.size() != size:
		counts.resize(size)
		bodies.resize(size * CoverScript.BODIES)
		_was_counts.resize(size)
		_was_bodies.resize(size * CoverScript.BODIES)
		_was_reached.resize(size)
		_lows.resize(size)
		_highs.resize(size)
		reached.resize(size)
	# This frame's lists stay as they are: the next `sort` compares with them.
	_laid = true
	for v in size:
		var view: CoverScript = views[v]
		if view.layout == null or view.layout.cells.is_empty():
			continue
		_lows[v] = view.walk_low()
		_highs[v] = view.walk_high()
		var first: Vector2i = _key(_lows[v])
		var last: Vector2i = _key(_highs[v])
		for y in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var key := Vector2i(x, y)
				var list: PackedInt32Array = _buckets.get(key, PackedInt32Array())
				list.append(v)
				_buckets[key] = list


## The first `count` of `found` sorted to the views whose walk box holds them (into `bodies`, `counts`).
func sort(found: PackedVector2Array, count: int) -> void:
	moved = _laid or count != _found_count or found != _found
	if not moved:
		return
	_laid = false
	_found_count = count
	if _found.size() != found.size():
		_found.resize(found.size())
	for at in found.size():
		_found[at] = found[at]
	_keep_last()
	# Only the views reached when these lists were last written have a count (never every view's cleared).
	for at in reached_count:
		counts[reached[at]] = 0
	reached_count = 0
	for at in mini(count, found.size()):
		var body: Vector2 = found[at]
		var list: PackedInt32Array = _buckets.get(_key(body), NONE)
		for v in list:
			var low: Vector2 = _lows[v]
			var high: Vector2 = _highs[v]
			if body.x < low.x or body.y < low.y or body.x > high.x or body.y > high.y:
				continue
			var n: int = counts[v]
			if n == 0:
				reached[reached_count] = v
				reached_count += 1
			if n < CoverScript.BODIES:
				bodies[v * CoverScript.BODIES + n] = body
				counts[v] = n + 1


## Whether view `v` is reached by the same bodies, standing where they stood, as at the `sort` before.
func same_for(v: int) -> bool:
	if not moved:
		return true
	var count: int = counts[v]
	if count != _was_counts[v]:
		return false
	for at in range(v * CoverScript.BODIES, v * CoverScript.BODIES + count):
		if bodies[at] != _was_bodies[at]:
			return false
	return true


## The lists of the `sort` before this one (as `bodies` and `counts`; read only).
func was_bodies() -> PackedVector2Array:
	return _was_bodies if moved else bodies


func was_counts() -> PackedInt32Array:
	return _was_counts if moved else counts


## This frame's lists become last frame's, and those before are written over next.
func _keep_last() -> void:
	var older_bodies: PackedVector2Array = _was_bodies
	var older_counts: PackedInt32Array = _was_counts
	var older_reached: PackedInt32Array = _was_reached
	var older_count: int = _was_reached_count
	_was_bodies = bodies
	_was_counts = counts
	_was_reached = reached
	_was_reached_count = reached_count
	bodies = older_bodies
	counts = older_counts
	reached = older_reached
	reached_count = older_count


static func _key(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / BUCKET), floori(at.y / BUCKET))
