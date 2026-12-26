extends Node2D
## The long shades of what stands in a low light and changes (`CastShade`; the castle gardens' hedges, which
## the Shears cuts low), in every room that names no light of its own (`RoomBase.shade_light`: lit_shades.gd's): all of them one shape, drawn in one call under the cover, the floor's marks and
## every body. It is worked out again only when a shade came, went, moved or changed its height
## (`CastShade.changes`), so a frame in which nothing changes costs one comparison.
##
## **No darker where two meet:** hedges stand in rows, and a shade over another would darken the ground
## twice. Each shade is a box of ground swept along the sun's way: at any height of the picture it runs from
## a left edge to a right one, and every slanted edge has the sun's own slope. So the picture is cut into
## bands at each edge's end and wherever a slanted edge crosses an upright one; within a band no two edges
## cross, and what overlaps there is joined into one piece (`pieces`).
##
## **It falls on the floor alone:** a shade ends where the floor under its thing does (`edges`), or it would lie
## on the void.
##
## The sun and the shade's colour are those of the shades baked into the gardens' floors
## (`tools/gardens_lying_art.py`, held equal by its test). Pure view.

const LitShadesScript := preload("res://gameplay/feel/lit_shades.gd")
const VoidEdgesScript := preload("res://gameplay/feel/void_edges.gd")
## How far a shade reaches for each pixel its thing is high, east and south.
const SUN: Vector2 = Vector2(1.5, 0.5)
const COLOUR: Color = Color8(6, 10, 30, 130)
## Edges nearer than this (px) are one.
const SAME: float = 0.001

## What is drawn: four corners a piece, in the world. Read only.
var drawn: PackedVector2Array = PackedVector2Array()
## Where the floors end (null: they never do).
var edges: VoidEdgesScript = null
## The shades of the rooms with a light of their own, stepped before these (null: no room has one).
var lit: LitShadesScript = null
var _seen: int = -1
var _laid: int = -1
## Where the floor ends for each ground asked of since a piece was last laid (`VoidEdges.floor_end`).
var _ends: Dictionary[Rect2, Vector2] = {}


func _init(z: int = 0) -> void:
	z_index = z


## Once a frame: the shape worked out again if a shade or a floor changed.
func step() -> void:
	var laid: int = edges.laid if edges != null else 0
	var changes: int = lit.plain_changes if lit != null else CastShade.changes
	if (changes == _seen and laid == _laid) or not is_inside_tree():
		return
	_seen = changes
	if laid != _laid:
		_laid = laid
		_ends.clear()
	var grounds: Array[Rect2] = []
	var heights := PackedFloat32Array()
	var ends := PackedVector2Array()
	for node: Node in get_tree().get_nodes_in_group(CastShade.GROUP):
		var shade := node as CastShade
		if shade != null and shade.height > 0.0 and shade.is_visible_in_tree() and (lit == null or lit.rooms.room_at(shade.global_position) == null):
			var ground: Rect2 = shade.world_ground()
			if edges != null and not _ends.has(ground):
				_ends[ground] = edges.floor_end(ground)
			grounds.append(ground)
			ends.append(_ends.get(ground, Vector2.INF))
			heights.append(shade.height)
	drawn = pieces(grounds, heights, ends)
	queue_redraw()


func _draw() -> void:
	if drawn.is_empty():
		return
	var indices := PackedInt32Array()
	for at in range(0, drawn.size(), 4):
		indices.append_array([at, at + 1, at + 2, at, at + 2, at + 3])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, drawn, PackedColorArray([COLOUR]))


## The shades of things `heights` high on `grounds`, whose floors end at `ends` (empty: nowhere), as pieces that
## never overlap: four corners each, clockwise.
static func pieces(grounds: Array[Rect2], heights: PackedFloat32Array, ends: PackedVector2Array = PackedVector2Array()) -> PackedVector2Array:
	var found := PackedVector2Array()
	if ends.is_empty():
		ends.resize(grounds.size())
		ends.fill(Vector2.INF)
	for group in _touching(grounds, heights):
		_cut(group, grounds, heights, ends, found)
	return found


## The box round the shade of a thing `height` high on `ground`.
static func reach(ground: Rect2, height: float) -> Rect2:
	return Rect2(ground.position, ground.size + SUN * height)


## The things whose shades may meet, together: a change in one group leaves the rest's bands as they are.
static func _touching(grounds: Array[Rect2], heights: PackedFloat32Array) -> Array[PackedInt32Array]:
	var groups: Array[PackedInt32Array] = []
	var boxes: Array[Rect2] = []
	for i in grounds.size():
		var mine := PackedInt32Array([i])
		var box: Rect2 = reach(grounds[i], heights[i])
		var at: int = 0
		while at < groups.size():
			if box.intersects(boxes[at], true):
				# Joined, it may reach one it did not before: looked through again.
				mine.append_array(groups[at])
				box = box.merge(boxes[at])
				groups.remove_at(at)
				boxes.remove_at(at)
				at = 0
			else:
				at += 1
		groups.append(mine)
		boxes.append(box)
	return groups


## Where the shade of `ground`, `height` high, begins and ends `y` down the picture, its floor ending at `edge`.
static func _span(ground: Rect2, height: float, edge: float, y: float) -> Vector2:
	var slope: float = SUN.x / SUN.y
	return Vector2(ground.position.x + maxf(0.0, y - ground.end.y) * slope, minf(edge, ground.end.x + minf(y - ground.position.y, SUN.y * height) * slope))


## The shades of `group` cut into bands and joined within each, added to `found`.
static func _cut(group: PackedInt32Array, grounds: Array[Rect2], heights: PackedFloat32Array, ends: PackedVector2Array, found: PackedVector2Array) -> void:
	var slope: float = SUN.x / SUN.y
	var sides: Dictionary[float, bool] = {}
	for i in group:
		sides[grounds[i].position.x] = true
		sides[minf(ends[i].x, grounds[i].end.x + SUN.x * heights[i])] = true
	var uprights: Array[float] = sides.keys()
	var cuts := PackedFloat32Array()
	for i in group:
		var ground: Rect2 = grounds[i]
		var down: float = SUN.y * heights[i]
		cuts.append_array([ground.position.y, ground.position.y + down, ground.end.y, minf(ends[i].y, ground.end.y + down)])
		for x in uprights:
			# Its slanted edges: the right one from its top right corner, the left one from its bottom left.
			for corner: Vector2 in [Vector2(ground.end.x, ground.position.y), Vector2(ground.position.x, ground.end.y)]:
				var over: float = (x - corner.x) / slope
				if over > 0.0 and over < down:
					cuts.append(corner.y + over)
	cuts.sort()
	# Those that begin further down wait (`waiting`), those that ended are let go: a band looks only at its own.
	var waiting: Array[int] = []
	waiting.assign(group)
	waiting.sort_custom(func(a: int, b: int) -> bool: return grounds[a].position.y > grounds[b].position.y)
	var here := PackedInt32Array()
	for n in range(1, cuts.size()):
		var top: float = cuts[n - 1]
		var bottom: float = cuts[n]
		if bottom - top < SAME:
			continue
		var middle: float = (top + bottom) * 0.5
		while not waiting.is_empty() and grounds[waiting.back()].position.y < middle:
			here.append(waiting.pop_back())
		for at in range(here.size() - 1, -1, -1):
			if minf(ends[here[at]].y, grounds[here[at]].end.y + SUN.y * heights[here[at]]) <= middle:
				here.remove_at(at)
		_join(here, grounds, heights, ends, top, bottom, found)


## The shades of `group`, all of which reach over the band from `top` to `bottom`, where
## no two edges cross: joined where they meet, added to `found`.
static func _join(group: PackedInt32Array, grounds: Array[Rect2], heights: PackedFloat32Array, ends: PackedVector2Array, top: float, bottom: float, found: PackedVector2Array) -> void:
	var middle: float = (top + bottom) * 0.5
	var spans: Array[Vector3] = []
	for i in group:
		var span: Vector2 = _span(grounds[i], heights[i], ends[i].x, middle)
		# Past the floor's edge there is none left of it.
		if span.x < span.y:
			spans.append(Vector3(span.x, span.y, i))
	spans.sort()
	var at: int = 0
	while at < spans.size():
		var left: Vector3 = spans[at]
		var right: Vector3 = left
		at += 1
		while at < spans.size() and spans[at].x <= right.y + SAME:
			if spans[at].y > right.y:
				right = spans[at]
			at += 1
		var from: int = int(left.z)
		var to: int = int(right.z)
		found.append_array([
			Vector2(_span(grounds[from], heights[from], ends[from].x, top).x, top), Vector2(_span(grounds[to], heights[to], ends[to].x, top).y, top),
			Vector2(_span(grounds[to], heights[to], ends[to].x, bottom).y, bottom), Vector2(_span(grounds[from], heights[from], ends[from].x, bottom).x, bottom),
		])
