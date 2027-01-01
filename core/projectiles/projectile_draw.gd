class_name ProjectileDraw
extends Object
## The projectile manager's drawing (core/projectiles/projectile_manager.gd, "Drawing"): each frame's
## rows of every batch (`update_draw`), the motes shots give off and leave as tails, the tails' groups
## and their share of the pool, and the codes a row is packed in (`row_*`, `look_*`). It reads the
## shots through the manager's `ShotView` (`view`, core/projectiles/shot_view.gd; perf plan T4-10a),
## never in the manager: the simulation's arrays below are aliases of the view's (the manager's own
## while the view is attached, its copies once detached), its numbers are the view's, and the
## native draw is handed the view. What is the drawing's own (how a slot was drawn last, the tails,
## the groups' asks, the batches, the births, the settings) it reads and writes on the manager
## (`pm`), whose VIEW lists it. No function here is the steps': what a step does for the drawing
## (`_end_tail`, a group joined and left) is the manager's.

const Manager := preload("res://core/projectiles/projectile_manager.gd")

## Not state (core/sim/README.md): the manager and its view of the shots, the job this one calls
## and the arrays it works on, each an alias (shared, never a copy) linked by `link`: the view's
## for a name in `ShotView.SIM` and for `_solids`, else the manager's own.
const DERIVED: Array[StringName] = [&"pm", &"view", &"_job_batches", &"_orbit_centre", &"_pos", &"_prev", &"_vel", &"_facing", &"_life", &"_radius", &"_ramp", &"_tag", &"_motion", &"_body", &"_seq", &"_drawn_seq", &"_drawn_radius", &"_drawn_look", &"_drawn_batch", &"_drawn_color", &"_drawn_size", &"_drawn_particles", &"_flags", &"_alive", &"_solids", &"_room_grid", &"_core", &"_look", &"_born", &"_nodes", &"_rooms", &"_buffers", &"_mirrors", &"_still_views", &"_draw_regions", &"_no_rows", &"_batch_counts", &"_body_meshes", &"_body_exact", &"_draw_out", &"_giant_slots", &"spark_births", &"_tail_from", &"_tail_carry", &"_tail_n", &"_end_births", &"_group", &"_group_count", &"_groups", &"_group_at", &"_by_group", &"_group_start", &"_group_end", &"_group_tail", &"_group_ask", &"_group_spacing", &"_group_wide", &"_group_share", &"_group_want", &"_group_frame", &"_group_seen", &"_group_sort", &"_sparks", &"_sparks_refused", &"_spark_arrays", &"_solid_slots", &"_solid_stones", &"_solid_ways"]
## Of DERIVED, the members this job keeps itself (`link` takes the rest from the manager): the
## manager's native kernel that took the sparks' numbers (`_spark_kernel`), one that refused them,
## the arrays the sparks are rolled from (SPARK_ARRAYS) and the solid shots' rows it hands the native
## draw (`_tell_solids`).
const OWN: Array[StringName] = [&"pm", &"view", &"_sparks", &"_sparks_refused", &"_spark_arrays", &"_solid_slots", &"_solid_stones", &"_solid_ways"]
## The arrays `ShotKernel.give_off_sparks` reads, in its order: this job's aliases (shared, never a copy).
const SPARK_ARRAYS: Array[StringName] = [&"_groups", &"_group_start", &"_group_end", &"_group_share", &"_by_group", &"_alive", &"_flags",
		&"_look", &"_motion", &"_pos", &"_prev", &"_vel", &"_ramp", &"_core", &"_tag", &"_born", &"_orbit_centre"]
## The most tries a frame's sparks make (`_give_off_sparks`).
const SPARK_TRIES_MOST: int = Manager.SPARK_BIRTHS_MAX * 4
## The drawing's functions (core/sim/README.md, "The line"): they read the game and write only what is drawn.
const VIEW: Array[StringName] = [&"update_draw", &"take_log", &"_lay_end", &"_give_off_sparks", &"_give_off_spark"]

var pm: Manager = null
var view: ShotView = null
var _job_batches: ProjectileBatches = null
var _orbit_centre: PackedVector2Array
var _pos: PackedVector2Array
var _prev: PackedVector2Array
var _vel: PackedVector2Array
var _facing: PackedVector2Array
var _life: PackedFloat32Array
var _radius: PackedFloat32Array
var _ramp: PackedInt32Array
var _tag: PackedInt64Array
var _motion: PackedByteArray
var _body: PackedByteArray
var _seq: PackedInt64Array
var _drawn_seq: PackedInt64Array
var _drawn_radius: PackedFloat32Array
var _drawn_look: PackedInt32Array
var _drawn_batch: PackedByteArray
var _drawn_color: PackedColorArray
var _drawn_size: PackedFloat32Array
var _drawn_particles: PackedInt32Array
var _flags: PackedInt32Array
var _alive: PackedByteArray
var _solids: Dictionary
var _room_grid: RoomGrid
var _core: PackedColorArray
var _look: PackedInt32Array
var _born: PackedFloat32Array
var _nodes: Array[MultiMeshInstance2D]
var _rooms: PackedInt32Array
var _buffers: Array[PackedFloat32Array]
var _mirrors: Array[MultiMesh]
var _still_views: Array[StillShotView]
var _draw_regions: Manager.DrawRegionsScript
var _no_rows: PackedFloat32Array
var _batch_counts: PackedInt32Array
var _body_meshes: PackedInt32Array
var _body_exact: PackedByteArray
var _draw_out: PackedInt32Array
var _giant_slots: PackedInt32Array
var spark_births: PackedFloat32Array
var _tail_from: PackedVector2Array
var _tail_carry: PackedFloat32Array
var _tail_n: PackedInt32Array
var _end_births: PackedFloat32Array
var _group: PackedInt32Array
var _group_count: PackedInt32Array
var _groups: PackedInt32Array
var _group_at: PackedInt32Array
var _by_group: PackedInt32Array
var _group_start: PackedInt32Array
var _group_end: PackedInt32Array
var _group_tail: PackedFloat32Array
var _group_ask: PackedFloat32Array
var _group_spacing: PackedFloat32Array
## Each group's spacing with room for its whole tail (`_spacing_of`).
var _group_wide: PackedFloat32Array
var _group_share: PackedFloat32Array
var _group_want: PackedFloat32Array
var _group_frame: PackedInt32Array
var _group_seen: PackedInt32Array
var _group_sort: PackedFloat32Array
var _sparks: Object = null
var _sparks_refused: Object = null
var _spark_arrays: Array = []
## The solid shots' rows of stones this frame, for the native draw (`_tell_solids`): each one's slot,
## its stones, and three vectors: the way its quads turn, the step from stone to stone and half the
## row's length (`_write_stones`'s numbers). Empty while none stands.
var _solid_slots: PackedInt32Array = PackedInt32Array()
var _solid_stones: PackedInt32Array = PackedInt32Array()
var _solid_ways: PackedVector2Array = PackedVector2Array()


## Takes the view's and the manager's arrays and the batches' job, by the names in DERIVED: again
## whenever the manager's arrays may have been replaced (`ProjectileManager._link_jobs`, after the
## view's own `link`), and when the view is detached or attached.
func link(manager: Manager) -> void:
	pm = manager
	view = manager.shot_view
	for name: StringName in DERIVED:
		if name in OWN:
			continue
		set(name, view.get(name) if name in ShotView.SIM or name == &"_solids" else manager.get(name))
	_spark_arrays.clear()
	for name: StringName in SPARK_ARRAYS:
		_spark_arrays.append(get(name))


func update_draw(fraction: float = -1.0) -> void:
	var _kernel: Object = pm._kernel
	pm.draws += 1
	# The simulation's numbers, while the view is the manager's own arrays (a copy has its own).
	view.publish(pm)
	# What the steps told of the shots since the last frame, first: the drawing's own state as the
	# steps left it.
	take_log()
	# The card bodies the steps left due, where no close caught up (a step by hand under the steps'
	# flag). Only while the drawing shares the manager's arrays: a detached view's frame may be drawn
	# beside the steps, and reads nothing of the manager's (the close caught up; perf plan T4-11g).
	if not view.detached:
		pm._catch_up_batches()
	pm.spark_birth_count = 0
	if pm._draw_node == null:
		pm.drawn = 0
		pm._end_count = 0
		pm._end_wanted = 0.0
		return
	# A shot that ended since the last frame still lays its tail's end (`_lay_ends`), even if it was
	# never drawn (fired and spent within a step).
	if view._high == 0 and pm.drawn == 0 and pm._end_count == 0:
		return
	if fraction < 0.0:
		fraction = Engine.get_physics_interpolation_fraction()
	fraction = clampf(fraction, 0.0, 1.0)
	# The shot shaders animate from the simulation's clock, as the view holds it.
	for node in _nodes:
		(node.material as ShaderMaterial).set_shader_parameter(&"sim_time", view.sim_time)
	# The native kernel counts and writes every shot where there is one; either way `_draw_out` says
	# what was written, into the kernel's buffers or the manager's. The kernel is handed the view: it
	# asks it for the shots, and for the drawing's own arrays it writes; and the solid shots' rows.
	var kernel_draw: bool = _kernel != null
	var batches: int = view._batch_total
	if kernel_draw:
		_tell_solids()
		_kernel.call(&"count_draw", view, _solid_slots, _solid_stones, _solid_ways)
	else:
		_count_batches()
	for batch in batches:
		_rooms[batch] = _fit_batch(_nodes[batch].multimesh, _buffers[batch], _rooms[batch], _batch_counts[batch])
	# Tails as motes (SPARK_TAIL): the drawing lays them, first in the frame's births.
	pm.tail_births_on = view.spark_motes
	if pm.tail_births_on and spark_births.size() < Manager.SPARK_BIRTHS_MAX * Manager.SPARK_BIRTH_STRIDE:
		spark_births.resize(Manager.SPARK_BIRTHS_MAX * Manager.SPARK_BIRTH_STRIDE)
	_plan_groups()
	if kernel_draw:
		# The drawing's numbers the kernel reads, as this frame set them.
		view.tail_births_on = pm.tail_births_on
		view.tail_births_cap = pm.tail_births_cap
		view.tail_thin_most = pm.tail_thin_most
		_kernel.call(&"draw_shots", view, fraction, _solid_slots, _solid_stones, _solid_ways)
	else:
		_draw_shots(fraction)
	_job_batches._hand_merges(kernel_draw, batches)
	_show_giants(fraction)
	pm.spark_birth_count = _draw_out[Manager.DRAW_BIRTHS]
	pm.tail_demand = _draw_out[Manager.DRAW_TAIL] + int(pm._end_wanted)
	if pm.tail_births_on:
		_lay_ends()
	pm._end_count = 0
	pm._end_wanted = 0.0
	pm.tail_births = pm.spark_birth_count
	# In a biome each batch's shots are drawn by the room they are in (`_draw_regions`); the batch's
	# own node draws none of them then, and its light and still views take them whole as before.
	var by_room: bool = _draw_regions.fit(_room_grid)
	for batch in batches:
		var out: int = _draw_out[Manager.DRAW_OUT_FIRST + batch]
		var multimesh: MultiMesh = _nodes[batch].multimesh
		var mirror: MultiMesh = _mirrors[batch] if batch < _mirrors.size() else null
		if mirror != null and mirror.instance_count != multimesh.instance_count:
			mirror.instance_count = multimesh.instance_count
		var rows: PackedFloat32Array = _no_rows
		if out > 0:
			rows = _kernel.call(&"buffer", batch) if kernel_draw else _buffers[batch]
			if not by_room:
				multimesh.buffer = rows
			if mirror != null:
				mirror.buffer = rows
			if batch < _still_views.size() and _still_views[batch] != null:
				var still: StillShotView = _still_views[batch]
				still.open(rows, out, view.sim_time)
				pm.still_shots_drawn.emit(still)
				still.close()
		if by_room:
			_draw_regions.draw(batch, _nodes[batch], rows, out, _kernel)
		multimesh.visible_instance_count = 0 if by_room else out
		if mirror != null:
			mirror.visible_instance_count = out
	var shots_out: int = _draw_out[Manager.DRAW_SHOTS]
	pm.drawn_enemy = _draw_out[Manager.DRAW_ENEMY]
	pm.drawn = shots_out
	_share_pool(_draw_out[Manager.DRAW_ASKED])
	_share_groups()
	_give_off_sparks(fraction)


## The solid shots' rows of stones as the native draw takes them (`_solid_slots` and its twins), with
## the numbers `_write_stones` draws them by.
func _tell_solids() -> void:
	# (Sized only when their count changes, so a standing wall allocates nothing.)
	var count: int = _solids.size() if view._any_solid else 0
	if _solid_slots.size() != count:
		_solid_slots.resize(count)
		_solid_stones.resize(count)
		_solid_ways.resize(count * 3)
	if count == 0:
		return
	var n: int = 0
	for slot: int in _solids:
		var solid: Manager.Solid = _solids[slot]
		_solid_slots[n] = slot
		_solid_stones[n] = solid.stones
		_solid_ways[n * 3] = solid.across
		_solid_ways[n * 3 + 1] = solid.across * solid.gap * _radius[slot]
		_solid_ways[n * 3 + 2] = ProjectileWalls.solid_half(solid, _radius[slot])
		n += 1


## Hand out the particles the drawn shots give off since the last frame, as
## births (`spark_births`; see SPARK_BIRTH_STRIDE), while something takes them. The shader's rule, rolled on the
## CPU: at each moment (SPARK_MOMENTS a second) a flying shot gives off one of its kinds, picked at
## random, at that kind's rate (SPARK_RATES) times its group's share of the pool (GROUPS). Rolled
## per birth, not per shot: for each group, a random one of its drawn shots at each of its shots x
## its share tries a moment, kept at the kind's rate, so the work follows the births (the shares
## bound them), not the shots.
func _give_off_sparks(fraction: float) -> void:
	var moment: int = floori((view.sim_time - (1.0 - fraction) * view._last_delta) * Manager.SPARK_MOMENTS)
	var moments: int = clampi(moment - pm._spark_moment, 0, 4) if pm._spark_moment >= 0 else 1
	pm._spark_moment = moment
	if not view.spark_motes or moments == 0:
		return
	if spark_births.size() < Manager.SPARK_BIRTHS_MAX * Manager.SPARK_BIRTH_STRIDE:
		spark_births.resize(Manager.SPARK_BIRTHS_MAX * Manager.SPARK_BIRTH_STRIDE)
	if view._high == 0:
		return
	var tries_left: int = SPARK_TRIES_MOST
	# The steps the frame's moments cover.
	var span: float = float(moments) / Manager.SPARK_MOMENTS / maxf(view._last_delta, 0.0001)
	# Natively with the manager's kernel: the same births from the same dice (native/src/spark_roll.h).
	var kernel: Object = _spark_kernel()
	if kernel != null:
		pm.spark_birth_count = kernel.call(&"give_off_sparks", _spark_arrays, spark_births, pm.spark_birth_count, pm._spark_rng.state, moments,
				fraction, span, view.sim_time, view._group_live)
		pm._spark_rng.state = kernel.call(&"spark_state")
		return
	for i in view._group_live:
		var group: int = _groups[i]
		var first: int = _group_start[group]
		var shots: int = _group_end[group] - first
		if shots == 0:
			continue
		var tries: int = mini(floori(float(shots * moments) * _group_share[group] + pm._spark_rng.randf()), tries_left)
		tries_left -= tries
		for n in tries:
			if not _give_off_spark(_by_group[first + pm._spark_rng.randi_range(0, shots - 1)], fraction, span):
				return


## The manager's native kernel when it rolls the sparks, handed the numbers it rolls by
## (`spark_config`) the first time; null without one, or for a kernel built before it rolled them or
## that refused the numbers (the GDScript rolls then).
func _spark_kernel() -> Object:
	var kernel: Object = pm._kernel
	if kernel == null or kernel == _sparks:
		return kernel
	if kernel == _sparks_refused or not kernel.has_method(&"give_off_sparks"):
		return null
	if not kernel.call(&"spark_configure", spark_config()):
		push_error("Projectiles: the native ShotKernel does not take the sparks' numbers; rolling them in GDScript")
		_sparks_refused = kernel
		return null
	_sparks = kernel
	return kernel


## The numbers the native kernel rolls the sparks by (`ShotKernel.spark_configure`), all the
## manager's but SPARK_TRIES_MOST.
static func spark_config() -> Dictionary:
	var config: Dictionary = {"SPARK_TRIES_MOST": SPARK_TRIES_MOST}
	var script: Script = Manager
	var constants: Dictionary = script.get_script_constant_map()
	for name: String in ["SPARK_RATES", "ORBIT_GROW", "EMITTING_MASK", "F_QUAD", "MOTION_ORBIT", "SPARK_BIRTHS_MAX", "SPARK_BIRTH_STRIDE", "SPARK_X",
			"SPARK_Y", "SPARK_BACK_X", "SPARK_BACK_Y", "SPARK_KIND", "SPARK_RAMP", "SPARK_LOOK", "SPARK_CORE", "SPARK_TAG", "SPARK_TAG_BITS",
			"SPARK_FLAG_STEP", "SPARK_FLAG_SHIFT", "SPARK_LAYER_MASK"]:
		config[name] = constants.get(name)
	return config


## One try of `_give_off_sparks` on the drawn shot in `slot`: a birth of one of its kinds, kept at
## that kind's rate. Returns false once the frame's SPARK_BIRTHS_MAX are taken.
func _give_off_spark(slot: int, fraction: float, span: float) -> bool:
	if _alive[slot] == 0 or (_flags[slot] & Manager.F_QUAD) != 0:
		return true
	var bits: int = _look[slot] & Manager.EMITTING_MASK
	var kind: int = 0
	if bits != 0:
		kind = _nth_bit(bits, pm._spark_rng.randi_range(0, _bit_count(bits) - 1)) + 1
	if pm._spark_rng.randf() >= Manager.SPARK_RATES[kind]:
		return true
	# Anywhere on the path it was drawn along since the last frame (the moments since then, back
	# from where it is drawn now): a frame's births never gather in one part of each step, so a
	# held stream of shots does not line them up (the owner, 2026-11-05).
	var step: Vector2 = _pos[slot] - _prev[slot]
	var at: Vector2 = _prev[slot] + step * (fraction - pm._spark_rng.randf() * span)
	var back: Vector2 = -step
	if _motion[slot] == Manager.MOTION_ORBIT:
		at = ProjectileMoves.orbit_drawn_at(view.sim_time, _born[slot], _orbit_centre[slot], at)
		back = -_vel[slot]
	return _add_birth(at, back.normalized(), kind, _ramp[slot], _look[slot], _core[slot], _tag[slot])


## One birth (SPARK_BIRTH_STRIDE floats; see there): a particle of look kind `kind` at `at`, given
## off back along `back`, from a shot of the caster's `ramp`, the look `look` and the core colour
## `core`, of the spell tagged `tag` (S2). Returns false once the frame's SPARK_BIRTHS_MAX are taken.
func _add_birth(at: Vector2, back: Vector2, kind: int, ramp: int, look: int, core: Color, tag: int) -> bool:
	_put_birth(spark_births, pm.spark_birth_count, at, back, kind, ramp, look, core, tag)
	pm.spark_birth_count += 1
	return pm.spark_birth_count < Manager.SPARK_BIRTHS_MAX


## Write a birth (see `_add_birth`) as birth `n` of `births`.
static func _put_birth(births: PackedFloat32Array, n: int, at: Vector2, back: Vector2, kind: int, ramp: int, look: int, core: Color, tag: int) -> void:
	var i: int = n * Manager.SPARK_BIRTH_STRIDE
	births[i + Manager.SPARK_X] = at.x
	births[i + Manager.SPARK_Y] = at.y
	births[i + Manager.SPARK_BACK_X] = back.x
	births[i + Manager.SPARK_BACK_Y] = back.y
	births[i + Manager.SPARK_KIND] = float(kind)
	births[i + Manager.SPARK_RAMP] = Manager.birth_ramp(ramp, look)
	births[i + Manager.SPARK_LOOK] = Manager.birth_look(look)
	births[i + Manager.SPARK_CORE] = core.r
	births[i + Manager.SPARK_CORE + 1] = core.g
	births[i + Manager.SPARK_CORE + 2] = core.b
	births[i + Manager.SPARK_TAG] = float(tag & ((1 << Manager.SPARK_TAG_BITS) - 1))
	births[i + Manager.SPARK_TAG + 1] = float(tag >> Manager.SPARK_TAG_BITS)


static func _bit_count(bits: int) -> int:
	var n: int = 0
	while bits != 0:
		bits &= bits - 1
		n += 1
	return n


## The place of the `n`-th set bit of `bits` (0 the lowest).
static func _nth_bit(bits: int, n: int) -> int:
	var at: int = 0
	while bits != 0:
		if bits & 1 == 1:
			if n == 0:
				return at
			n -= 1
		bits >>= 1
		at += 1
	return 0


## A giant's flags in its row, `age` seconds after it was born: what is left of its kindling in their fraction.
static func young_flags(flags: int, age: float) -> float:
	return float(flags) + Manager.GIANT_YOUNG * clampf(1.0 - age / Manager.GIANT_KINDLE, 0.0, 1.0)


## The players' giants this frame, told to the enemy shots' shaders (`ShotGiants`): nothing while there are none.
func _show_giants(fraction: float) -> void:
	var giants: ShotGiants = pm.giants
	if not giants.due(_draw_out[Manager.DRAW_GIANTS], view.sim_time):
		return
	giants.open()
	for n in _draw_out[Manager.DRAW_GIANTS]:
		var slot: int = _giant_slots[n]
		var at: Vector2 = _prev[slot].lerp(_pos[slot], fraction)
		if _motion[slot] == Manager.MOTION_ORBIT:
			at = ProjectileMoves.orbit_drawn_at(view.sim_time, _born[slot], _orbit_centre[slot], at)
		giants.see(at, _radius[slot])
	giants.close(view.sim_time)
	giants.tell(_nodes[Manager.BATCH_ENEMY].material as ShaderMaterial)
	for body in range(1, _body_meshes.size() + 1):
		var node: MultiMeshInstance2D = _nodes[Manager.body_batch(body, true)]
		if node != null and _body_meshes[body - 1] == Manager.MESH_HEAD:
			giants.tell(node.material as ShaderMaterial)


## `update_draw`'s writing (what `ShotKernel.draw_shots` does natively): every live shot into the
## manager's batch buffers at `fraction` of the last step; `_draw_out` gets the instances written per
## batch (BATCH_*), the particles asked for, the players' giants (their slots in `_giant_slots`), the shots drawn, the enemy
## shots drawn, the tail births laid and the tail asked for. `_count_batches` brought each shot's drawn data up to date.
func _draw_shots(fraction: float) -> void:
	var batches: int = view._batch_total
	var now: float = view.sim_time
	for batch in batches:
		_draw_out[Manager.DRAW_OUT_FIRST + batch] = 0
	pm._tail_wanted = 0.0
	pm._tail_thin = 0
	var asked: int = 0
	var giants_seen: int = 0
	for slot in view._high:
		if _alive[slot] == 0:
			continue
		var motion: int = _motion[slot]
		var at: Vector2 = _prev[slot].lerp(_pos[slot], fraction)
		if motion == Manager.MOTION_ORBIT:
			at = ProjectileMoves.orbit_drawn_at(now, _born[slot], _orbit_centre[slot], at)
		var batch: int = _drawn_batch[slot]
		var look_data: Color = _drawn_color[slot]
		asked += _drawn_particles[slot]
		var group: int = _group[slot]
		_group_ask[group] += float(maxi(_drawn_particles[slot], 1))
		_by_group[_group_end[group]] = slot
		_group_end[group] += 1
		if (_flags[slot] & Manager.F_QUAD) != 0:
			# Only a rune's quad turns with the shot (a bolt's head is a `+` whatever way it flies).
			var dir: Vector2 = way_of(_facing[slot], _vel[slot])
			_draw_out[Manager.DRAW_OUT_FIRST + batch] = _write_stones(_buffers[batch], _draw_out[Manager.DRAW_OUT_FIRST + batch], slot, dir, _drawn_size[slot], at, look_data)
			continue
		var flags: int = Manager.HEAD_LIVE
		var row: int = _draw_out[Manager.DRAW_OUT_FIRST + batch] * Manager.DRAW_STRIDE
		var buffer: PackedFloat32Array = _buffers[batch]
		_write_head(buffer, row, at, flags, look_data, _core[slot], _pos[slot] - _prev[slot], _radius[slot])
		if _radius[slot] >= Manager.GIANT_FROM:
			buffer[row + 5] = young_flags(flags, now - _born[slot])
			if giants_seen < Manager.GIANTS_MOST and Manager.is_hat_ramp(_ramp[slot]):
				_giant_slots[giants_seen] = slot
				giants_seen += 1
		_draw_out[Manager.DRAW_OUT_FIRST + batch] += 1
		if pm.tail_births_on:
			_lay_tail(slot, at)
	var shots: int = 0
	var enemy_shots: int = 0
	for batch in batches:
		shots += _draw_out[Manager.DRAW_OUT_FIRST + batch]
		if Manager.batch_on_enemy_layer(batch):
			enemy_shots += _draw_out[Manager.DRAW_OUT_FIRST + batch]
	_draw_out[Manager.DRAW_SHOTS] = shots
	_draw_out[Manager.DRAW_ENEMY] = enemy_shots
	_draw_out[Manager.DRAW_ASKED] = asked
	_draw_out[Manager.DRAW_GIANTS] = giants_seen
	_draw_out[Manager.DRAW_BIRTHS] = pm.spark_birth_count
	_draw_out[Manager.DRAW_TAIL] = int(pm._tail_wanted)


## Lay the tail of the shot in `slot`, drawn at `at` this frame, as births (SPARK_TAIL; what
## `ShotKernel.draw_shots` does natively, to the bit): along the path from where it was drawn last
## frame, one at its next tail point and every spacing of its group (`_group_spacing`) x 0.5 to 1.5 pixels on from there
## (`tail_hash` of its sequence and its count), while the frame's most lasts (`tail_births_cap`,
## and `tail_thin_most` for a thinned group's; see TAIL_FRESH). A jump
## longer than TAIL_JUMP (a teleport) lays none. An infused shot gives TAIL_PLAYER_SHARE of its
## tail its caster's colours (a white core, so the motes take its hat ramp).
func _lay_tail(slot: int, at: Vector2) -> void:
	var from: Vector2 = _tail_from[slot]
	_tail_from[slot] = at
	pm._tail_wanted += _lay_path(slot, from, at, false, _seq[slot], _core[slot], _group[slot], _ramp[slot], _look[slot], _tag[slot])


## The rows the steps wrote since they were last taken (`ShotDrawLog`, perf plan T4-10a), in order,
## into the drawing's own per-slot state, then forgotten: a new shot's tail starts at its origin from
## its own phase, a jump moves it with no tail across, an ended shot lays its last stretch
## (`_lay_end`), a restyled one is drawn again from its batch. At the start of the drawing's frame
## (`update_draw`), before anything is drawn; a test that reads the tails' state with no frame
## drawn calls it too, and so does the tick's close past the log's most (`ShotDrawLog.MOST_HELD`,
## `ProjectileManager.hand_views`; a step only when it is stepped by hand, with no Tick). The rows are the view's (`ShotView.draw_log`): the
## manager's own log while attached, the rows handed over with each copy once detached.
func take_log() -> void:
	var told: ShotDrawLog = view.draw_log
	var count: int = told.rows
	if count == 0:
		return
	var kinds: PackedByteArray = told.kind
	var slots: PackedInt32Array = told.slot
	var places: PackedVector2Array = told.at
	for row in count:
		var slot: int = slots[row]
		match kinds[row]:
			ShotDrawLog.BORN:
				_tail_from[slot] = places[row]
				_tail_carry[slot] = Manager.TAIL_SPACING * tail_hash(told.seq[row], -1)
				_tail_n[slot] = 0
			ShotDrawLog.JUMP:
				_tail_from[slot] = places[row]
			ShotDrawLog.ENDED:
				_lay_end(told, row)
				if told.radius[row] >= Manager.GIANT_FROM and Manager.is_hat_ramp(told.ramp[row]):
					pm.giants.take(told, row, view.sim_time)
			ShotDrawLog.RESTYLE:
				_drawn_seq[slot] = -1
	told.clear()


## The ENDED row `row` of `log` (`_end_tail`): its shot's last stretch, from where its tail had got
## to (its slot's tail state is still its own: the rows are taken in order) to where it ended, into
## `_end_births`, while tails are laid as motes.
func _lay_end(log: ShotDrawLog, row: int) -> void:
	if not pm.tail_births_on:
		return
	if _end_births.size() < pm.tail_births_cap * Manager.SPARK_BIRTH_STRIDE:
		_end_births.resize(pm.tail_births_cap * Manager.SPARK_BIRTH_STRIDE)
	var slot: int = log.slot[row]
	pm._end_wanted += _lay_path(slot, _tail_from[slot], log.at[row], true, log.seq[row], log.core[row], log.group[row], log.ramp[row], log.look[row], log.tag[row])


## Lay the tail of the shot in `slot` along the path from `from` to `at` (see `_lay_tail`), from its
## next tail point; `ending`: the last stretch of a shot that ended (`_lay_end`), into
## `_end_births`, else into the frame's births. The shot's `seq`, colour `core`, tail `group`,
## `ramp`, `look` bits and spell `tag` are handed (an ended shot's slot may be another's). Returns
## the tail it asked for (births at TAIL_SPACING); none across a jump.
func _lay_path(slot: int, from: Vector2, at: Vector2, ending: bool, seq: int, core: Color, group: int, ramp: int, look: int, tag: int) -> float:
	var way: Vector2 = at - from
	var d: float = way.length()
	if not (d > 0.0) or d > Manager.TAIL_JUMP:
		return 0.0
	_group_tail[group] += d / Manager.TAIL_SPACING
	var spacing: float = _group_spacing[group]
	var thinned: bool = spacing > Manager.TAIL_SPACING
	var carry: float = _tail_carry[slot]
	var n: int = _tail_n[slot]
	var mixed: bool = not (core.r > 0.99 and core.g > 0.99 and core.b > 0.99)
	var back: Vector2 = way / -d
	var code: int = Manager.tail_code(seq)
	while carry < d:
		if ending:
			if pm._end_count >= pm.tail_births_cap:
				carry = d
				break
		elif pm.spark_birth_count >= pm.tail_births_cap or (thinned and pm._tail_thin >= pm.tail_thin_most):
			carry = d
			break
		var colour: Color = core
		if mixed and tail_hash(seq, n * 2) < Manager.TAIL_PLAYER_SHARE:
			colour = Color.WHITE
		if ending:
			_put_birth(_end_births, pm._end_count, from.lerp(at, carry / d), back, code, ramp, look, colour, tag)
			pm._end_count += 1
		else:
			_add_birth(from.lerp(at, carry / d), back, code, ramp, look, colour, tag)
			pm._tail_thin += 1 if thinned else 0
		carry += spacing * (0.5 + tail_hash(seq, n * 2 + 1))
		n += 1
	_tail_carry[slot] = carry - d
	_tail_n[slot] = n
	return d / Manager.TAIL_SPACING


## After the drawn shots' tails: the ended shots' last stretches (`_end_tail`), while the frame's
## most lasts (`tail_births_cap`; they come last, so they never cut a flying shot's tail).
func _lay_ends() -> void:
	var take: int = clampi(pm.tail_births_cap - pm.spark_birth_count, 0, pm._end_count)
	if take > 0:
		var into: int = pm.spark_birth_count * Manager.SPARK_BIRTH_STRIDE
		for i in take * Manager.SPARK_BIRTH_STRIDE:
			spark_births[into + i] = _end_births[i]
		pm.spark_birth_count += take
	pm._end_count = 0
	pm._end_wanted = 0.0


## A number from 0 up to 1 for the pair (`a`, `b`), the same every time (and in the native
## kernel): the tails' dice (`_lay_tail`).
static func tail_hash(a: int, b: int) -> float:
	# Every product stays below 2^63, so GDScript's ints and the kernel's agree.
	var h: int = ((a & 0xFFFFFFFF) * 374761393 + (b & 0xFFFFFFFF) * 668265263) & 0xFFFFFFFF
	h = ((h ^ (h >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
	h = ((h ^ (h >> 16)) * 0x45D9F3B) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777216.0


## Before the drawing: place each live group's shots in `_by_group` (the drawing fills them in) and
## share the frame's tail births out among the groups (see GROUPS). A group's ask is the tail it
## asked for last frame, scaled by its shots now against then (a Storm that split since asks for
## that much more); a group new since the last frame asks for nothing yet, so a new cast's tail is
## whole from its first frame. The fair level shares TAIL_FRESH less than the most; a group's
## spacing is TAIL_SPACING, wider by its ask over the level, and the thinned groups lay at most
## the level each (`tail_thin_most`).
func _plan_groups() -> void:
	pm._draw_frame += 1
	var live: int = view._group_live
	if _group_sort.size() != live:
		_group_sort.resize(live)
	var at: int = 0
	for i in live:
		var group: int = _groups[i]
		var count: int = _group_count[group]
		_group_wide[group] = _spacing_of(group)
		_group_start[group] = at
		_group_end[group] = at
		at += count
		var want: float = 0.0
		if _group_frame[group] == pm._draw_frame - 1 and _group_seen[group] > 0:
			want = _group_tail[group] * float(count) / float(_group_seen[group]) * Manager.TAIL_SPACING / _group_wide[group]
		_group_want[group] = want
		_group_sort[i] = want
		_group_frame[group] = pm._draw_frame
		_group_seen[group] = count
		_group_tail[group] = 0.0
		_group_ask[group] = 0.0
	_group_sort.sort()
	var level: float = maxf(Manager.fair_level(_group_sort, float(pm.tail_births_cap) * (1.0 - Manager.TAIL_FRESH)), 0.0001)
	var thin: float = 0.0
	pm.tail_spacing = Manager.TAIL_SPACING
	for i in live:
		var group: int = _groups[i]
		_group_spacing[group] = _group_wide[group] * maxf(1.0, _group_want[group] / level)
		pm.tail_spacing = maxf(pm.tail_spacing, _group_spacing[group])
		if _group_spacing[group] > Manager.TAIL_SPACING:
			thin += level
	pm.tail_thin_most = ceili(thin)


## How far apart a group's tail is laid with room for all of it: wider for orbs (`LOOK_ORB`), whose body is what is to be
## seen. Read from a shot it had last frame.
func _spacing_of(group: int) -> float:
	if _group_frame[group] != pm._draw_frame - 1 or _group_seen[group] <= 0:
		return Manager.TAIL_SPACING
	var slot: int = _by_group[_group_start[group]]
	return Manager.ORB_TAIL_SPACING if _drawn_look[slot] & Manager.LOOK_ORB == Manager.LOOK_ORB else Manager.TAIL_SPACING


## After the drawing: each group's share of the particles it asked for (`_group_share`, for
## `_give_off_sparks`): the pool's count shared out fairly among the groups (see GROUPS).
func _share_groups() -> void:
	var live: int = view._group_live
	for i in live:
		_group_sort[i] = _group_ask[_groups[i]]
	_group_sort.sort()
	var level: float = Manager.fair_level(_group_sort, float(maxi(pm.tailless_particle_cap, 0)))
	for i in live:
		var group: int = _groups[i]
		var ask: float = _group_ask[group]
		_group_share[group] = 1.0 if ask <= level else level / ask


## Write the rune quad of the still shot in `slot` drawn at `at` into `buffer` from instance
## `out` on, one for each stone of a solid shot's row; returns the instance after the last. A solid
## shot's quads turn along its row (`Solid.across`), so its card's shader knows which way the row
## runs (the wall's seam; its shader draws upright whichever way its quad turns).
func _write_stones(buffer: PackedFloat32Array, out: int, slot: int, dir: Vector2, size: float, at: Vector2, look_data: Color) -> int:
	var stones: int = 1
	var step: Vector2 = Vector2.ZERO
	if view._any_solid and _solids.has(slot):
		var solid: Manager.Solid = _solids[slot]
		dir = solid.across
		stones = solid.stones
		step = solid.across * solid.gap * _radius[slot]
		at -= ProjectileWalls.solid_half(solid, _radius[slot])
	var code: float = still_code(view.sim_time - _born[slot], _life[slot])
	# Its body to the world (`ProjectileManager._kind_of`).
	var kind: int = Manager.KIND_RUNE if (_flags[slot] & Manager.F_QUAD) != 0 else Manager.KIND_BOLT
	# A batch holds the cap at most: stones past it are not drawn.
	for n in mini(stones, buffer.size() / Manager.DRAW_STRIDE - out):
		var i: int = out * Manager.DRAW_STRIDE
		_write_quad(buffer, i, dir, size, at + step * n, look_data, _core[slot], kind, 0.0, code)
		out += 1
	return out


## Work out what `update_draw` keeps for the shot in `slot` (see `_drawn_seq`).
func _remember_drawn(slot: int) -> void:
	_drawn_seq[slot] = _seq[slot]
	_drawn_radius[slot] = _radius[slot]
	_drawn_look[slot] = _look[slot]
	_drawn_batch[slot] = _batch_of(slot)
	_drawn_color[slot] = Manager.look_color(_ramp[slot], Manager.look_core_zoom(_radius[slot]), _look[slot])
	var batch: int = _drawn_batch[slot]
	_drawn_size[slot] = size_for(batch, _body[slot], _radius[slot], _body_exact)
	_drawn_particles[slot] = particles_of(_look[slot])


## Share the spark pool out for a frame that asked for `asked` particles (see
## TAILLESS_PARTICLE_CAP): past the pool's count every shot's births thin alike.
func _share_pool(asked: int) -> void:
	pm.particle_demand = asked
	var cap: float = float(maxi(pm.tailless_particle_cap, 0))
	pm.particle_share = 1.0 if asked <= 0 else minf(1.0, cap / float(asked))
	for node in _nodes:
		_set_shares(node)


func _set_shares(node: MultiMeshInstance2D) -> void:
	var material: ShaderMaterial = node.material as ShaderMaterial
	material.set_shader_parameter(&"particle_share", pm.particle_share)


## How many particles the pool is asked for by a shot with the packed `look`: 4 + 2 per
## emitting kind (every kind but the weave, which changes the body), at most 12; none for a
## plain shot. The shot shaders that give particles off (`shot_still.gdshader` and every card's
## own shot shader) hold the same rule; keep them equal.
static func particles_of(look: int) -> int:
	if look == 0:
		return 0
	var bits: int = look & Manager.EMITTING_MASK
	var kinds: int = 0
	while bits != 0:
		bits &= bits - 1
		kinds += 1
	if kinds == 0:
		return 0
	return mini(4 + 2 * kinds, Manager.PARTICLES_PER_SHOT_MAX)


## Which draw batch a live slot belongs to (BATCH_*), by its ramp and body. The one rule both the counting and the writing use, so a batch
## always has the room its writes need.
func _batch_of(slot: int) -> int:
	return batch_for(_body[slot], (_flags[slot] & Manager.F_QUAD) != 0, _ramp[slot], _body_meshes)


## The batch of a shot of card body `body`, still or not (`quad`), of ramp `ramp`, with the bodies' `meshes`.
static func batch_for(body: int, quad: bool, ramp: int, meshes: PackedInt32Array) -> int:
	# A card body draws its shot only while the shot's motion is written as the body's mesh; a shot
	# whose motion changed past it (or a card's shader numbered for the other mesh) draws plain.
	if body > 0 and meshes[body - 1] == (Manager.MESH_QUAD if quad else Manager.MESH_HEAD):
		return Manager.body_batch(body, not Manager.is_hat_ramp(ramp))
	if not Manager.is_hat_ramp(ramp):
		return Manager.BATCH_ENEMY_STILL if quad else Manager.BATCH_ENEMY
	return Manager.BATCH_STILL if quad else Manager.BATCH_BOLT


## How wide the quad of a still shot of `radius` is in batch `batch`: a card body whose hit is drawn exactly
## (`exacts`, by body) has its own.
static func size_for(batch: int, body: int, radius: float, exacts: PackedByteArray) -> float:
	var exact: bool = batch >= Manager.BATCH_BODY_FIRST and body > 0 and body <= exacts.size() and exacts[body - 1] != 0
	return Manager.exact_size(radius) if exact else Manager.look_size(radius)


## The way a still shot's quad is turned: as it faces, else as it goes.
static func way_of(facing: Vector2, velocity: Vector2) -> Vector2:
	if facing.length_squared() > 0.0:
		return facing
	return velocity.normalized() if velocity.length_squared() > 0.0 else Vector2.RIGHT


## Count the live shots each batch will draw into _batch_counts, indexed by BATCH_*, and bring
## each live shot's drawn data up to date (`_drawn_seq`). One extra pass over the live slots: the
## price of sizing before writing.
func _count_batches() -> void:
	_batch_counts.fill(0)
	var solid_shots: bool = view._any_solid
	for slot in view._high:
		if _alive[slot] != 0:
			if _drawn_seq[slot] != _seq[slot] or _drawn_radius[slot] != _radius[slot] or _drawn_look[slot] != _look[slot]:
				_remember_drawn(slot)
			# A solid shot draws a quad for every stone of its row.
			_batch_counts[_drawn_batch[slot]] += 1 if not solid_shots or not _solids.has(slot) else (_solids[slot] as Manager.Solid).stones


## Size a batch's MultiMesh and buffer to draw `used` shots; returns the new room.
## The room stays while `used` fits and is more than a quarter of it, else it becomes
## `used` rounded up to a power of two (at least MIN_BATCH, at most the cap). An empty
## batch keeps its room: nothing is uploaded for it, and it does not reallocate when it
## flickers between empty and busy. The MultiMesh buffer must be exactly instance_count
## x DRAW_STRIDE floats, so a smaller upload means a smaller MultiMesh. The buffer is
## shared, not copied, so resizing it here resizes the caller's.
func _fit_batch(multimesh: MultiMesh, buffer: PackedFloat32Array, room: int, used: int, limit: int = -1) -> int:
	if used == 0 or (used <= room and used * 4 > room):
		return room
	var wanted: int = Manager.MIN_BATCH
	while wanted < used:
		wanted *= 2
	wanted = mini(wanted, view._cap if limit < 0 else limit)
	if wanted != room:
		multimesh.instance_count = wanted
		buffer.resize(wanted * Manager.DRAW_STRIDE)
	return wanted


## The code of a still shot `age` seconds old with `left` seconds of life (see STILL_START): how far
## through its start it is, or (negative) how far through its end, 0 between. Its end is told once
## it has less life left than it has lived, so a short life is half coming and half going. A time
## out of order (a negative age) is 0.
static func still_code(age: float, left: float) -> float:
	if age < 0.0:
		return 0.0
	if left < Manager.STILL_END and left < age:
		return -(Manager.TRACE_FROM + Manager.TRACE_SPAN * (1.0 - maxf(left, 0.0) / Manager.STILL_END))
	if age < Manager.STILL_START:
		return Manager.TRACE_FROM + Manager.TRACE_SPAN * age / Manager.STILL_START
	return 0.0


## Write one quad at float index `i` of `buffer` (packed arrays are shared, not copied):
## Transform2D(dir * length, dir.orthogonal() * d, centre), row by row, then the colour and the
## colour of the core (custom data). A square quad (`length` 0) is centred on `at`; a long one
## reaches `diameter` / 2 ahead of `at` and the rest behind it (a bolt and its tail).
## `kind` (0 the texture, KIND_BOLT or KIND_RUNE; at most KIND_MAX) and `code`
## (above -0.5 and below 0.5: a still shot's clock, `still_code`) go in the alpha of the
## custom data as 1 - (kind + code) / 16, which the shot shaders read back.
static func _write_quad(buffer: PackedFloat32Array, i: int, dir: Vector2, diameter: float, at: Vector2, color: Color, core: Color, kind: int, length: float = 0.0, code: float = 0.0) -> void:
	assert(kind >= 0 and kind <= Manager.KIND_MAX, "the kind must fit the alpha encoding")
	assert(code > -0.5 and code < 0.5, "the code must round away from the kind")
	var along: float = diameter
	var centre: Vector2 = at
	if length > 0.0:
		along = length
		centre = at - dir * (length - diameter) * 0.5
	buffer[i] = dir.x * along
	buffer[i + 1] = dir.y * diameter
	buffer[i + 2] = 0.0
	buffer[i + 3] = centre.x
	buffer[i + 4] = dir.y * along
	buffer[i + 5] = -dir.x * diameter
	buffer[i + 6] = 0.0
	buffer[i + 7] = centre.y
	buffer[i + 8] = color.r
	buffer[i + 9] = color.g
	buffer[i + 10] = color.b
	buffer[i + 11] = color.a
	buffer[i + 12] = core.r
	buffer[i + 13] = core.g
	buffer[i + 14] = core.b
	buffer[i + 15] = 1.0 - (kind + code) / Manager.KIND_STEPS


## Write a live shot's instance at float index `i` of `buffer`: its data in the transform, which
## `shot_head.gdshader` reads back (its quads are placed from it; the batch sits untransformed at
## the origin): the head `at`, its hit radius `radius`, the way it flies `way`, its flags, the
## colour and the core.
static func _write_head(buffer: PackedFloat32Array, i: int, at: Vector2, flags: int, color: Color, core: Color, way: Vector2, radius: float) -> void:
	buffer[i] = radius
	buffer[i + 1] = way.x
	buffer[i + 2] = 0.0
	buffer[i + 3] = at.x
	buffer[i + 4] = way.y
	buffer[i + 5] = float(flags)
	buffer[i + 6] = 0.0
	buffer[i + 7] = at.y
	buffer[i + 8] = color.r
	buffer[i + 9] = color.g
	buffer[i + 10] = color.b
	buffer[i + 11] = color.a
	buffer[i + 12] = core.r
	buffer[i + 13] = core.g
	buffer[i + 14] = core.b
	buffer[i + 15] = 1.0 - float(Manager.KIND_BOLT) / Manager.KIND_STEPS
