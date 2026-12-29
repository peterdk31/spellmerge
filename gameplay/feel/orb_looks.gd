class_name OrbLooks
extends Node2D
## Ball lightning: an enemy's shot of lightning that is slow and large (`WANTED`, by the looks its cards give it),
## drawn over its bolt as a ball as large as it hits: a white core, a halo that breathes, a jagged rim where it hurts,
## a tail, and its light on the floor. In its last seconds (LAST) it swells and flickers faster: how long it still
## has can be seen.
##
## Two batches of a row a ball (`orb.gdshader`), read from the shots' own view (`ShotView`). The shots are looked
## through LOOKED at a time for new balls, so many shots cost no more than a few. View only.

const VIEW_ONLY: bool = true
const Manager := preload("res://core/projectiles/projectile_manager.gd")
const Batches := preload("res://core/projectiles/batches.gd")
const SHADER: Shader = preload("res://gameplay/feel/orb.gdshader")
const WANTED: Array[StringName] = [&"sparks", &"drift", &"glints"]
const LOOKED: int = 256
const MOST: int = 96
const LAST: float = 1.6
## Seconds a new ball takes to its full look, and one that is no enemy's any more (thrown back) to lose it.
const GROWS: float = 0.35
## Half a quad, in the ball's radius: room for its halo and its tail (the shader's own).
const ROOM: float = 4.0
const STRIDE: int = 16

## The "Flashes" setting: off, a ball swells and never flickers, and its small lightning moves slowly.
var flashes: bool = true
var _wanted: int = 0
var _slots: PackedInt32Array = PackedInt32Array()
var _seqs: PackedInt64Array = PackedInt64Array()
var _ages: PackedFloat32Array = PackedFloat32Array()
var _ends: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _clock: float = 0.0
var _batch: MultiMesh = null
var _rows: PackedFloat32Array = PackedFloat32Array()
var _looks: Array[ShaderMaterial] = []


func _init() -> void:
	name = "OrbLooks"
	for id: StringName in WANTED:
		_wanted |= 1 << (LookNames.layer_of(id) - 1)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_batch = Batches.multimesh()
	_batch.use_colors = true
	_batch.use_custom_data = true
	_batch.mesh = quad
	_batch.instance_count = MOST
	_batch.visible_instance_count = 0
	_rows.resize(MOST * STRIDE)
	for on_floor: bool in [true, false] as Array[bool]:
		var look := ShaderMaterial.new()
		look.shader = SHADER
		look.set_shader_parameter(&"on_floor", 1.0 if on_floor else 0.0)
		_looks.append(look)
		var drawn := MultiMeshInstance2D.new()
		drawn.multimesh = _batch
		drawn.material = look
		drawn.z_as_relative = false
		drawn.z_index = RoomBase.FLOOR_Z + 1 if on_floor else Manager.DRAW_Z + 1
		add_child(drawn)


## How many balls are drawn, of those whose radius is `least` px or more (tests).
func shown(least: float = 0.0) -> int:
	var count: int = 0
	for n in _slots.size():
		count += int(_rows[n * STRIDE + 12] >= least)
	return count


## The balls of `view` (null: none) at `fraction` between the last two ticks, `delta` real seconds on.
func step(view: ShotView, delta: float, fraction: float) -> void:
	_clock = fmod(_clock + delta, 3600.0)
	if view != null:
		_drop_gone(view, delta)
		_find_new(view)
	else:
		_slots.clear()
		_seqs.clear()
		_ages.clear()
		_ends.clear()
	_batch.visible_instance_count = _slots.size()
	if _slots.is_empty():
		return
	for n in _slots.size():
		_ages[n] += delta
		_write(view, n, fraction)
	_batch.buffer = _rows
	for look: ShaderMaterial in _looks:
		look.set_shader_parameter(&"t", _clock)
		look.set_shader_parameter(&"flicker", 1.0 if flashes else 0.0)


func _is_ball(view: ShotView, slot: int) -> bool:
	return view.is_alive(slot) and (view.get_look_of(slot) & _wanted) == _wanted and not Manager.is_hat_ramp(view._ramp[slot])


func _drop_gone(view: ShotView, delta: float) -> void:
	for n in range(_slots.size() - 1, -1, -1):
		var same: bool = view.is_alive(_slots[n]) and view.get_seq_of(_slots[n]) == _seqs[n]
		if same and not _is_ball(view, _slots[n]):
			_ages[n] = minf(_ages[n], GROWS) - 2.0 * delta
			same = _ages[n] > 0.0
		if not same:
			_slots.remove_at(n)
			_seqs.remove_at(n)
			_ages.remove_at(n)
			_ends.remove_at(n)


func _find_new(view: ShotView) -> void:
	var high: int = view.slot_high()
	# Each slot by its look alone, and only one with a ball's looks is asked the rest: this goes through
	# every shot flying, every frame, and hardly ever finds one.
	var shot_looks: PackedInt32Array = view._look
	var held: int = shot_looks.size()
	var wanted: int = _wanted
	var at: int = _next
	for i in mini(LOOKED, high):
		at += 1
		if at >= high:
			at = 0
		if at >= held or (shot_looks[at] & wanted) != wanted:
			continue
		if _slots.size() < MOST and _is_ball(view, at) and not _slots.has(at):
			_slots.append(at)
			_seqs.append(view.get_seq_of(at))
			_ages.append(0.0)
			_ends.append(0.0)
	_next = at


func _write(view: ShotView, n: int, fraction: float) -> void:
	var slot: int = _slots[n]
	var place: Vector2 = view._prev[slot].lerp(view._pos[slot], fraction)
	var radius: float = view.get_radius_of(slot)
	var way: Vector2 = view._vel[slot].normalized()
	var i: int = n * STRIDE
	var half: float = radius * ROOM
	_rows[i] = half
	_rows[i + 1] = 0.0
	_rows[i + 2] = 0.0
	_rows[i + 3] = place.x
	_rows[i + 4] = 0.0
	_rows[i + 5] = half
	_rows[i + 6] = 0.0
	_rows[i + 7] = place.y
	_rows[i + 8] = way.x * 0.5 + 0.5
	_rows[i + 9] = way.y * 0.5 + 0.5
	_rows[i + 10] = 0.0
	_rows[i + 11] = 1.0
	_rows[i + 12] = radius
	# One thrown back has a new life: it fades as it was.
	if _is_ball(view, slot):
		_ends[n] = clampf(1.0 - view._life[slot] / LAST, 0.0, 1.0)
	_rows[i + 13] = _ends[n]
	_rows[i + 14] = float(_seqs[n] % 97)
	_rows[i + 15] = smoothstep(0.0, GROWS, _ages[n])
