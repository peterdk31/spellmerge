extends Node2D
## A thread between two bodies: from each body that is tied to another (`BodyView.tied_to`: an add that
## lends its caller an element or holds it, graveyard GY11, GY12) to the one it is tied to, so players
## see which to break. The owner, 2026-12-22.
##
## - **Its colour** is the element's it lends (its tint), else pale (HOLD_COLOR: it only holds).
## - **Not a beam** (nobody may dodge it): one dim pixel with a faint glow, hanging slack and swaying,
##   with no hot core, on the floor under the bodies; small beads run along it to the one tied to.
## - **Smooth** (docs/STYLE.md): it grows out from the tied body over GROW_TIME, and as that body falls
##   or is let go it snaps there and is drawn in to the other over SNAP_TIME, its slack whipping. One
##   whose far body goes too fades where it lay. A body that fades away to elsewhere (`FadeAway`)
##   takes its threads with it, and brings them back.
##
## View only: it reads the bodies' view rows, once a frame, so a snapshot restored shows its threads by
## itself. A child of Feel, top level (world space). Allocates only when more threads show than ever before.

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const ELEMENT_FOLDER: StringName = &"spells"
## On the floor, over its marks, under every body.
const Z: int = RoomBase.FLOOR_Z + 1
const GROW_TIME: float = 0.5
const SNAP_TIME: float = 0.45
## A thread's points, how far its middle hangs down and sways aside (pixels), and how fast.
const POINTS: int = 25
const SLACK: float = 9.0
const SWAY: float = 3.5
const SWAY_RATE: float = 1.4
## How far its slack whips as it snaps, times SWAY, and how far through its sway (radians).
const WHIP: float = 3.0
const WHIP_TURN: float = 6.0
const LINE_ALPHA: float = 0.75
const GLOW_ALPHA: float = 0.16
const GLOW_WIDTH: float = 4.0
## The beads: pixels between two, their pixels a second, their side and alpha.
const BEAD_GAP: float = 34.0
const BEAD_SPEED: float = 26.0
const BEAD: float = 2.0
const BEAD_ALPHA: float = 0.9
## Its colour goes to a new one by this share of the way a second.
const TINT_RATE: float = 8.0
const HOLD_COLOR: Color = Color("d4d0e0")

## Whose bodies are read (Feel's, once a frame), and where the element cards are.
var registry: RegistryScript = null

## How many threads show, and each one's: the tied body and the one it is tied to (actor ids), its
## ends as last seen, how clear the fainter of the two is (`BodyView.fade_shown`), its colour, how much of it has grown and how far it has snapped (0: whole).
var count: int = 0
var _from: PackedInt32Array = PackedInt32Array()
var _to: PackedInt32Array = PackedInt32Array()
## The far body itself (its instance id): an actor id is handed on once its body is gone.
var _to_body: PackedInt64Array = PackedInt64Array()
var _start: PackedVector2Array = PackedVector2Array()
var _end: PackedVector2Array = PackedVector2Array()
var _clear: PackedFloat32Array = PackedFloat32Array()
var _color: PackedColorArray = PackedColorArray()
var _grown: PackedFloat32Array = PackedFloat32Array()
var _snapped: PackedFloat32Array = PackedFloat32Array()
var _seen: PackedByteArray = PackedByteArray()
var _clock: float = 0.0
## Scratch: one thread's points.
var _points: PackedVector2Array = PackedVector2Array()
## The colour of each element asked for.
var _tints: Dictionary[StringName, Color] = {}


func _init() -> void:
	_points.resize(POINTS)


func _ready() -> void:
	top_level = true
	z_index = Z


## Once a frame, `delta` real seconds on: the ties of the bodies `near` (their view `table`; null: none).
func step(delta: float, table: ActorsView, near: NearBodiesScript) -> void:
	_clock += delta
	for i in count:
		_seen[i] = 0
	if table != null:
		for n in near.mover_count:
			_tie(near.movers[n], table, delta)
		# One whose tied body is far out of every view hangs on all the same.
		for at in count:
			if _seen[at] == 0 and _snapped[at] <= 0.0:
				_tie(_from[at], table, delta)
	var i: int = 0
	while i < count:
		if _seen[i] != 0:
			_grown[i] = minf(_grown[i] + delta / GROW_TIME, 1.0)
		else:
			_snapped[i] += delta / SNAP_TIME
			var other := table.node_of(_to[i]) as Actor if table != null else null
			if other != null and other.get_instance_id() == _to_body[i] and not other.seen.is_dying():
				_end[i] = _middle_of(other)
				_clear[i] = minf(_clear[i], other.seen.fade_shown())
		if _snapped[i] >= 1.0:
			_drop(i)
			continue
		i += 1
	if count > 0 or visible:
		queue_redraw()
	visible = count > 0


## Every thread gone at once (a new room).
func clear() -> void:
	count = 0
	queue_redraw()


## The thread from the body `id`: how much of it shows (0: none), and its colour, for tests.
func shown_of(id: int) -> float:
	var at: int = _find(id, false)
	return _grown[at] * (1.0 - _snapped[at]) * _clear[at] if at >= 0 else 0.0


## The point `along` (0 to 1) the thread from the body `id`, for tests; INF with none.
func point_of(id: int, along: float) -> Vector2:
	var at: int = _find(id, false)
	return _at(at, along) if at >= 0 else Vector2.INF


func color_of(id: int) -> Color:
	var at: int = _find(id, false)
	return _color[at] if at >= 0 else Color.TRANSPARENT


## The thread of the body `id`, when it is tied to one: made, or moved on to where the two are now.
func _tie(id: int, table: ActorsView, delta: float) -> void:
	var body := table.node_of(id) as Actor
	if body == null or body.seen.tied_to() == ActorsScript.NONE or body.seen.is_dying():
		return
	var other := table.node_of(body.seen.tied_to()) as Actor
	if other == null or other.seen.is_dying():
		return
	var tint: Color = _tint_of(body.seen.tied_element())
	var at: int = _find(id, true)
	if at < 0 or _to_body[at] != other.get_instance_id():
		at = _add(id, body.seen.tied_to(), other.get_instance_id(), tint)
	_seen[at] = 1
	_start[at] = _middle_of(body)
	_end[at] = _middle_of(other)
	_clear[at] = minf(body.seen.fade_shown(), other.seen.fade_shown())
	_color[at] = _color[at].lerp(tint, minf(delta * TINT_RATE, 1.0))


## The thread from the body `id`, or -1; with `whole`, only one that has not snapped.
func _find(id: int, whole: bool) -> int:
	for i in count:
		if _from[i] == id and (not whole or _snapped[i] <= 0.0):
			return i
	return -1


func _add(from: int, to: int, to_body: int, color: Color) -> int:
	if count == _from.size():
		for column: Variant in [_from, _to, _to_body, _start, _end, _clear, _color, _grown, _snapped, _seen]:
			column.resize(count + 8)
	_from[count] = from
	_to[count] = to
	_to_body[count] = to_body
	_clear[count] = 1.0
	_color[count] = color
	_grown[count] = 0.0
	_snapped[count] = 0.0
	count += 1
	return count - 1


func _drop(i: int) -> void:
	count -= 1
	_from[i] = _from[count]
	_to[i] = _to[count]
	_to_body[i] = _to_body[count]
	_start[i] = _start[count]
	_end[i] = _end[count]
	_clear[i] = _clear[count]
	_color[i] = _color[count]
	_grown[i] = _grown[count]
	_snapped[i] = _snapped[count]
	_seen[i] = _seen[count]


## The middle of `body` as drawn: its hurt shape's, or its feet with none.
static func _middle_of(body: Actor) -> Vector2:
	var reach: float = body.seen.hurt_radius()
	return BodyView.drawn_of(body) - Vector2(0.0, body.seen.hurt_top() - reach if reach >= 0.0 else 0.0)


func _tint_of(element: StringName) -> Color:
	if element == &"":
		return HOLD_COLOR
	if not _tints.has(element):
		var card := registry.get_resource(ELEMENT_FOLDER, element) as ElementBase if registry != null else null
		_tints[element] = card.status_look()[ElementBase.STATUS_LOOK_TINT] as Color if card != null else HOLD_COLOR
	return _tints[element]


## Where the thread `i` is, `along` it from the tied body (0) to the other (1).
func _at(i: int, along: float) -> Vector2:
	var way: Vector2 = _end[i] - _start[i]
	var loose: float = 4.0 * along * (1.0 - along)
	var whip: float = 1.0 + WHIP * sin(PI * _snapped[i])
	var sway: float = sin(_clock * SWAY_RATE + _snapped[i] * WHIP_TURN + along * TAU + float(_from[i])) * SWAY * whip
	return _start[i] + way * along + (way.orthogonal().normalized() * sway + Vector2(0.0, SLACK)) * loose


func _draw() -> void:
	for i in count:
		var first: float = smoothstep(0.0, 1.0, _snapped[i])
		var last: float = smoothstep(0.0, 1.0, _grown[i])
		if last - first < 0.01:
			continue
		var length: float = _start[i].distance_to(_end[i])
		if length < 1.0:
			continue
		for n in POINTS:
			_points[n] = _at(i, lerpf(first, last, float(n) / float(POINTS - 1)))
		var fade: float = (1.0 - _snapped[i] * _snapped[i]) * _clear[i]
		var color: Color = _color[i]
		draw_polyline(_points, Color(color, GLOW_ALPHA * fade), GLOW_WIDTH)
		draw_polyline(_points, Color(color, LINE_ALPHA * fade), 1.0)
		var bead: float = fposmod(_clock * BEAD_SPEED, BEAD_GAP)
		while bead < length:
			var along: float = bead / length
			if along >= first and along <= last:
				# It comes and goes at the ends, never in one jump.
				var ends: float = clampf(minf(along - first, last - along) * length / 8.0, 0.0, 1.0)
				draw_rect(Rect2(_at(i, along) - Vector2(BEAD, BEAD) * 0.5, Vector2(BEAD, BEAD)), Color(color, BEAD_ALPHA * fade * ends))
			bead += BEAD_GAP
