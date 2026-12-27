extends RefCounted
## Light blocked (docs/milestones/atmosphere.md, C): the boxes that stop spell light, worked out from
## the room and the props in it and handed to the spell light (`SpellLight.set_blockers`), which
## lights every light by them (grid lighting, `light_grid.gd`, and its native mirror); the spell light knows nothing of rooms or props,
## and this knows nothing of how light is drawn. View only: it reads the room's layout and the
## bodies once a frame, and changes nothing.
##
## - **Standing walls:** the room's walls that stand inside it (a sarcophagus, a low wall of bones,
##   an old room's pillar walls), read from its layout as it is built (`use_walls`, from Flow's
##   `room_built`). A wall joined to the room's outer edge through other walls (a floating room's
##   void, a tiled room's outer walls: `standing`) is no blocker: light is never drawn past it, and a
##   floating slab's wavy edge would only cut the pools along it.
## - **Props that block light:** a prop whose data says so (`PropBase.blocks_light`: the crypt's
##   pillars) blocks by the ground it stands on (its `Footprint` box) while that blocks the bodies
##   that walk (its state's `blocks`), and has a column drawn over it: its hurt box, the shaft, lit as
##   the floor in front of its base (`lit_as`). Found each frame in the actor table, so a body
##   made again from a snapshot is found as any other. One that holds back less than all of a light
##   (`PropBase.light_held`) throws a shadow only so dark.
## - **Smooth:** a prop's box comes with the room at full strength, and when it stops blocking (a
##   pillar crumbles into rubble) its strength eases to nothing over FADE_SECONDS and its column
##   shrinks down to its base with it, so the light comes back over the rubble a band at a time as
##   the shaft falls, never in one jump.
##
## Up to MAX boxes (LightGrid.BLOCKERS_MOST, its kernel's checked against it), the walls first; any past it are left out (every
## room's are counted by a test). `lit_as` and `shade_between` are the pick the grid lights by (for
## the bodies' shadows and the tests).

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const BodyFactsScript := preload("res://gameplay/feel/body_facts.gd")

## The most boxes (the grid's kernel's too: `LG_BLOCKERS_MOST`, native/src/light_grid.cpp).
const MAX: int = 32
## How long a prop's box takes to ease out once it stops blocking (s): about its crumble's strip
## (the crypt pillar's rubble is 9 frames at 12 a second).
const FADE_SECONDS: float = 0.6
## How near two walls are to count as joined (px).
const JOIN: float = 0.5
## The side of the squares the walls are sorted into to find those that touch (px, `standing`).
const SQUARE: float = 512.0
## Below this strength a box is gone.
const OUT: float = 0.002

## The boxes this frame, `count` of them (MAX each, made once): a base as x0, y0, x1, y1, and the
## column over it as x0, top, x1 and its strength (a top at y0: no column). Read only.
var boxes: PackedVector4Array = PackedVector4Array()
var bodies: PackedVector4Array = PackedVector4Array()
var count: int = 0
## The room's standing walls (`use_walls`), worked out when first read after it (a biome hands its
## world's walls over again with each piece it lays, all in one frame: worked out each time, that was
## a few hundred milliseconds at a run's start on the web, #972). Read only.
var walls: Array[Rect2]:
	get:
		if _walls_stale:
			_walls_stale = false
			_walls = standing(_wall_rects)
			_wall_rects = []
		return _walls
var _walls: Array[Rect2] = []
## The walls `use_walls` was last handed (a copy), while `walls` is not worked out from them yet.
var _wall_rects: Array[Rect2] = []
var _walls_stale: bool = false
## Each actor's prop box as drawn: its strength (-1: not a prop that blocks light), and its base and
## full column (x0, top, x1) as last seen. Read only.
var strength: PackedFloat32Array = PackedFloat32Array()
var _base: PackedVector4Array = PackedVector4Array()
var _column: PackedVector3Array = PackedVector3Array()
## How much of a light each holds back (`PropBase.light_held`).
var _held: PackedFloat32Array = PackedFloat32Array()
## Where each prop's feet stood when its base and column were worked out (`step`).
var _feet: PackedVector2Array = PackedVector2Array()
## Each kept base's body size (its row's `size`): `Actor.set_size` scales a footprint in play, so a
## kept base is worked out again when it changed.
var _size: PackedFloat32Array = PackedFloat32Array()
## Whose each slot is: the actor's key (`Actors.key_of`: its id and birth, so a new body under an old
## id starts afresh) and its node's instance (a body made again from a snapshot takes its state as it
## rests, never easing to it).
var _key: PackedInt64Array = PackedInt64Array()
var _node: PackedInt64Array = PackedInt64Array()
## The props seen this step and the step before (ids; swapped each step), and the open ids' buffer.
var _props: PackedInt32Array = PackedInt32Array()
var _prev: PackedInt32Array = PackedInt32Array()
var _prop_count: int = 0
var _ids: PackedInt32Array = PackedInt32Array()
## No table's nodes (an empty list, made once).
var _ids_none: PackedInt64Array = PackedInt64Array()
## The step each actor's prop was last seen in, and the steps so far.
var _seen: PackedInt32Array = PackedInt32Array()
var _steps: int = 0
## The boxes changed since they were last handed over (`step`); every strength to be taken as it
## rests at the next step (`refresh`); and Feel's clock at the last step.
var _dirty: bool = true
var _snap: bool = false
var _last: float = -1.0
## Which bodies are props that block light (`is_blocker`), kept a node (the performance pass of
## 2026-12-14): a frame passes every other body near the views with two array reads. A test sets
## `asks_every_frame` to ask each body's node every frame, as before, to compare the two.
var _blockers: BodyFactsScript = BodyFactsScript.new(is_blocker)
var asks_every_frame: bool = false
## How much of the whole layer blocks (0 to 1; the "Shadows" setting easing it in or out, Spectacle):
## every box's strength times this, a prop's column coming down with it. Set by `set_share`.
var share: float = 1.0


func _init() -> void:
	boxes.resize(MAX)
	bodies.resize(MAX)
	strength.resize(ActorsScript.ACTORS)
	strength.fill(-1.0)
	_base.resize(ActorsScript.ACTORS)
	_column.resize(ActorsScript.ACTORS)
	_held.resize(ActorsScript.ACTORS)
	_feet.resize(ActorsScript.ACTORS)
	_size.resize(ActorsScript.ACTORS)
	_key.resize(ActorsScript.ACTORS)
	_node.resize(ActorsScript.ACTORS)
	_seen.resize(ActorsScript.ACTORS)
	_seen.fill(-1)
	_props.resize(MAX)
	_prev.resize(MAX)


## The whole layer's share (`share`): the boxes are written again at the next step when it changed.
func set_share(next: float) -> void:
	next = clampf(next, 0.0, 1.0)
	if next != share:
		share = next
		_dirty = true


## A room was laid out: its walls (`RoomPlaces.wall_rects` of its layout, room pixels), of which the
## standing ones block light from now on. Its props are found as they come (`step`).
func use_walls(rects: Array[Rect2]) -> void:
	_wall_rects = rects.duplicate()
	_walls_stale = true
	# The last room's props are forgotten: the new room's come as they stand.
	strength.fill(-1.0)
	_prop_count = 0
	_dirty = true


## The boxes are handed over again at the next step, each prop's as it stands (a spell light made
## anew: what crumbled while it was off is rubble already, never a shadow fading over it).
func refresh() -> void:
	_dirty = true
	_snap = true


## The walls of `rects` that stand inside the room: those not joined to the edge of the box round
## them all through walls that touch (within JOIN). Made each call (once a room: `walls`).
static func standing(rects: Array[Rect2]) -> Array[Rect2]:
	var found: Array[Rect2] = []
	if rects.is_empty():
		return found
	var room: Rect2 = rects[0]
	for rect in rects:
		room = room.merge(rect)
	var edge := PackedByteArray()
	edge.resize(rects.size())
	var reach: Array[int] = []
	for i in rects.size():
		var rect: Rect2 = rects[i]
		if rect.position.x <= room.position.x + JOIN or rect.position.y <= room.position.y + JOIN or rect.end.x >= room.end.x - JOIN or rect.end.y >= room.end.y - JOIN:
			edge[i] = 1
			reach.append(i)
	# The walls not joined yet, by the squares they meet: a joined one asks its own squares only, and those it
	# joins leave them, so a world of four places takes milliseconds, not a second (the web, 2026-12-26).
	var columns: int = floori(room.size.x / SQUARE) + 1
	var rows: int = floori(room.size.y / SQUARE) + 1
	var squares: Array[PackedInt32Array] = []
	squares.resize(columns * rows)
	for i in rects.size():
		if edge[i] == 0:
			var met: Rect2i = _squares_of(rects[i], room.position, columns, rows)
			for y in range(met.position.y, met.end.y):
				for x in range(met.position.x, met.end.x):
					squares[y * columns + x].append(i)
	while not reach.is_empty():
		var near: Rect2 = rects[reach.pop_back()].grow(JOIN)
		var met: Rect2i = _squares_of(near, room.position, columns, rows)
		for y in range(met.position.y, met.end.y):
			for x in range(met.position.x, met.end.x):
				var left := PackedInt32Array()
				for j: int in squares[y * columns + x]:
					if edge[j] != 0:
						continue
					if near.intersects(rects[j]):
						edge[j] = 1
						reach.append(j)
					else:
						left.append(j)
				squares[y * columns + x] = left
	for i in rects.size():
		if edge[i] == 0:
			found.append(rects[i])
	return found


## The squares (SQUARE a side from `origin`, `columns` by `rows`) that `rect` meets (end exclusive).
static func _squares_of(rect: Rect2, origin: Vector2, columns: int, rows: int) -> Rect2i:
	var first := Vector2i(clampi(floori((rect.position.x - origin.x) / SQUARE), 0, columns - 1), clampi(floori((rect.position.y - origin.y) / SQUARE), 0, rows - 1))
	var last := Vector2i(clampi(floori((rect.end.x - origin.x) / SQUARE), 0, columns - 1), clampi(floori((rect.end.y - origin.y) / SQUARE), 0, rows - 1))
	return Rect2i(first, last - first + Vector2i.ONE)


## Once a frame at Feel's clock `now` (real seconds): the props that block light read from `table`
## (the actor table; null: none), their strengths eased, and the boxes written. Returns whether they
## changed since they were last handed over (then hand `boxes`, `bodies` and `count` on). With `near`
## only its bodies are read (Feel's: the bodies near the views, `near_bodies.gd`), so the props of
## rooms far out of view never take the MAX boxes; a prop gone from it comes back as it stands.
func step(actor_table: ActorsScript, now: float, near: NearBodiesScript = null) -> bool:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	var delta: float = clampf(now - _last, 0.0, 0.25) if _last >= 0.0 else 0.0
	_last = now
	var most: float = delta / FADE_SECONDS
	_steps += 1
	# Last step's props are `_prev` now; this step's are written into `_props`.
	var swap: PackedInt32Array = _prev
	_prev = _props
	_props = swap
	var before: int = _prop_count
	var seen: int = 0
	var ids: PackedInt32Array = near.ids if near != null else _ids
	var open: int = (near.count if near != null else table.open_ids(_ids)) if table != null else 0
	var nodes: PackedInt64Array = table.nodes() if table != null else _ids_none
	for at in open:
		var id: int = ids[at]
		var body: Actor = null
		if asks_every_frame:
			body = table.node_of(id) as Actor
			if body == null or not is_blocker(body):
				continue
		else:
			var node: int = nodes[id] if table.is_open(id) else 0
			if not _blockers.of(id, node):
				continue
			body = instance_from_id(node) as Actor
		if body == null or not body.is_inside_tree():
			continue
		if seen >= MAX:
			break
		# Where it is drawn (between its last two ticks, core/actors/drawn_places.gd).
		var feet: Vector2 = table.place_of(body)
		var node: int = body.get_instance_id()
		var base: Vector4
		var column: Vector3
		var size: float = body.seen.size
		if not asks_every_frame and not _snap and strength[id] >= 0.0 and _node[id] == node and _feet[id] == feet and _size[id] == size:
			# Its base and column as last worked out: a prop's footprint and its art's box are its
			# data's, set as it is made, so they follow its feet and its size alone (the performance
			# pass of 2026-12-14: a crypt's pillars stand still; `Actor.set_size` scales a footprint).
			base = _base[id]
			column = _column[id]
		else:
			var box: Rect2 = body.seen.foot_box_at(feet)
			base = Vector4(box.position.x, box.position.y, box.end.x, box.end.y)
			column = column_of_prop(body.prop, feet, base)
		var want: float = 1.0 if body.seen.foot_solid() else 0.0
		var key: int = table.key_of(id)
		var now_strength: float = strength[id]
		if now_strength < 0.0 or _key[id] != key or _node[id] != node or _snap:
			# Come with the room, a new body under an old id, a body made again from a snapshot, or
			# the light made anew: as it stands, no ease.
			if now_strength != want:
				_dirty = true
			now_strength = want
		elif now_strength != want:
			now_strength = move_toward(now_strength, want, most)
			_dirty = true
		if base != _base[id] or column != _column[id]:
			_dirty = true
		strength[id] = now_strength
		_base[id] = base
		_column[id] = column
		_held[id] = body.prop.light_held
		_feet[id] = feet
		_size[id] = size
		_key[id] = key
		_node[id] = node
		_seen[id] = _steps
		if seen >= before or _prev[seen] != id:
			_dirty = true
		_props[seen] = id
		seen += 1
	# A prop gone from the table (a room left, a body freed) is forgotten: it comes again as new.
	for at in before:
		var gone: int = _prev[at]
		if _seen[gone] != _steps:
			strength[gone] = -1.0
			_dirty = true
	_prop_count = seen
	_snap = false
	if not _dirty:
		return false
	_dirty = false
	_write()
	return true


## True when `body` is a prop that blocks light: its data says so (`PropBase.blocks_light`), it has
## a footprint and no mover. Fixed once the body is set up (`BodyFacts`).
static func is_blocker(body: Actor) -> bool:
	return body.prop != null and body.prop.blocks_light and not body.seen.has_mover and body.seen.has_footprint


## The column drawn over a prop's base at `feet` (x0, top, x1): its art's box (`PropBase.shaft_size`,
## `shaft_offset`), else its hurt shape's, never narrower or lower than the base.
static func column_of_prop(prop: PropBase, feet: Vector2, base: Vector4) -> Vector3:
	var size: Vector2 = prop.shaft_size if prop.shaft_size != Vector2.ZERO else prop.size
	var half: Vector2 = size * 0.5 if size != Vector2.ZERO else Vector2(prop.radius, prop.radius)
	var centre: Vector2 = feet + (prop.shaft_offset if prop.shaft_size != Vector2.ZERO else prop.offset)
	var top: float = minf(centre.y - half.y, base.y)
	return Vector3(minf(centre.x - half.x, base.x), top, maxf(centre.x + half.x, base.z))


## Write the boxes: the standing walls, then each prop seen with any strength left, its column's top
## coming down to its base as its strength goes.
func _write() -> void:
	count = 0
	if share <= OUT:
		return
	for wall in walls:
		if count >= MAX:
			return
		boxes[count] = Vector4(wall.position.x, wall.position.y, wall.end.x, wall.end.y)
		bodies[count] = Vector4(wall.position.x, wall.position.y, wall.end.x, share)
		count += 1
	for at in _prop_count:
		var id: int = _props[at]
		var left: float = strength[id] * share
		if left <= OUT or count >= MAX:
			continue
		var base: Vector4 = _base[id]
		var column: Vector3 = _column[id]
		boxes[count] = base
		bodies[count] = Vector4(column.x, lerpf(base.y, column.y, left), column.z, left * _held[id])
		count += 1


# --- The pick the grid lights by (light_grid.gd; native/src/light_grid.cpp mirrors it) -----------

## Where `p` is lit as: just in front of the base of the first box whose column holds it, else
## itself.
static func lit_as(p: Vector2, box_list: PackedVector4Array, body_list: PackedVector4Array, n: int) -> Vector2:
	var k: int = column_of(p, box_list, body_list, n)
	return Vector2(p.x, box_list[k].w + 0.5) if k >= 0 else p


## The first box whose column holds `p` (-1: none).
static func column_of(p: Vector2, box_list: PackedVector4Array, body_list: PackedVector4Array, n: int) -> int:
	for k in mini(n, MAX):
		var box: Vector4 = box_list[k]
		var body: Vector4 = body_list[k]
		if body.w > 0.0 and body.y < box.y and p.x >= body.x and p.x <= body.z and p.y >= body.y and p.y <= box.w:
			return k
	return -1


## How much of a light at `l` (where it is lit from: `lit_as` its middle) is blocked on its way to the
## pixel `p` (0 to 1; every box counted as near): the strongest box
## the way crosses that holds neither end. A pixel in a column is lit as the floor in front of its
## base, and its own box blocks only a light behind it (past its base's back edge); a point that is
## `on_floor` (a body's feet) is never in a column, whatever is drawn over it.
## Only the boxes whose bits are set in `near_bits` are tested (the shader's `near`; -1: every one).
static func shade_between(p: Vector2, l: Vector2, box_list: PackedVector4Array, body_list: PackedVector4Array, n: int, on_floor: bool = false, near_bits: int = -1) -> float:
	var shade: float = 0.0
	var own: int = -1 if on_floor else column_of(p, box_list, body_list, n)
	var at: Vector2 = p
	if own >= 0:
		at = Vector2(p.x, box_list[own].w + 0.5)
		if l.y < box_list[own].y:
			shade = body_list[own].w
	for k in mini(n, MAX):
		if k == own or (near_bits >> k) & 1 == 0:
			continue
		var box: Vector4 = box_list[k]
		var share: float = body_list[k].w
		if share <= shade or _box_holds(box, at) or _box_holds(box, l):
			continue
		if _crosses(at, l, box):
			shade = share
	return shade


## This frame's boxes' `shade_between` from a point on the floor at `p` (a body's feet: behind a
## pillar is behind it, though its shaft is drawn there) to a light standing on the floor at `from`
## (a spot row's ground: its middle, or a carried light's body's feet), testing only the boxes
## `near_bits` names (`near` of the light, worked out once a frame; -1 every one): the bodies'
## shadows ask it.
func shade_from(p: Vector2, from: Vector2, near_bits: int = -1) -> float:
	if count == 0:
		return 0.0
	return shade_between(p, from, boxes, bodies, count, true, near_bits)


## The boxes (with their columns) that come within `reach` of `at`, a bit each (the shader's `near`):
## 0 for a light no box comes near, which is never blocked.
func near(at: Vector2, reach: float) -> int:
	var bits: int = 0
	for k in count:
		var box: Vector4 = boxes[k]
		var body: Vector4 = bodies[k]
		if minf(box.x, body.x) <= at.x + reach and maxf(box.z, body.z) >= at.x - reach and minf(box.y, body.y) <= at.y + reach and box.w >= at.y - reach:
			bits |= 1 << k
	return bits


static func _box_holds(box: Vector4, p: Vector2) -> bool:
	return p.x >= box.x and p.x <= box.z and p.y >= box.y and p.y <= box.w


## Whether the way from `a` to `b` crosses `box` (the slab test, as the shader's `crosses`).
static func _crosses(a: Vector2, b: Vector2, box: Vector4) -> bool:
	var d: Vector2 = b - a
	var t0: float = 0.0
	var t1: float = 1.0
	for axis in 2:
		var from: float = a.x if axis == 0 else a.y
		var way: float = d.x if axis == 0 else d.y
		var low: float = box.x if axis == 0 else box.y
		var high: float = box.z if axis == 0 else box.w
		if absf(way) < 0.0001:
			if from < low or from > high:
				return false
		else:
			var ta: float = (low - from) / way
			var tb: float = (high - from) / way
			t0 = maxf(t0, minf(ta, tb))
			t1 = minf(t1, maxf(ta, tb))
			if t0 > t1:
				return false
	return true
