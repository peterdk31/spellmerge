class_name ShotView
extends RefCounted
## What the shots' drawing reads of the simulation (perf plan change 4, T4-10a:
## docs/milestones/perf-plan.md; the owner's decision of 2026-12-01, a copy by object). The drawing
## (`ProjectileDraw.update_draw`) and the native draw (`ShotKernel.count_draw`, `draw_shots`, which
## ask the object they are handed for its members by name) read the shots here, never in the manager,
## so a tick on a thread of its own can write the manager's arrays while a frame is drawn.
##
## Two ways:
##
##     attached  (today, and the web for good) each array here IS the manager's own (shared, nothing
##               copied), and the numbers are told as a frame's drawing starts (`publish`: a number
##               cannot be shared, and a shot spawned outside a tick is drawn that frame).
##     detached  (`ProjectileManager.detach_shot_view`; for the tick's thread, perf plan T4-11) the
##               arrays, the solid shots' rows, the numbers and the draw log's rows are this view's
##               own, filled by `copy_from` and by nothing else: the drawing reads what the last
##               copy held, whatever the manager's steps wrote since.
##
## What it holds:
##
##     SIM       the arrays the steps write and the drawing reads, per slot and per tail group:
##               shared attached, copied detached. So are the solid shots' rows (`_solids`), the
##               numbers of `_take_numbers` and the rows the steps told (`draw_log`), which are no
##               arrays and are handled by name.
##     DRAWN     the drawing's own arrays the native draw asks its object for (how each slot was
##               drawn last, its tail, the groups' asks, the frame's counts and births): always the
##               manager's, shared. With them the drawing's numbers the native draw reads
##               (`tail_births_on`, `tail_births_cap`, `tail_thin_most`), told by the drawing just
##               before it (`ProjectileDraw._draw`).
##
##     ASKED     what Feel asks of single shots, by the manager's names for them (`guarded_count`,
##               `guarded_slot`, `is_alive`, `get_shield_of`, `get_seq_of`, `get_tag_of`,
##               `get_actor_of`, `get_position_of`, `get_radius_of`, `get_solid_half_of`,
##               `get_look_of`, `get_core_of`, `time_left`, `way_left`, `time_to`, `end_of`, `age_of`, `span_of`, `heading_of`; a caster's anchor, `get_anchor`; the room's bounds,
##               `bounds`; how many slots there are, `slot_count`, and one past the highest in use,
##               `slot_high`; perf plan T4-10f; the hub's magic field's trails, hub awakening HA-R): the shields' shells, a stream's and a cue's caster,
##               the void round the room. Each answers as the manager does, from the arrays here.
##               A number (the guarded shots' count, the bounds) is read through from the
##               manager while attached, since `publish` is the drawing's call and these readers
##               step without it; detached it is the last copy's, as the guarded shots' slots are
##               (the shield's run of the manager's lists, never all of them).
##
##     LOOKS     this machine's side of the drawing, the frame's alone on both ways (never copied,
##               read by no step): the switch Feel sets, held here (`spark_motes`: the
##               drawing hands its sparks and tails out as births), the hat-ramp batches' art (`texture`)
##               and which still bodies' shots the drawing hands out (`watch_body`, by the card
##               bodies as this view knows them, `body_of`), and what the last drawing made, which
##               Feel reads after it (`spark_births`, `spark_birth_count`, `tail_rows`,
##               `batch_count`, `batch_mesh`). The made numbers and
##               rows stay the manager's VIEW members, written by the frame's drawing alone and
##               read through here; the batches are counted as the drawing counted them (the
##               view's `_batch_total` and `_body_meshes`).
##
## `clear` and `set_cap` (never mid-fight) and a relink (a run's start, a snapshot restored) copy a
## detached view again at once, so the drawing never reads a slot past arrays that shrank; with a
## thread they are for the hand-over to call (T4-11). Not state (core/sim/README.md): the manager's
## DERIVED `shot_view`.

## A view's copy, never the simulation's state (as the other views say: core/sim/README.md).
const VIEW_ONLY: bool = true
const Manager := preload("res://core/projectiles/projectile_manager.gd")
const Walls := preload("res://core/projectiles/projectile_walls.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")

## The simulation's arrays the drawing reads (see the class doc), by the manager's names: SLOTS,
## one entry a shot's slot (as long as the cap), then the others (a card body's, a tail group's, an
## actor's).
const SLOTS: Array[StringName] = [&"_pos", &"_prev", &"_vel", &"_facing", &"_life", &"_radius", &"_ramp", &"_tag", &"_motion", &"_flags", &"_alive",
		&"_seq", &"_core", &"_look", &"_born", &"_orbit_centre", &"_body", &"_group",
		# What only the questions about single shots read (ASKED in the class doc).
		&"_shield", &"_actor", &"_span", &"_kinds", &"_linger", &"_hold", &"_stop_at", &"_curve_from", &"_curve_to", &"_curve_ease", &"_curve_speed", &"_curl"]
const WHOLE: Array[StringName] = [&"_body_meshes", &"_body_exact", &"_group_count", &"_groups", &"_group_at", &"_anchors"]
const SIM: Array[StringName] = SLOTS + WHOLE
## The drawing's own arrays the native draw asks for (see the class doc), by the manager's names.
const DRAWN: Array[StringName] = [&"_drawn_seq", &"_drawn_radius", &"_drawn_look", &"_drawn_batch", &"_drawn_color", &"_drawn_size", &"_drawn_particles",
		&"_tail_from", &"_tail_carry", &"_tail_n", &"_by_group", &"_group_end", &"_group_tail", &"_group_ask", &"_group_spacing",
		&"_draw_out", &"_giant_slots", &"_rooms", &"_batch_counts", &"spark_births"]

## True while this view holds copies of its own (see the class doc).
var detached: bool = false

var _pos: PackedVector2Array
var _prev: PackedVector2Array
var _vel: PackedVector2Array
var _facing: PackedVector2Array
var _life: PackedFloat32Array
var _radius: PackedFloat32Array
var _ramp: PackedInt32Array
var _tag: PackedInt64Array
var _motion: PackedByteArray
var _flags: PackedInt32Array
var _alive: PackedByteArray
var _seq: PackedInt64Array
var _core: PackedColorArray
var _look: PackedInt32Array
var _born: PackedFloat32Array
var _orbit_centre: PackedVector2Array
var _body: PackedByteArray
var _body_meshes: PackedInt32Array
var _body_exact: PackedByteArray
var _group: PackedInt32Array
var _group_count: PackedInt32Array
var _groups: PackedInt32Array
var _group_at: PackedInt32Array
var _shield: PackedInt32Array
var _actor: PackedInt32Array
var _span: PackedFloat32Array
var _kinds: PackedInt32Array
var _linger: PackedFloat32Array
var _hold: PackedFloat32Array
var _stop_at: PackedFloat32Array
var _curve_from: PackedFloat32Array
var _curve_to: PackedFloat32Array
var _curve_ease: PackedFloat32Array
var _curve_speed: PackedFloat32Array
var _curl: PackedFloat32Array
var _anchors: PackedVector2Array
## The guarded shots' slots (`guarded_slot`) and how many, as the last copy held them: read only
## detached (attached, the manager's own list is asked).
var _guarded: PackedInt32Array = PackedInt32Array()
var _guarded_count: int = 0
## The room's bounds as the last copy held them: read only detached.
var _bounds: Rect2 = Rect2()
## The manager this view is of (`link`): its numbers are read through while attached.
var _pm: Manager = null
## The card bodies' shaders by body (`ProjectileManager.register_body`; a body's number is its
## place here, from 1), beside their meshes (`_body_meshes`): the manager's own attached, a copy
## detached. No packed array, so handled by name as the solid shots' rows are.
var _body_shaders: Array[Shader] = []
## The solid shots by slot (`ProjectileManager.Solid`): detached, a row of its own each, with what
## the drawing reads of it (`across`, `stones`, `gap`).
var _solids: Dictionary = {}
## The rows the steps told the drawing (`ShotDrawLog`): detached, the rows handed over with each copy.
var draw_log: ShotDrawLog = null
## The shots a cleared air broke (`ShotBreaks`): detached, the rows handed over with each copy. Feel empties it.
var breaks: ShotBreaks = null
## The simulation's numbers (`_take_numbers`).
var _high: int = 0
var sim_time: float = 0.0
var _last_delta: float = 0.0
var _group_live: int = 0
var _any_solid: bool = false
var _batch_total: int = 0
var _cap: int = 0
## How many slots of each SLOTS array a detached view holds (`copy_from`): the slots a shot was ever
## written into (the manager's `_slots_used`), past which the manager's arrays hold their zeros. The
## cap while attached (the manager's own arrays).
var _slots: int = 0

var _drawn_seq: PackedInt64Array
var _drawn_radius: PackedFloat32Array
var _drawn_look: PackedInt32Array
var _drawn_batch: PackedByteArray
var _drawn_color: PackedColorArray
var _drawn_size: PackedFloat32Array
var _drawn_particles: PackedInt32Array
var _tail_from: PackedVector2Array
var _tail_carry: PackedFloat32Array
var _tail_n: PackedInt32Array
var _by_group: PackedInt32Array
var _group_end: PackedInt32Array
var _group_tail: PackedFloat32Array
var _group_ask: PackedFloat32Array
var _group_spacing: PackedFloat32Array
var _draw_out: PackedInt32Array
var _giant_slots: PackedInt32Array
var _rooms: PackedInt32Array
var _batch_counts: PackedInt32Array
var spark_births: PackedFloat32Array
## The art of the hat-ramp batches (the shader builds every shot and never reads it; only the
## sprite path of Feel's lone flashes does). This machine's look: set by the frame, handed to the
## batch nodes at once (they are the frame's), read by no step.
var texture: Texture2D = null:
	set(value):
		texture = value
		if _pm != null and _pm._draw_node != null:
			_pm._batch_nodes.apply_textures()
## The view of each watched batch's still shots (`watch_body`), by batch, null for one not
## watched: the manager's own list (shared), which only the frame's drawing reads.
var _still_views: Array[StillShotView] = []
## Whether something takes the shots' particles and tails as births (Feel, while it has motes):
## none are rolled or laid while nothing does. This machine's look: set by the frame, read by the
## frame's drawing (`ProjectileDraw.update_draw`, `_give_off_sparks`) and by no step.
var spark_motes: bool = false
## The drawing's numbers the native draw reads, told by the drawing before it.
var tail_births_on: bool = false
var tail_births_cap: int = 0
var tail_thin_most: int = 0


## A node that draws as batch `batch` does now (its mesh, its look, its place in the draw order), its shader's clock
## stopped where it is, with no row yet: for one that draws shots the game has no more (Feel's `shatter_looks.gd`). It
## is the caller's. Null for a batch that is not made.
func batch_twin(batch: int) -> MultiMeshInstance2D:
	if _pm == null or batch < 0 or batch >= _pm._nodes.size() or _pm._nodes[batch] == null:
		return null
	var like: MultiMeshInstance2D = _pm._nodes[batch]
	var node := MultiMeshInstance2D.new()
	node.multimesh = BatchesScript.multimesh()
	node.multimesh.use_colors = true
	node.multimesh.use_custom_data = true
	node.multimesh.mesh = like.multimesh.mesh
	node.material = like.material.duplicate()
	# (A merging body's list is of the live shots' rows, never the twin's.)
	StillMerge.hand_none(node.material as ShaderMaterial)
	node.texture = like.texture
	node.top_level = true
	node.z_index = like.z_index
	return node


## Takes the manager's arrays by their names: when the manager is made, and again whenever its
## arrays may have been replaced (`ProjectileManager._link_jobs`). A detached view keeps its own
## and copies them again.
func link(pm: Manager) -> void:
	_pm = pm
	for name: StringName in DRAWN:
		set(name, pm.get(name))
	_still_views = pm._still_views
	if detached:
		copy_from(pm)
		return
	for name: StringName in SIM:
		set(name, pm.get(name))
	_slots = pm._cap
	_solids = pm._solids
	_body_shaders = pm._body_shaders
	draw_log = pm.draw_log
	breaks = pm.breaks
	_take_numbers(pm)


## The simulation's numbers as a frame's drawing starts, while attached (a detached view's are its
## last copy's).
func publish(pm: Manager) -> void:
	if not detached:
		_take_numbers(pm)


## From now on this view holds copies of its own, filled here and by each `copy_from`. The draw job
## must be linked again after (`ProjectileManager.detach_shot_view` does both).
func detach(pm: Manager) -> void:
	if detached:
		return
	detached = true
	for name: StringName in SIM:
		# An array of its own, of the manager's type (`copy_from` fills it).
		set(name, pm.get(name).duplicate())
	_solids = {}
	_body_shaders = []
	draw_log = ShotDrawLog.new()
	breaks = ShotBreaks.new()
	copy_from(pm)


## Shares the manager's arrays again; the rows not yet drawn go back before the manager's newer
## ones. The draw job must be linked again after (`ProjectileManager.attach_shot_view`).
func attach(pm: Manager) -> void:
	if not detached:
		return
	detached = false
	var held: ShotDrawLog = draw_log
	held.take_from(pm.draw_log)
	pm.draw_log.take_from(held)
	breaks.take_from(pm.breaks)
	pm.breaks.take_from(breaks)
	link(pm)


## A detached view takes the actors' anchors alone (`ProjectileManager.hand_laid`: a prop that took an actor
## id in a laying, or gave one back).
func copy_anchors(pm: Manager) -> void:
	if detached:
		_anchors.clear()
		_anchors.append_array(pm._anchors)


## A detached view's copy: every SIM array, the solid shots' rows and the numbers as the manager
## holds them now, and the rows its steps told since the last copy, added after the rows not yet
## drawn. Each array is filled in place (the draw job's aliases stay good) and is a copy at once,
## never one made at the next write: the native kernel's steps write the manager's arrays where
## they lie, which a copy still sharing them would follow. A SLOTS array is copied only as far as a
## shot was ever written (`_slots`, the manager's `_slots_used`, perf plan T4-11i2): past it the
## manager's hold their zeros, which the answers below give, and no drawing reads past `_high`. In
## GDScript for now; a native copy of the slots below `_high` can come with the thread (T4-11).
func copy_from(pm: Manager) -> void:
	assert(not SimDoors.watched or SimDoors.handed(&"ShotView.copy_from"))
	if not detached:
		return
	var used: int = mini(pm._slots_used, pm._cap)
	_slots = used
	for name: StringName in SLOTS:
		var into: Variant = get(name)
		var from: Variant = pm.get(name)
		into.clear()
		into.append_array(from if used >= from.size() else from.slice(0, used))
	for name: StringName in WHOLE:
		var into: Variant = get(name)
		into.clear()
		into.append_array(pm.get(name))
	_body_shaders.clear()
	_body_shaders.append_array(pm._body_shaders)
	_solids.clear()
	for slot: int in pm._solids:
		var from: Manager.Solid = pm._solids[slot]
		var solid: Manager.Solid = Manager.Solid.new()
		solid.across = from.across
		solid.stones = from.stones
		solid.gap = from.gap
		solid.rim = from.rim
		_solids[slot] = solid
	_take_numbers(pm)
	_guarded_count = pm._member_count[Manager.B_SHIELD]
	if _guarded.size() < _guarded_count:
		_guarded.resize(_guarded_count)
	var first: int = Manager.B_SHIELD * pm._cap
	for n in _guarded_count:
		_guarded[n] = pm._members[first + n]
	_bounds = pm._bounds
	draw_log.take_from(pm.draw_log)
	breaks.take_from(pm.breaks)


## The manager removed its shots (`ProjectileManager.clear`, and `set_cap` through it): a detached
## view forgets the rows it was handed and copies again at once.
func cleared(pm: Manager) -> void:
	pm.giants.forget()
	if not detached:
		return
	draw_log.clear()
	breaks.clear()
	copy_from(pm)


func _take_numbers(pm: Manager) -> void:
	_high = pm._high
	sim_time = pm.sim_time
	_last_delta = pm._last_delta
	_group_live = pm._group_live
	_any_solid = pm._any_solid
	_batch_total = pm._batch_total
	_cap = pm._cap


# --- What Feel asks of single shots (ASKED in the class doc), each as the manager answers it ---

## The shots that guard now (`ProjectileManager.guarded_count`, `guarded_slot`): how many, and the
## slot of the `n`th, in no order.
func guarded_count() -> int:
	return _guarded_count if detached else _pm._member_count[Manager.B_SHIELD]


func guarded_slot(n: int) -> int:
	if detached:
		return _guarded[n] if n >= 0 and n < _guarded_count else -1
	return _pm.guarded_slot(n)


## Attached, every per-slot array here is the manager's, as long as its cap (`set_cap` sizes them),
## so a slot is checked against the array's own length: no number read through. Detached they hold
## the slots a shot was written into (`_slots`): a slot past them and under the cap answers the
## zeros the manager's arrays hold there (an empty slot, sequence 0, actor 0).
func is_alive(slot: int) -> bool:
	return slot >= 0 and slot < _alive.size() and _alive[slot] != 0


## The shield charges the shot in `slot` has left (0 for an empty slot).
func get_shield_of(slot: int) -> int:
	return _shield[slot] if slot >= 0 and slot < _alive.size() and _alive[slot] != 0 else 0


## The sequence number of the shot in `slot` (kept after it ended; -1 for no slot).
func get_seq_of(slot: int) -> int:
	if slot < 0 or slot >= _slot_count():
		return -1
	return _seq[slot] if slot < _seq.size() else 0


## The tag of the shot in `slot` (kept after it ended; 0 for no slot).
func get_tag_of(slot: int) -> int:
	return _tag[slot] if slot >= 0 and slot < _tag.size() else 0


## The actor whose shot the shot in `slot` is now (kept after it ended; -1 for no slot).
func get_actor_of(slot: int) -> int:
	if slot < 0 or slot >= _slot_count():
		return -1
	return _actor[slot] if slot < _actor.size() else 0


## How many slots the manager has, as the answers above count them (`is_alive` and the rest take a
## slot under it): its cap as the last copy held it detached, its arrays' own length attached.
func slot_count() -> int:
	return _slot_count()


## One past the highest slot in use (the manager's `_high`): read through from the manager while
## attached, as `bounds` is, the last copy's detached.
func slot_high() -> int:
	return _high if detached else _pm._high


func _slot_count() -> int:
	return _cap if detached else _alive.size()


func get_position_of(slot: int) -> Vector2:
	return _pos[slot] if slot >= 0 and slot < _alive.size() and _alive[slot] != 0 else Vector2.INF


## The seconds until the shot in `slot` has flown out, a stop on its way (`linger`) counted (0 for an empty slot).
func time_left(slot: int) -> float:
	if slot < 0 or slot >= _alive.size() or _alive[slot] == 0:
		return 0.0
	return _life[slot] + (_linger[slot] if _hold[slot] < 0.0 else 0.0)


## How far the shot in `slot` still flies along its way (px, slowing as its speed curve has it; no wall, turn or curl
## reckoned): 0 for an empty slot.
func way_left(slot: int) -> float:
	if slot < 0 or slot >= _alive.size() or _alive[slot] == 0:
		return 0.0
	return _way_until(slot, 0.0)


## The seconds until the shot in `slot` has flown `far` px on (`time_left` where it never gets so far): as `way_left`
## and `time_left` reckon.
func time_to(slot: int, far: float) -> float:
	if far >= way_left(slot):
		return time_left(slot)
	# The life left as it is there, by halves.
	var low: float = 0.0
	var high: float = _life[slot] - maxf(_hold[slot], 0.0)
	var flies: float = high
	for n in 12:
		var middle: float = (low + high) * 0.5
		if _way_until(slot, middle) > far:
			low = middle
		else:
			high = middle
	var stops: float = maxf(_hold[slot], 0.0)
	if _hold[slot] < 0.0 and low <= _span[slot] * _stop_at[slot]:
		stops = _linger[slot]
	return flies - low + stops


## Into how many straight pieces a curling shot's way is cut to be reckoned (`end_of`).
const CURL_PIECES: int = 16


## Where the shot in `slot` will end between `walls`: x, y, its way there (rad), and the seconds until then. Its curl is
## reckoned, no other bend.
func end_of(slot: int, walls: RoomGridView) -> Vector4:
	if slot < 0 or slot >= _alive.size() or _alive[slot] == 0:
		return Vector4.ZERO
	var at: Vector2 = _pos[slot]
	var turn: float = _vel[slot].angle()
	var flies: float = _life[slot] - maxf(_hold[slot], 0.0)
	var pieces: int = CURL_PIECES if _curl[slot] != 0.0 else 1
	var gone: float = 0.0
	for n in pieces:
		var turns: float = _curl[slot] * flies / pieces
		var far: float = _way_until(slot, flies * (pieces - 1 - n) / pieces) - gone
		var to: Vector2 = at + Vector2.from_angle(turn + turns * 0.5) * far
		var end: Vector2 = walls.clip_to_room(at, to)
		turn += turns
		if end.distance_to(to) > 0.01:
			return Vector4(end.x, end.y, turn, time_to(slot, gone + at.distance_to(end)))
		at = to
		gone += far
	return Vector4(at.x, at.y, turn, time_left(slot))


## How long the shot in `slot` flies in all (s), a stop on its way not counted.
func span_of(slot: int) -> float:
	return _span[slot] if slot >= 0 and slot < _alive.size() and _alive[slot] != 0 else 0.0


## How long ago the shot in `slot` left (s), a stop on its way counted.
func age_of(slot: int) -> float:
	return span_of(slot) + _linger[slot] - time_left(slot) if slot >= 0 and slot < _alive.size() and _alive[slot] != 0 else 0.0


## How far the shot in `slot` flies in the next `seconds` (px, reckoned as `way_left` is), all of its way when it lasts no longer.
func way_in(slot: int, seconds: float) -> float:
	if slot < 0 or slot >= _alive.size() or _alive[slot] == 0:
		return 0.0
	return _way_until(slot, maxf(_life[slot] - maxf(_hold[slot], 0.0) - seconds, 0.0))


## How far the shot in `slot` flies until `until` seconds of its life are left.
func _way_until(slot: int, until: float) -> float:
	var flies: float = _life[slot] - maxf(_hold[slot], 0.0)
	if (_kinds[slot] >> Manager.B_CURVE) & 1 == 0:
		return _vel[slot].length() * (flies - until)
	var span: float = _span[slot]
	var gone: float = ProjectileMoves.flown(_curve_from[slot], _curve_to[slot], _curve_ease[slot], clampf(flies / span, 0.0, 1.0))
	return _curve_speed[slot] * span * (ProjectileMoves.flown(_curve_from[slot], _curve_to[slot], _curve_ease[slot], clampf(until / span, 0.0, 1.0)) - gone)


## The way the shot in `slot` flies (a unit; ZERO for an empty slot).
func heading_of(slot: int) -> Vector2:
	return _vel[slot].normalized() if slot >= 0 and slot < _alive.size() and _alive[slot] != 0 else Vector2.ZERO


func get_radius_of(slot: int) -> float:
	return _radius[slot] if slot >= 0 and slot < _alive.size() and _alive[slot] != 0 else 0.0


## Half of a solid shot's row (`ProjectileManager.get_solid_half_of`), zero for any other shot.
func get_solid_half_of(slot: int) -> Vector2:
	if slot < 0 or slot >= _alive.size() or _alive[slot] == 0 or not _solids.has(slot):
		return Vector2.ZERO
	return Walls.solid_half(_solids[slot], _radius[slot])


func get_look_of(slot: int) -> int:
	return _look[slot] if slot >= 0 and slot < _alive.size() and _alive[slot] != 0 else 0


func get_core_of(slot: int) -> Color:
	return _core[slot] if slot >= 0 and slot < _alive.size() and _alive[slot] != 0 else Color.WHITE


## Where the actor `caster`'s anchor is (`ProjectileManager.get_anchor`), `Vector2.INF` for none.
func get_anchor(caster: int) -> Vector2:
	return _anchors[caster] if caster >= 0 and caster < Manager.ACTORS else Vector2.INF


## The room's bounds (`ProjectileManager.bounds`), in world pixels.
func bounds() -> Rect2:
	return _bounds if detached else _pm._bounds


# --- What the last drawing made, for the frame that drew it (LOOKS in the class doc) ---

## The players' giants: those that ended since they were last read, which the reader empties.
func giants() -> ShotGiants:
	return _pm.giants


## How many births the last drawing left in `spark_births` (SPARK_BIRTH_STRIDE floats each).
func spark_birth_count() -> int:
	return _pm.spark_birth_count


## How many times the shots were drawn (`ProjectileManager.draws`): the frame's own count, so a viewer
## tells a frame that drew none of a body's still shots from one that drew nothing.
func draws() -> int:
	return _pm.draws


## The rows the tails laid as motes may take a frame: the drawing's most, none while it lays none.
func tail_rows() -> int:
	return _pm.tail_births_cap if _pm.tail_births_on else 0


## The batches the drawing draws (`ProjectileManager.batch_count`), as this view counts them.
func batch_count() -> int:
	return _batch_total if detached else _pm._batch_total


## Batch `batch`'s mesh (`ProjectileBatches.batch_mesh`: MESH_HEAD or MESH_QUAD).
func batch_mesh(batch: int) -> int:
	if batch >= Manager.BATCH_BODY_FIRST:
		var body: int = (batch - Manager.BATCH_BODY_FIRST) / 2 + 1
		return _body_meshes[body - 1] if body <= _body_meshes.size() else Manager.MESH_QUAD
	return Manager.first_batch_mesh(batch)


## The body number (from 1) of a card's own shader drawing `mesh` if it was numbered
## (`ProjectileManager.body_of`), or 0: among the bodies this view knows.
func body_of(shader: Shader, mesh: int = Manager.MESH_QUAD) -> int:
	if shader == null:
		return 0
	var drawn_as: int = Manager.MESH_HEAD if mesh == Manager.MESH_HEAD else Manager.MESH_QUAD
	for at in _body_shaders.size():
		if _body_shaders[at] == shader and _body_meshes[at] == drawn_as:
			return at + 1
	return 0


## The shader card body `body` is drawn with; null for none.
func shader_of(body: int) -> Shader:
	return _body_shaders[body - 1] if body >= 1 and body <= _body_shaders.size() else null


## Hand out card body `body`'s shots each frame its batches draw any
## (`ProjectileManager.still_shots_drawn`, a `StillShotView` per batch of its pair), or stop with
## `on` false: a still body's (MESH_QUAD) or a flying one's (MESH_HEAD: its rows' place is its
## shot's, `StillShotView.way` its way; Feel's smoke plumes, `gameplay/feel/plumes.gd`). A frame costs nothing
## more for a body nobody watches. The frame's own: the drawing reads the list, no step does.
func watch_body(body: int, on: bool) -> void:
	if body < 1 or body > _body_shaders.size():
		return
	for enemy: bool in [false, true]:
		var batch: int = Manager.body_batch(body, enemy)
		if _still_views.size() <= batch:
			_still_views.resize(batch + 1)
		var still: StillShotView = null
		if on:
			still = _still_views[batch] if _still_views[batch] != null else StillShotView.new()
			still.body = body
			still.enemy = enemy
		_still_views[batch] = still


## True while card body `body`'s still shots are handed out (`watch_body`).
func body_watched(body: int) -> bool:
	var batch: int = Manager.body_batch(body, false)
	return body >= 1 and batch < _still_views.size() and _still_views[batch] != null
