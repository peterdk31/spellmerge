extends MultiMeshInstance2D
## Smoke plumes (the owner, 2026-12-17: one plume, used wherever smoke clearly belongs): soft,
## billowing columns of smoke, each a stream of puffs that grow, drift, rise, thin and fade
## (`PlumeKind`, content/plumes/: a new use is a new file). Drawn only: nothing in the game reads a
## puff, its dice are its own (`FeelDice`) and it runs on Feel's clock.
##
## What raises one, each through the one writer `give_off`:
## - a carrier's flying shots (`PlumeKind.carriers`): the card's own shader's body is watched
##   (`ShotView.watch_body`) and each of its shots drawn trails its kinds behind it (`see`); a
##   carrier Feel draws itself (a Lob's ball up its arc, `lob_looks.gd`) is trailed by its drawer
##   (`trail`);
## - a body with a status (`PlumeKind.statuses`; `status`, from Feel's statuses);
## - a cue's `plume` part (`stand`: a plume left standing where it played for its seconds, thinning
##   as they run out, pushed off one way or each its own: a burst's smoke, a rocket's back-blast, a
##   slam's dust);
## - a `MoteSource` naming one (`MoteSource.plume`): a fire pit, a burst barrel's wreck
##   (`gameplay/feel/source_motes.gd`), burning ground (a cover state's stream, `cover_motes.gd`,
##   a few cells a room).
##
## Every puff is one row of a ring of CAP rows in one batch (`Batches.multimesh()`, drawn by
## `plume.gdshader`, which works its flight, size and colour out from its birth): a puff is written
## once, when it is born, and the ring is handed to the batch only in a frame that wrote one. How many
## are born is the kind's `rate` times `share` (the "Effects" row's `plume_share`, the "Particle
## amount" and the split's share, `Spectacle`), so Low effects thin every plume; with particles off
## none is born. Nothing is allocated once the ring is made.
##
## It is drawn among the world, just under the spell light (`Spectacle.LIGHT_Z`), so a dark room
## darkens its smoke as it darkens the floor, over the bodies and under the shots, motes and flashes.

const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const SHADER: Shader = preload("res://gameplay/feel/plume.gdshader")

const VIEW_ONLY: bool = true

## The puffs the ring holds (the most alive at once), and the floats a row holds: its transform (8,
## the flight's numbers in full floats) and its colour (4, its kind, seed, size and strength).
const CAP: int = 1024
const STRIDE: int = 12
## A kind's texels in the shader's table (`kind_table`): its three colours, then (size at birth,
## size at the end, rise, drag) and (drift, billow, fade-in, 0).
const KIND_COLUMNS: int = 5
## The code a row's kind is written in (its share of it, as a colour channel; the shader's KIND_CODE).
const KIND_CODE: float = 255.0
## The longest frame it gives off for (s): a frame after a stall gives off no more.
const LONGEST_FRAME: float = 0.1
## The seconds of a tick, and the longest step between two drawings of the shots that still counts
## as one (past it, a first sight after a gap, one tick's share is given off).
const ONE_TICK: float = 1.0 / 60.0
const GAP: float = 4.0 / 60.0
## No kinds (a lookup's default, made once).
const EMPTY: PackedInt32Array = []
## The most puffs one plume gives off at once (a call of `give_off`: one source's frame), and the
## most born in a frame all told: with the ring's CAP alive at most, a crowd of plumes costs no more
## than a few.
const PLUME_MOST: int = 6
const FRAME_MOST: int = 160
## How far past a view a plume still gives off (px): a puff drifts in from just outside it.
const VIEW_MARGIN: float = 48.0
## The most plumes left standing by cues at once (the oldest gives way).
const STANDING_MOST: int = 32

## The share of every kind's rate given off (Spectacle: effects, particle amount, split), 0 for none.
var share: float = 1.0
## The views seen this frame (Spectacle's `view_boxes`; null or empty: everywhere): a plume out of
## every view gives off nothing.
var seen: ViewBoxesScript = null
## Puffs born, all told (for tests), and this frame.
var given: int = 0
var _frame_given: int = 0

var _kinds: Array[PlumeKind] = []
var _index: Dictionary[StringName, int] = {}
var _by_status: Dictionary[StringName, PackedInt32Array] = {}
## The carriers' kinds, and the bodies watched for them (`attach`: body number -> its kinds).
var _by_carrier: Dictionary[StringName, PackedInt32Array] = {}
var _by_body: Dictionary[int, PackedInt32Array] = {}
var _rows: PackedFloat32Array = PackedFloat32Array()
## The next row the ring writes, how many rows have been written (at most CAP), and whether a row was
## written since the batch was handed the ring.
var _next: int = 0
var _used: int = 0
var _dirty: bool = false
## Feel's clock at the last step, and Feel's clock by which every puff born so far is gone.
var _clock: float = 0.0
var _gone_by: float = -INF
## The manager's clock of the shots seen last (`see`), and the seconds since the frame before it.
var _seen_time: float = -1.0
var _seen_delta: float = 0.0
## The process frame the manager's clock last stepped in (`see`).
var _seen_frame: int = -1
## The plumes cues left standing: where, how far round, their kind, Feel's clock when they began and
## their seconds, their strength, the way they push their puffs off (zero: each its own way).
var _stand_at: PackedVector2Array = PackedVector2Array()
var _stand_way: PackedVector2Array = PackedVector2Array()
var _stand_reach: PackedFloat32Array = PackedFloat32Array()
var _stand_kind: PackedInt32Array = PackedInt32Array()
var _stand_from: PackedFloat32Array = PackedFloat32Array()
var _stand_seconds: PackedFloat32Array = PackedFloat32Array()
var _stand_power: PackedFloat32Array = PackedFloat32Array()
## Its dice's seed: the same every run, so a screenshot is the same picture each time.
const DICE_SEED: int = 0x5300
var _rng: RandomNumberGenerator = FeelDice.made(DICE_SEED)
var _shading: ShaderMaterial = ShaderMaterial.new()


func _init(z: int = 0) -> void:
	name = "Plumes"
	z_index = z
	z_as_relative = false
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	var made: MultiMesh = BatchesScript.multimesh()
	made.use_colors = true
	made.mesh = square
	made.instance_count = CAP
	made.visible_instance_count = 0
	multimesh = made
	_rows.resize(CAP * STRIDE)
	_shading.shader = SHADER
	material = _shading
	use_kinds([])


func _ready() -> void:
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)


## The kinds it raises (content/plumes, in id order), handed to the shader as its table.
func use_kinds(kinds: Array[PlumeKind]) -> void:
	_kinds.clear()
	_index.clear()
	_by_status.clear()
	_by_carrier.clear()
	_by_body.clear()
	for kind in kinds:
		if kind == null or not kind.problems().is_empty() or _kinds.size() >= PlumeKind.KINDS_MOST:
			continue
		var k: int = _kinds.size()
		_kinds.append(kind)
		_index[kind.id] = k
		for status: StringName in kind.statuses:
			_add_to(_by_status, status, k)
		for carrier: StringName in kind.carriers:
			_add_to(_by_carrier, carrier, k)
	var table := Image.create_empty(KIND_COLUMNS, maxi(_kinds.size(), 1), false, Image.FORMAT_RGBAF)
	for k in _kinds.size():
		var kind: PlumeKind = _kinds[k]
		for c in PlumeKind.COLOURS_MOST:
			table.set_pixel(c, k, kind.colour_at(float(c) / float(PlumeKind.COLOURS_MOST - 1)))
		table.set_pixel(3, k, Color(kind.size.x, kind.size.y, kind.rise, kind.drag))
		table.set_pixel(4, k, Color(kind.drift, kind.billow, kind.fade_in, 0.0))
	_shading.set_shader_parameter(&"kind_table", ImageTexture.create_from_image(table))
	_shading.set_shader_parameter(&"kind_rows", maxi(_kinds.size(), 1))


static func _add_to(by: Dictionary[StringName, PackedInt32Array], key: StringName, k: int) -> void:
	var found: PackedInt32Array = by.get(key, PackedInt32Array())
	found.append(k)
	by[key] = found


## The index of kind `id` (-1 for none).
func kind_index(id: StringName) -> int:
	return _index.get(id, -1)


## Kind `k` (null for none).
func kind_of(k: int) -> PlumeKind:
	return _kinds[k] if k >= 0 and k < _kinds.size() else null


## The kinds the flying shots of carrier `carrier` trail (empty for none).
func kinds_of_carrier(carrier: StringName) -> PackedInt32Array:
	return _by_carrier.get(carrier, EMPTY)


## The kinds a body with status `status` gives off (empty for none).
func kinds_of_status(status: StringName) -> PackedInt32Array:
	return _by_status.get(status, EMPTY)


## Watch the body of every carrier card a kind names (`spells` gives its look; `shots` the view of
## the manager that numbered it and draws it). Again when the view's batches grow (a body numbered
## since); a card whose body is not numbered yet is skipped until then.
func attach(shots: ShotView, spells: SpellRuntime) -> void:
	_by_body.clear()
	if shots == null or spells == null:
		return
	for carrier: StringName in _by_carrier:
		var look: CardLook = spells.look_of(carrier, Carrier.LOOK_SHOT)
		if look == null or look.shader == null:
			continue
		var body: int = shots.body_of(look.shader, ProjectilesScript.MESH_HEAD)
		if body == 0:
			continue
		_by_body[body] = _by_carrier[carrier]
		shots.watch_body(body, true)


## True while it watches card body `body`.
func watches(body: int) -> bool:
	return _by_body.has(body)


## A watched body's shots were drawn (`view`; read now, never kept): each trails its kinds, born
## `behind` its place back along its way, times its zoom (a bigger shot is drawn as many times longer,
## so its smoke leaves its tail, never its middle). Only a frame whose drawing stepped the manager's clock gives
## off (a frame drawn again with no tick, or a pause, gives off none), and the first after a gap
## gives off one tick's share, never a burst.
func see(view: StillShotView) -> void:
	var kinds: PackedInt32Array = _by_body.get(view.body, EMPTY)
	if kinds.is_empty():
		return
	var frame: int = Engine.get_process_frames()
	if view.time != _seen_time:
		var since: float = view.time - _seen_time
		_seen_delta = since if _seen_time >= 0.0 and since > 0.0 and since <= GAP else ONE_TICK
		_seen_time = view.time
		_seen_frame = frame
	elif frame != _seen_frame:
		return
	for n in view.count:
		var back: Vector2 = -view.way(n)
		var at: Vector2 = view.at(n)
		var zoom: float = float(view.zoom(n))
		for k in kinds:
			give_off(k, at + back * _kinds[k].behind * zoom, back, _seen_delta)


## A shot of carrier `carrier` that Feel draws itself (no watched body: a Lob's ball, `lob_looks.gd`)
## is drawn at `at` going back along `back` (a unit way, or zero): it trails its kinds for `seconds`,
## born `behind` it back along that way, as a watched shot's (`see`).
func trail(carrier: StringName, at: Vector2, back: Vector2, seconds: float) -> void:
	var kinds: PackedInt32Array = _by_carrier.get(carrier, EMPTY)
	for k in kinds:
		give_off(k, at + back * _kinds[k].behind, back, seconds)


## A body with status `status` at `at` gives off its kinds for `seconds`.
func status(status: StringName, at: Vector2, seconds: float) -> void:
	var kinds: PackedInt32Array = _by_status.get(status, EMPTY)
	for k in kinds:
		give_off(k, at, Vector2.ZERO, seconds)


## A plume of kind `k` left standing at `at` for `seconds` (a cue's), born up to `reach` pixels round
## it, `power` times as thick, its puffs pushed off along `way` (zero: each its own way out); it thins
## out as its seconds run.
func stand(k: int, at: Vector2, reach: float, seconds: float, power: float = 1.0, way: Vector2 = Vector2.ZERO) -> void:
	if k < 0 or k >= _kinds.size() or seconds <= 0.0:
		return
	if _stand_at.size() >= STANDING_MOST:
		_end_standing(0)
	_stand_at.append(at)
	_stand_way.append(way)
	_stand_reach.append(reach)
	_stand_kind.append(k)
	_stand_from.append(_clock)
	_stand_seconds.append(seconds)
	_stand_power.append(power)


## How many plumes cues left standing now (tests).
func standing() -> int:
	return _stand_at.size()


func _end_standing(n: int) -> void:
	_stand_at.remove_at(n)
	_stand_way.remove_at(n)
	_stand_reach.remove_at(n)
	_stand_kind.remove_at(n)
	_stand_from.remove_at(n)
	_stand_seconds.remove_at(n)
	_stand_power.remove_at(n)


## Puffs of kind `k` given off from `at` for `seconds` (its rate's share of them, rolled), pushed
## off along `way` (zero: each its own way out), `strength` times its rate, born up to `reach`
## pixels round it past its kind's own spread (and `lift` above it). None out of every view; at
## most PLUME_MOST, and none past the frame's FRAME_MOST. How many were born.
func give_off(k: int, at: Vector2, way: Vector2, seconds: float, strength: float = 1.0, reach: float = 0.0) -> int:
	if k < 0 or k >= _kinds.size() or share <= 0.0:
		return 0
	var kind: PlumeKind = _kinds[k]
	if seen != null and not seen.is_empty() and not seen.has_point(at, VIEW_MARGIN + reach + kind.streak + kind.behind):
		return 0
	var born: int = mini(floori(kind.rate * minf(seconds, LONGEST_FRAME) * share * strength + _rng.randf()), mini(PLUME_MOST, FRAME_MOST - _frame_given))
	if born <= 0:
		return 0
	_frame_given += born
	for i in born:
		var out: Vector2 = way if not way.is_zero_approx() else Vector2.from_angle(_rng.randf() * TAU)
		var place: Vector2 = at + Vector2(0.0, -kind.lift) + way * (kind.streak * _rng.randf()) + Vector2.from_angle(_rng.randf() * TAU) * ((kind.spread + reach) * sqrt(_rng.randf()))
		_write(k, place, out * kind.eject * _rng.randf_range(0.6, 1.0), _rng.randf_range(kind.life.x, kind.life.y))
	return born


## Writes one puff into the ring's next row (the oldest gives way).
func _write(k: int, place: Vector2, push: Vector2, life: float) -> void:
	var i: int = _next * STRIDE
	_rows[i] = push.x
	_rows[i + 1] = _clock
	_rows[i + 2] = 0.0
	_rows[i + 3] = place.x
	_rows[i + 4] = push.y
	_rows[i + 5] = life
	_rows[i + 6] = 0.0
	_rows[i + 7] = place.y
	_rows[i + 8] = float(k) / KIND_CODE
	_rows[i + 9] = _rng.randf()
	_rows[i + 10] = _rng.randf()
	_rows[i + 11] = 1.0
	_next = (_next + 1) % CAP
	_used = mini(_used + 1, CAP)
	_gone_by = maxf(_gone_by, _clock + life)
	_dirty = true
	given += 1


## Once a frame, at Feel's clock `now`: the standing plumes give off, and what was born is handed to
## the batch; with nothing alive it draws nothing.
func step(now: float) -> void:
	var delta: float = clampf(now - _clock, 0.0, LONGEST_FRAME)
	_clock = now
	_frame_given = 0
	var n: int = 0
	while n < _stand_at.size():
		var left: float = 1.0 - (now - _stand_from[n]) / _stand_seconds[n]
		if left <= 0.0:
			_end_standing(n)
			continue
		give_off(_stand_kind[n], _stand_at[n], _stand_way[n], delta, _stand_power[n] * left, _stand_reach[n])
		n += 1
	if _dirty:
		_dirty = false
		multimesh.buffer = _rows
	var alive: bool = _used > 0 and now <= _gone_by
	multimesh.visible_instance_count = _used if alive else 0
	visible = alive
	if alive:
		_shading.set_shader_parameter(&"now", now)


## Feel's clock as last stepped.
func clock() -> float:
	return _clock


## How many rows it draws now (0 with nothing alive).
func drawn() -> int:
	return multimesh.visible_instance_count


## Where puff row `r` was born (tests).
func born_at(r: int) -> Vector2:
	return Vector2(_rows[r * STRIDE + 3], _rows[r * STRIDE + 7])


## Where puff row `r` is at Feel's clock `now`, and its size across (z), as the shader works them out
## (tests, and the CPU's word for the shader's flight).
func puff_at(r: int, now: float) -> Vector3:
	var i: int = r * STRIDE
	var kind: PlumeKind = kind_of(roundi(_rows[i + 8] * KIND_CODE))
	if kind == null:
		return Vector3.ZERO
	var t: float = now - _rows[i + 1]
	var life: float = _rows[i + 5]
	var u: float = clampf(t / life, 0.0, 1.0)
	var push := Vector2(_rows[i], _rows[i + 4])
	var seed: float = _rows[i + 9]
	var pushed: float = (1.0 - exp(-kind.drag * t)) / maxf(kind.drag, 0.001)
	var place := Vector2(_rows[i + 3], _rows[i + 7]) + push * pushed + Vector2(0.0, -kind.rise * t)
	place.x += sin(seed * TAU + t * 1.7) * kind.drift * u
	var grown: float = 1.0 - (1.0 - u) * (1.0 - u)
	var across: float = lerpf(kind.size.x, kind.size.y, grown) * (0.8 + 0.4 * _rows[i + 10])
	return Vector3(place.x, place.y, across)
