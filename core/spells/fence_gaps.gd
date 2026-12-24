class_name FenceGaps
extends RefCounted
## Which arcs of a fence cast against the wizards may be made (`SpellFences`): only those that leave
## everybody a way out, WAY pixels wide. Walls, pits and every arc, the wizards' own too, count as what
## shuts somebody in.
##
## What bounds the ground is kept as sets of things joined to each other (`_join`): the posts, and all
## walls and pits as one. An arc between two things of one set would close a ring, so it is not made;
## the shortest are made first, so what stays open is a ring's widest place. The arcs between wizards'
## own posts are made whatever they close, and may cross or pass a wall, so all of them count as walls. Never too narrow to walk
## through: such posts are WAY apart at least (`SpellFences._crowded`: one nearer to another is no post), and an
## arc that would pass another arc, a post or a wall nearer than that is not made either.
##
## Nothing here is state: every use fills it anew.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
## The way left open, pixels: a wizard walks through with room to spare.
const WAY: float = 40.0
## How far apart the spots along an arc are that are tested for a wall beside it.
const SPOT: float = 16.0
## What sorts after every arc, past the count of a list.
const LAST: int = 0x7FFFFFFFFFFFFFFF

const DERIVED: Array[StringName] = [&"_set_of", &"_walled", &"_kept", &"_kept_count", &"_waiting"]

## By post, the thing it is joined to (itself: the head of its set); the last is every wall.
var _set_of: PackedInt32Array = PackedInt32Array()
## By post, 1 for one within WAY of a wall.
var _walled: PackedByteArray = PackedByteArray()
## The arcs kept so far, and those to be tried, shortest first (their squared length in whole
## pixels over their key's place in the list).
var _kept: PackedInt64Array = PackedInt64Array()
var _kept_count: int = 0
var _waiting: PackedInt64Array = PackedInt64Array()


## Takes out of the first `count` of `keys` (older post x `key` + younger, sorted; they stay sorted)
## every arc with a post in `foe` that would leave no way out; returns how many stay. `at` is where each post is.
func sift(keys: PackedInt64Array, count: int, key: int, at: PackedVector2Array, foe: PackedByteArray, projectiles: ProjectilesScript) -> int:
	var posts: int = 0
	for n in count:
		posts = maxi(posts, keys[n] % key + 1)
	var wall: int = posts
	if _set_of.size() <= posts:
		_set_of.resize(posts + 1)
		_walled.resize(posts + 1)
	for i in posts + 1:
		_set_of[i] = i
	for i in posts:
		_walled[i] = 1 if projectiles.circle_blocked(at[i], WAY, true) else 0
		if _walled[i] != 0:
			_join(i, wall)
		for j in i:
			if at[i].distance_squared_to(at[j]) < WAY * WAY:
				_join(i, j)
	if _kept.size() < count:
		_kept.resize(maxi(count, _kept.size() * 2))
		_waiting.resize(_kept.size())
	_kept_count = 0
	_waiting.fill(LAST)
	var waiting: int = 0
	for n in count:
		@warning_ignore("integer_division")
		var a: int = keys[n] / key
		var b: int = keys[n] % key
		if foe[a] == 0 and foe[b] == 0:
			_join(a, wall)
			_join(b, wall)
			_kept[_kept_count] = keys[n]
			_kept_count += 1
		else:
			_waiting[waiting] = roundi(at[a].distance_squared_to(at[b])) * key + n
			waiting += 1
	_waiting.sort()
	for n in waiting:
		var arc: int = keys[_waiting[n] % key]
		if _leaves_way(arc, key, posts, at, projectiles):
			_kept[_kept_count] = arc
			_kept_count += 1
	for n in range(_kept_count, _kept.size()):
		_kept[n] = LAST
	_kept.sort()
	for n in _kept_count:
		keys[n] = _kept[n]
	return _kept_count


## True when the arc `arc` may be made, and then joins what it touches.
func _leaves_way(arc: int, key: int, posts: int, at: PackedVector2Array, projectiles: ProjectilesScript) -> bool:
	@warning_ignore("integer_division")
	var a: int = arc / key
	var b: int = arc % key
	if _head_of(a) == _head_of(b):
		return false
	var from: Vector2 = at[a]
	var to: Vector2 = at[b]
	for i in posts:
		if i != a and i != b and Geometry2D.get_closest_point_to_segment(at[i], from, to).distance_squared_to(at[i]) < WAY * WAY:
			return false
	for n in _kept_count:
		var other: int = _kept[n]
		@warning_ignore("integer_division")
		var c: int = other / key
		var d: int = other % key
		if c == a or c == b or d == a or d == b:
			continue
		if _gap(from, to, at[c], at[d]) < WAY:
			return false
	# A wall beside it, past where a post of it stands by one already.
	var length: float = from.distance_to(to)
	var a_walled: bool = _walled[a] != 0
	var b_walled: bool = _walled[b] != 0
	var along: float = SPOT
	while along < length:
		if projectiles.circle_blocked(from.lerp(to, along / length), WAY, true):
			if not (a_walled and along <= WAY) and not (b_walled and length - along <= WAY):
				return false
		along += SPOT
	_join(a, b)
	return true


## The least way between two lines: none where they cross, else from an end of one to the other.
static func _gap(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
		return 0.0
	var near: float = Geometry2D.get_closest_point_to_segment(a, c, d).distance_to(a)
	near = minf(near, Geometry2D.get_closest_point_to_segment(b, c, d).distance_to(b))
	near = minf(near, Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c))
	return minf(near, Geometry2D.get_closest_point_to_segment(d, a, b).distance_to(d))


func _head_of(thing: int) -> int:
	var head: int = thing
	while _set_of[head] != head:
		_set_of[head] = _set_of[_set_of[head]]
		head = _set_of[head]
	return head


func _join(one: int, other: int) -> void:
	_set_of[_head_of(one)] = _head_of(other)
