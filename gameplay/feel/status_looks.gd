extends Node2D
## The statuses as things on bodies (the owner, 2026-12-24: "Make new VFX that actually shows the
## status (like a block of ice when frozen etc)"): each status a body has is drawn by its own look
## (`StatusLook`, content/statuses/<id>/), all of them at once, each where it belongs (round the foot,
## up the shaft, over the head, round it all). This drawer knows no status by name.
##
## - **What is on:** Combat's view says (`CombatView.afflicted`, `status_row`, `node_of_row`), asked
##   every POLL seconds and at once after a `status_applied` (`ask_now`). It keeps nothing the
##   simulation reads.
## - **Smooth** (docs/STYLE.md): a look comes over its `arrives` seconds, eases to its strength, is
##   seen to run out, and goes over its `leaves` (one let go before it was all there
##   goes back the way it came), where its body last stood if that is gone (a frozen
##   body's ice bursts as it dies).
## - **Where:** along the body as it is drawn (`StatusBodies`), a boss's or a flying one's alike.
## - **Cost:** a batch a shader (`Batches.multimesh()`), a row a body; a body out of every view writes
##   none, and a view that sees no row of a batch leaves it out (`BatchViews`). In a crowd the shaders
##   draw less (`detail`, from FULL_ROWS rows down to nothing extra at CROWD_ROWS), and below ROUGH of it
##   a body is measured and its rows written every TURNS frames, and the rows only moved along with it in
##   between (one that comes or goes is written every frame).
##   Nothing is allocated a frame, but a batch that must grow.
##
## A child of Feel, top level (world space). View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const BatchViewsScript := preload("res://gameplay/feel/batch_views.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const StatusBodiesScript := preload("res://gameplay/feel/status_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")

## The content folder of the looks.
const FOLDER: StringName = &"statuses"
## Over the bodies and the light on them, under the shots.
const FRONT_Z: int = 16
## Seconds between two questions of what is on.
const POLL: float = 0.1
## The most statuses asked after in a frame.
const ASKED_A_FRAME: int = 16
## The most statuses drawn at once, those that go included.
const MOST: int = 256
## Floats a row holds (a 2D MultiMesh's with colours and custom data), and the rows a batch starts with.
const STRIDE: int = 16
const FIRST_ROWS: int = 16
## A look's drawing stands on the art's own pixels, this many a world pixel.
const MIDDLE_STEPS: float = 2.0
## Rows drawn at which the detail starts to go, and at which it is gone; how fast it follows (a second).
const FULL_ROWS: float = 10.0
const CROWD_ROWS: float = 40.0
const DETAIL_RATE: float = 1.5
## The detail under which a body is measured only every TURNS frames.
const ROUGH: float = 0.5
const TURNS: int = 4
## How fast the strength drawn follows the status's (a second), what is loose follows the body's
## speed (a share a second), and the speed it trails fully at (px/s).
const STRENGTH_RATE: float = 2.5
const LEAN_RATE: float = 6.0
const LEAN_FULL: float = 130.0
## How far what trails a body at its full speed reaches past the rest of its look (px, times its size).
const TRAIL: float = 14.0
## How long a blow shows on a look (s).
const HIT_SECONDS: float = 0.3
const HIT_RISES: float = 0.06
## With this many on one body, all but the strongest are drawn in their smallest form; the seconds to
## come to it and back.
const CROWDED: int = 3
const SMALL_SECONDS: float = 0.3
## How far past a view's edge a body is still drawn (px).
const MARGIN: float = 48.0
## How many patterns a look is drawn in, a body's own (`pattern_of`). Fixed by the row's packing, as
## the shader reads it (status_look.gdshaderinc, `seed`).
const PATTERNS: int = 16

## The Combat whose view it reads (Feel's `combat`), and the events (`room_built`: a new world).
var combat: Node = null
var events: EventBus = null

## Statuses drawn (coming, on or going), one row each of the arrays below.
var count: int = 0
## By Combat's place of a status: its look (null: none), its batches (`_batch_*`) or -1.
var _looks: Array[StatusLook] = []
var _front_of: PackedInt32Array = PackedInt32Array()
var _floor_of: PackedInt32Array = PackedInt32Array()
var _nodes: Array[MultiMeshInstance2D] = []
var _materials: Array[ShaderMaterial] = []
var _rows: Array[PackedFloat32Array] = []
var _used: PackedInt32Array = PackedInt32Array()
## An entry: which status of which row of Combat's it is (`CombatView.afflicted`; -1 once it goes),
## whose, and its own numbers.
var _at: PackedInt32Array = PackedInt32Array()
var _st: PackedInt32Array = PackedInt32Array()
var _body: PackedInt64Array = PackedInt64Array()
## Its body's actor id (-1: no actor).
var _actor: PackedInt32Array = PackedInt32Array()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _gone: PackedFloat32Array = PackedFloat32Array()
var _strength: PackedFloat32Array = PackedFloat32Array()
var _wanted: PackedFloat32Array = PackedFloat32Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _whole: PackedFloat32Array = PackedFloat32Array()
var _hit: PackedFloat32Array = PackedFloat32Array()
var _blow: PackedFloat32Array = PackedFloat32Array()
## The time that passed since it was last written (s).
var _owed: PackedFloat32Array = PackedFloat32Array()
## 1: its body floats over a prop and is drawn over it (`DrawnPlaces.sort_lower`).
var _over: PackedInt32Array = PackedInt32Array()
var _health: PackedFloat32Array = PackedFloat32Array()
var _lean: PackedFloat32Array = PackedFloat32Array()
## Where it was last drawn: the body's feet, its line's ends and half its width; how much of it shows.
var _feet: PackedVector2Array = PackedVector2Array()
var _tail: PackedVector2Array = PackedVector2Array()
var _head: PackedVector2Array = PackedVector2Array()
var _radius: PackedFloat32Array = PackedFloat32Array()
var _seen: PackedFloat32Array = PackedFloat32Array()
var _widest: PackedFloat32Array = PackedFloat32Array()
var _kind: PackedInt32Array = PackedInt32Array()
var _eyes: Array[Rect2] = []
## The rows it was drawn in last, of its front's batch and its floor's (-1: none).
var _front_row: PackedInt32Array = PackedInt32Array()
var _floor_row: PackedInt32Array = PackedInt32Array()
## How far it is in its smallest form (0 to 1), and whether it goes there.
var _small: PackedFloat32Array = PackedFloat32Array()
var _lesser: PackedByteArray = PackedByteArray()
## 1: its body is a prop that has them all drawn small (`PropBase.statuses_small`).
var _low: PackedByteArray = PackedByteArray()
## How many are on each row of Combat's, and the strongest one's weight (`_rank`'s scratch).
var _on_it: PackedInt32Array = PackedInt32Array()
var _most: PackedFloat64Array = PackedFloat64Array()
## The entry of each status of each row of Combat's (-1: none), the ones told this time, and which
## asking each entry was last found in.
var _entry: PackedInt32Array = PackedInt32Array()
var _found: PackedInt32Array = PackedInt32Array()
var _stamp: PackedInt32Array = PackedInt32Array()
var _asked: int = 0
## Those on as it was last asked (`_found`'s), and the next of them to ask after.
var _told: int = 0
var _next: int = 0
## A status was put on since the last step.
var _new: bool = false
## What was on as that was looked for (scratch).
var _newest: PackedInt32Array = PackedInt32Array()
var _wait: float = 0.0
var _detail: float = 1.0
var _frame: int = 0
var _clock: float = 0.0
var _bodies: StatusBodiesScript = StatusBodiesScript.new()


func _init() -> void:
	name = "StatusLooks"
	for each: PackedInt32Array in [_at, _st, _stamp, _kind, _actor, _over, _front_row, _floor_row]:
		each.resize(MOST)
	for each: PackedFloat32Array in [_shown, _gone, _strength, _wanted, _left, _whole, _hit, _blow, _owed, _health, _lean, _radius, _widest, _seen, _small]:
		each.resize(MOST)
	for each: PackedVector2Array in [_feet, _tail, _head]:
		each.resize(MOST)
	_body.resize(MOST)
	_lesser.resize(MOST)
	_low.resize(MOST)
	_on_it.resize(ActorsScript.ACTORS)
	_most.resize(ActorsScript.ACTORS)
	_eyes.resize(MOST)
	_found.resize(MOST)
	_newest.resize(MOST)
	_entry.resize(ActorsScript.ACTORS * CombatScript.STATUS_COUNT)
	_entry.fill(-1)


func _ready() -> void:
	top_level = true
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)


func _on_room_built(_kind: StringName, _index: int, _room: Node) -> void:
	leave_world()


## The looks of the registry (`content/statuses`), a batch a shader, in their order.
func take_looks(registry: Node) -> void:
	clear()
	for node in _nodes:
		node.queue_free()
	_nodes.clear()
	_materials.clear()
	_rows.clear()
	_looks.clear()
	_looks.resize(CombatScript.STATUS_COUNT)
	_front_of.resize(CombatScript.STATUS_COUNT)
	_front_of.fill(-1)
	_floor_of.resize(CombatScript.STATUS_COUNT)
	_floor_of.fill(-1)
	if registry == null:
		return
	var found: Array[StatusLook] = []
	for one: Resource in registry.call("get_all", FOLDER):
		var look := one as StatusLook
		if look != null and CombatScript.STATUS_AT.has(look.id):
			found.append(look)
	found.sort_custom(func(a: StatusLook, b: StatusLook) -> bool: return a.order < b.order)
	for look in found:
		var st: int = CombatScript.STATUS_AT[look.id]
		_looks[st] = look
		if look.front != null:
			_front_of[st] = _add_batch(look, look.front, FRONT_Z)
		if look.floor != null:
			_floor_of[st] = _add_batch(look, look.floor, RoomBase.FLOOR_Z + 1)
	_used.resize(_nodes.size())


func _add_batch(look: StatusLook, shader: Shader, z: int) -> int:
	ShaderWarmupScript.want(shader, ShaderWarmupScript.BATCH)
	var paint := ShaderMaterial.new()
	paint.shader = shader
	var shades: PackedColorArray = Palette.shades_of(look.material)
	shades.append_array(Palette.shades_of(look.second))
	var plain := PackedVector3Array()
	for shade in shades:
		plain.append(Vector3(shade.r, shade.g, shade.b))
	paint.set_shader_parameter(&"shades", plain)
	paint.set_shader_parameter(&"outlines", _bodies.outlines.texture)
	paint.set_shader_parameter(&"past", Vector2(look.above, look.below))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var batch: MultiMesh = BatchesScript.multimesh()
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = quad
	batch.instance_count = FIRST_ROWS
	batch.visible_instance_count = 0
	var node := MultiMeshInstance2D.new()
	node.multimesh = batch
	node.material = paint
	node.z_index = z
	node.visible = false
	add_child(node)
	_nodes.append(node)
	_materials.append(paint)
	var rows := PackedFloat32Array()
	rows.resize(FIRST_ROWS * STRIDE)
	_rows.append(rows)
	return _nodes.size() - 1


## A status was just put on: what is new is begun at the next step, however far the asking has come.
func ask_now() -> void:
	_new = true


## Nothing drawn (a new world).
func clear() -> void:
	count = 0
	_entry.fill(-1)
	_wait = 0.0
	_told = 0
	_next = 0
	for node in _nodes:
		node.visible = false


## What was going stays behind with the world it was in (a new room); what is on a body goes with it.
func leave_world() -> void:
	for i in range(count - 1, -1, -1):
		if _at[i] < 0:
			_drop(i)


## Once a frame, `delta` seconds on, at Feel's `clock`, seen through `views`, the actors standing where `drawn`
## says. In a crowd the most of them are only moved along: the row an entry had last frame is its own still if
## it would take it now (they are written in the entries' order), so it is moved as its body was, with
## nothing asked of the body (the most of this drawer's cost).
func step(delta: float, clock: float, views: ViewBoxesScript, drawn: DrawnPlaces = null) -> void:
	if _looks.is_empty():
		return
	_clock = clock
	var view: CombatView = combat.get(&"view") as CombatView if combat != null else null
	_wait -= delta
	_ask(view)
	_frame += 1
	_used.fill(0)
	_bodies.begin_frame(count)
	var rough: bool = _detail < ROUGH and drawn != null
	var places: PackedVector2Array = drawn.at if rough else PackedVector2Array()
	var nodes: PackedInt64Array = drawn.node_ids if rough else PackedInt64Array()
	var turn: int = _frame % TURNS
	var i: int = 0
	while i < count:
		_owed[i] += delta
		var actor: int = _actor[i]
		if rough and actor >= 0 and actor % TURNS != turn and _at[i] >= 0 and _shown[i] >= 1.0 and nodes[actor] == _body[i]:
			var front: int = _front_of[_st[i]]
			var under: int = _floor_of[_st[i]]
			if (front < 0 or _front_row[i] == _used[front]) and (under < 0 or _floor_row[i] == _used[under]):
				var by: Vector2 = ((places[actor] - _feet[i]) * MIDDLE_STEPS).round() / MIDDLE_STEPS
				if by != Vector2.ZERO:
					_feet[i] += by
				if front >= 0:
					_shift(front, by)
				if under >= 0:
					_shift(under, by)
				i += 1
				continue
		var passed: float = _owed[i]
		_owed[i] = 0.0
		if not _pass_time(i, passed):
			_drop(i)
			continue
		if not _place(i, passed):
			_drop(i)
			continue
		if actor >= 0 and _at[i] >= 0:
			_over[i] = 1 if drawn != null and drawn.node_ids[actor] == _body[i] and drawn.lower[actor] > 0.0 else 0
		var margin: float = MARGIN + _head[i].distance_to(_tail[i])
		if _seen[i] > 0.0 and (views == null or views.is_empty() or views.has_point(_feet[i], margin)):
			_write(i)
		else:
			_front_row[i] = -1
			_floor_row[i] = -1
		i += 1
	_hand_over(delta, views)


## What is on now: a new entry for a status new on its body, its numbers for one drawn, and one no
## longer on starts to go. ASKED_A_FRAME of them a frame, so a crowd's never all fall on one.
func _ask(view: CombatView) -> void:
	if view == null:
		_told = 0
	elif _new:
		for n in view.afflicted(_newest):
			if _entry[_newest[n]] < 0:
				_take(view, _newest[n])
	_new = false
	if _next >= _told:
		if _wait > 0.0:
			return
		_wait = POLL
		_asked += 1
		_told = view.afflicted(_found) if view != null else 0
		_next = 0
	var from: int = _next
	_next = mini(_next + ASKED_A_FRAME, _told)
	for n in range(from, _next):
		_take(view, _found[n])
	if _next < _told:
		return
	for i in count:
		if _at[i] >= 0 and _stamp[i] != _asked:
			_let_go(i)
	_rank()


## Status `at` of `view` as it is now: its entry begun, or its numbers.
func _take(view: CombatView, at: int) -> void:
	var st: int = at % CombatScript.STATUS_COUNT
	var look: StatusLook = _looks[st]
	if look == null:
		return
	var row: int = floori(float(at) / float(CombatScript.STATUS_COUNT))
	var node: Node2D = view.node_of_row(row)
	if node == null or not shows_on(node):
		return
	var i: int = _entry[at]
	if i >= 0 and _body[i] != node.get_instance_id():
		_let_go(i)
		i = -1
	# (It may have ended since it was told.)
	var told: Vector3 = view.status_row(at)
	if told.x <= 0.0:
		return
	if i < 0:
		if count >= MOST:
			return
		i = _begin(at, st, node)
	_stamp[i] = _asked
	if told.x > _left[i] + POLL:
		_whole[i] = told.x
	# (What it is owed is taken off as it is written.)
	_left[i] = told.x + _owed[i]
	_wanted[i] = look.share_of(told.y, told.z)
	var health: float = view.health_of(row)
	if health < _health[i]:
		_blow[i] = 1.0
	_health[i] = health


## Which of those on one body are drawn small: with CROWDED or more on it, all but the strongest (what
## holds it still first, then by strength, then by their order).
func _rank() -> void:
	for i in count:
		if _at[i] >= 0:
			var row: int = _row_at(i)
			_on_it[row] = 0
			_most[row] = 0.0
	for i in count:
		if _at[i] >= 0:
			var row: int = _row_at(i)
			_on_it[row] += 1
			_most[row] = maxf(_most[row], _weight(i))
	for i in count:
		if _at[i] >= 0:
			_lesser[i] = 1 if _low[i] == 1 or _on_it[_row_at(i)] >= CROWDED and _weight(i) < _most[_row_at(i)] else 0


## Whether what `node` has is drawn on it (`PropBase.statuses_shown`).
static func shows_on(node: Node) -> bool:
	var body := node as Actor
	return body == null or body.prop == null or body.prop.statuses_shown


## The row of Combat's that entry `i` is on.
func _row_at(i: int) -> int:
	return floori(float(_at[i]) / float(CombatScript.STATUS_COUNT))


func _weight(i: int) -> float:
	var look: StatusLook = _looks[_st[i]]
	return (10.0 if look.still else 0.0) + _wanted[i] + float(look.order) * 0.001


## Which of the PATTERNS a body burns, freezes... in: by its place in the actor table, the same in every run (by its
## instance id, which moves with every object made before it, no two versions of the game drew it alike). A body of no
## actor's (`actor` -1) goes by its instance id `body`.
static func pattern_of(actor: int, body: int) -> int:
	return (actor if actor >= 0 else body >> 3) % PATTERNS


func _begin(at: int, st: int, node: Node2D) -> int:
	var i: int = count
	count += 1
	_at[i] = at
	_st[i] = st
	_entry[at] = i
	_body[i] = node.get_instance_id()
	_actor[i] = (node as Actor).id if node is Actor else -1
	_shown[i] = 0.0
	_gone[i] = 0.0
	_strength[i] = 0.0
	_left[i] = 0.0
	_whole[i] = 0.0
	_hit[i] = 0.0
	_blow[i] = 0.0
	_owed[i] = 0.0
	_over[i] = 0
	_health[i] = -INF
	_lean[i] = 0.0
	_seen[i] = 0.0
	_small[i] = 0.0
	_lesser[i] = 0
	_low[i] = 1 if node is Actor and (node as Actor).prop != null and (node as Actor).prop.statuses_small else 0
	_front_row[i] = -1
	_floor_row[i] = -1
	return i


func _let_go(i: int) -> void:
	_entry[_at[i]] = -1
	_at[i] = -1
	_owed[i] = 0.0
	_shown[i] *= _seen[i]
	_seen[i] = 1.0


## Entry `i` comes, holds or goes a little further; false once it has gone.
func _pass_time(i: int, delta: float) -> bool:
	var look: StatusLook = _looks[_st[i]]
	if _at[i] < 0 and _shown[i] < 1.0:
		_shown[i] -= delta / look.arrives
		if _shown[i] <= 0.0:
			return false
	elif _at[i] < 0:
		_gone[i] += delta / look.leaves
		if _gone[i] >= 1.0:
			return false
	else:
		_shown[i] = minf(_shown[i] + delta / look.arrives, 1.0)
		_left[i] = maxf(_left[i] - delta, 0.0)
		_strength[i] = move_toward(_strength[i], _wanted[i], STRENGTH_RATE * delta)
	_small[i] = move_toward(_small[i], float(_lesser[i]), delta / SMALL_SECONDS)
	_blow[i] = maxf(_blow[i] - delta / HIT_SECONDS, 0.0)
	_hit[i] = move_toward(_hit[i], _blow[i], minf(delta / HIT_RISES, 0.5))
	return true


## Entry `i` where its body is drawn now; false when that is gone while it was on it.
func _place(i: int, delta: float) -> bool:
	var going: bool = _at[i] < 0
	# What holds its body still stays round it as it was put on; what goes stays where it was let go.
	if going and _looks[_st[i]].still:
		return true
	var node: Node2D = instance_from_id(_body[i]) as Node2D
	if node == null or not node.is_inside_tree():
		return going
	var line: int = _bodies.line_of(node)
	if going and _bodies.shown[line] <= 0.0:
		return true
	if not going:
		_seen[i] = _bodies.shown[line]
	_feet[i] = _bodies.feet[line]
	_tail[i] = _bodies.tail[line]
	_head[i] = _bodies.head[line]
	_radius[i] = _bodies.radius[line]
	_widest[i] = _bodies.widest[line]
	_kind[i] = _bodies.kind[line]
	_eyes[i] = _bodies.eyes[line]
	_lean[i] = lerpf(_lean[i], clampf(-_bodies.speed[line].x / LEAN_FULL, -1.0, 1.0), minf(LEAN_RATE * delta, 1.0))
	return true


## The next row of `batch` is kept, `by` further on.
func _shift(batch: int, by: Vector2) -> void:
	var at: int = _used[batch] * STRIDE + 3
	_used[batch] += 1
	if by != Vector2.ZERO:
		var rows: PackedFloat32Array = _rows[batch]
		rows[at] += by.x
		rows[at + 4] += by.y
		_rows[batch] = rows


func _drop(i: int) -> void:
	if _at[i] >= 0:
		_entry[_at[i]] = -1
	count -= 1
	if i == count:
		return
	_at[i] = _at[count]
	_st[i] = _st[count]
	_body[i] = _body[count]
	_actor[i] = _actor[count]
	_stamp[i] = _stamp[count]
	_shown[i] = _shown[count]
	_gone[i] = _gone[count]
	_strength[i] = _strength[count]
	_wanted[i] = _wanted[count]
	_left[i] = _left[count]
	_whole[i] = _whole[count]
	_hit[i] = _hit[count]
	_blow[i] = _blow[count]
	_owed[i] = _owed[count]
	_over[i] = _over[count]
	_health[i] = _health[count]
	_lean[i] = _lean[count]
	_feet[i] = _feet[count]
	_tail[i] = _tail[count]
	_head[i] = _head[count]
	_radius[i] = _radius[count]
	_seen[i] = _seen[count]
	_widest[i] = _widest[count]
	_kind[i] = _kind[count]
	_eyes[i] = _eyes[count]
	_small[i] = _small[count]
	_lesser[i] = _lesser[count]
	_low[i] = _low[count]
	_front_row[i] = _front_row[count]
	_floor_row[i] = _floor_row[count]
	if _at[i] >= 0:
		_entry[_at[i]] = i


## Entry `i`'s rows, a drawing each (`status_look.gdshaderinc` unpacks them). The one over the body is
## handed the body's line about its middle, its eyes and how far under it the floor is; the one on the
## floor stands on the feet and is handed the line from there.
func _write(i: int) -> void:
	var st: int = _st[i]
	var look: StatusLook = _looks[st]
	var tail: Vector2 = _tail[i]
	var head: Vector2 = _head[i]
	var way: Vector2 = head - tail
	var k: float = scale_of(way.length(), _radius[i])
	if _front_of[st] >= 0:
		var drop: float = clampf(roundf((_feet[i].y - maxf(tail.y, head.y)) * 0.5), 0.0, 15.0)
		var middle: Vector2 = ((tail + head) * MIDDLE_STEPS * 0.5).round() / MIDDLE_STEPS
		var size := Vector2(absf(way.x) + 2.0 * (_widest[i] + (look.aside + absf(_lean[i]) * TRAIL) * k), absf(way.y) + (look.above + look.below) * k + drop * 2.0)
		var centre := middle + Vector2(0.0, drop + (look.below - look.above) * k * 0.5)
		var eyes: Rect2 = _eyes[i]
		var half: float = clampf(ceilf(eyes.size.x * 0.25), 0.0, 15.0)
		var at: Vector2 = (eyes.get_center() - middle).clamp(Vector2(-63.0, -1000.0), Vector2(63.0, 1000.0)) if half > 0.0 else Vector2.ZERO
		_front_row[i] = _used[_front_of[st]]
		_put(_front_of[st], i, look, centre, size, half, Vector2(way.x, way.y), Vector2(roundf(at.x + 64.0) * 16.0 + drop, at.y))
	if _floor_of[st] >= 0:
		var feet: Vector2 = (_feet[i] * MIDDLE_STEPS).round() / MIDDLE_STEPS
		var reach: float = 2.0 * (_widest[i] + look.around * k)
		_floor_row[i] = _used[_floor_of[st]]
		_put(_floor_of[st], i, look, feet, Vector2(reach, reach), 0.0, tail - feet, head - feet)


## How much bigger than a common staff's what is on a body `tall` and `radius` wide each way is drawn
## (as the shader's `k`): a boss's flames are more and bigger, never the staff's blown up.
static func scale_of(tall: float, radius: float) -> float:
	return clampf(sqrt(maxf(tall, radius * 2.0) / 34.0), 0.85, 2.6)


func _put(batch: int, i: int, look: StatusLook, middle: Vector2, size: Vector2, eyes: float, one: Vector2, two: Vector2) -> void:
	var n: int = _used[batch]
	var rows: PackedFloat32Array = _rows[batch]
	if (n + 1) * STRIDE > rows.size():
		rows.resize(rows.size() * 2)
		_nodes[batch].multimesh.instance_count = floori(float(rows.size()) / float(STRIDE))
	_used[batch] = n + 1
	var at: int = n * STRIDE
	rows[at] = size.x
	rows[at + 1] = 0.0
	rows[at + 2] = 0.0
	rows[at + 3] = middle.x
	rows[at + 4] = 0.0
	rows[at + 5] = size.y
	rows[at + 6] = 0.0
	rows[at + 7] = middle.y
	var shown: float = _shown[i] * _seen[i]
	rows[at + 8] = float(_kind[i]) * 16.0 + eyes
	rows[at + 9] = float(pattern_of(_actor[i], _body[i]) + _over[i] * PATTERNS) * 64.0 + roundf((_lean[i] + 1.0) * 31.5)
	rows[at + 10] = roundf((1.0 + maxf(_gone[i], 0.033) if _gone[i] > 0.0 else shown) * 31.0) * 32.0 + roundf(_hit[i] * 3.0) * 8.0 + roundf(_small[i] * 7.0)
	rows[at + 11] = roundf(_strength[i] * 31.0) * 64.0 + roundf(look.share_left(_left[i], _whole[i]) * 63.0)
	rows[at + 12] = one.x
	rows[at + 13] = one.y
	rows[at + 14] = two.x
	rows[at + 15] = two.y
	_rows[batch] = rows


## The rows written this frame, each batch's to the views of `views` that see one of them.
func _hand_over(delta: float, views: ViewBoxesScript) -> void:
	var drawn: int = 0
	for used in _used:
		drawn += used
	_detail = move_toward(_detail, 1.0 - clampf((float(drawn) - FULL_ROWS) / (CROWD_ROWS - FULL_ROWS), 0.0, 1.0), DETAIL_RATE * delta)
	for batch in _nodes.size():
		var node: MultiMeshInstance2D = _nodes[batch]
		node.visible = _used[batch] > 0
		if not node.visible:
			continue
		node.multimesh.buffer = _rows[batch]
		node.multimesh.visible_instance_count = _used[batch]
		node.visibility_layer = BatchViewsScript.layers_of(_rows[batch], _used[batch], STRIDE, views, MARGIN)
		_materials[batch].set_shader_parameter(&"sim_time", fmod(_clock, 512.0))
		_materials[batch].set_shader_parameter(&"detail", _detail)


## Whether `node` shows the status `id` now (not one that goes), and how many are drawn (for tests).
func shows(node: Node, id: StringName) -> bool:
	for i in count:
		if _at[i] >= 0 and _body[i] == node.get_instance_id() and _looks[_st[i]].id == id:
			return true
	return false
