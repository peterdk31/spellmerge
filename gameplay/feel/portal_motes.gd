extends Node2D
## The portals' motes, placed on the GPU (the owner, 2026-12-17: "Portal look on the GPU"; Feel's
## portal look, `portal_look.gd`): a gate's lips, its loose motes and the dotted line to each exit,
## each a stream of motes the look hands over as one row of a batch, a few numbers a stream (where
## the gate is, how open, its key, its colours), drawn by `portal_motes.gdshader`, which places each
## of its motes from them every frame and draws it as the motes draw one (the motes' kind table,
## shapes and ramps). The CPU writes a row a stream, never a row a mote. With no pool (particles
## off) it draws nothing. Allocates nothing per frame: its rows grow only when a frame needs more
## than ever before. View only.
##
## A frame: `begin(pool, now)`, `lips`, `loose` and `line` for each gate, `finish()`.

const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")

const SHADER: Shader = preload("res://gameplay/feel/portal_motes.gdshader")

## Floats a row (a 2D transform, a colour, custom data), as the batch keeps them.
const STRIDE: int = 16
## Motes a row at most: a lip's two rows of motes (the shader's LIP_ROWS x LIP_MOTES).
const QUADS: int = 44
## A gate's loose motes (the shader's LOOSE_MOTES, the look's LOOSE).
const LOOSE_MOTES: int = 10
## What a row is (the shader's): a lip, a gate's loose motes of one infusion, a stretch of a line;
## and its flags: a mouth's gate, the lip on the right, the gate's up turned.
const LIP: int = 0
const LOOSE: int = 1
const LINE: int = 2
const MOUTH: int = 4
const RIGHT: int = 8
const FLIP: int = 16
## A gate's key is kept below this: the shader's hash is a sine, which a GPU keeps precise only for
## small numbers (its largest argument about 1e5 here).
const KEY_SPAN: int = 256
## The motes' material's uniforms this batch draws by too.
const SHARED: Array[StringName] = [&"kind_table", &"ramp_table", &"shape_atlas", &"glow_strength"]

## Rows written this frame, and the motes in them (at most: an exit's loose motes vanish as they
## fly out) (for tests and the look's counts).
var rows: int = 0
var motes: int = 0

var _node: MultiMeshInstance2D = null
var _material: ShaderMaterial = null
var _buffer: PackedFloat32Array = PackedFloat32Array()
var _room: int = 0
var _drawing: bool = false


## A batch drawn at `z`, with room for `room` rows at first.
func _init(z: int = 17, room: int = 16) -> void:
	name = "PortalMotes"
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quads_mesh()
	_node = MultiMeshInstance2D.new()
	_node.name = "Rows"
	_node.multimesh = multimesh
	_node.material = _material
	_node.top_level = true
	_node.z_index = z
	_node.visible = false
	add_child(_node)
	_fit(room)


## The batch's mesh: QUADS quads, the n-th's corners at UV (2 n + x, y), all at the origin (the
## shader places them; the batch's box is the world's, so it is never culled).
static func quads_mesh() -> ArrayMesh:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for n in QUADS:
		for corner: Vector2 in [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]:
			points.append(Vector2.ZERO)
			uvs.append(Vector2(2.0 * n + corner.x, corner.y))
		var first: int = n * 4
		order.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A gate's key from its portal's `key` and the gate's place `n` in it: its motes' own numbers.
static func gate_key(key: int, n: int) -> float:
	return float(posmod(key * 97 + n * 13, KEY_SPAN))


## Starts a frame at Feel's clock `now`, the motes in `pool`'s look (null: particles off; then
## nothing is drawn and no row may be written). Whether rows may be written.
func begin(pool: MotesScript, now: float) -> bool:
	rows = 0
	motes = 0
	_drawing = pool != null
	if not _drawing:
		return false
	_material.set_shader_parameter(&"sim_time", now)
	var theirs: ShaderMaterial = pool.draw_material()
	for uniform: StringName in SHARED:
		var value: Variant = theirs.get_shader_parameter(uniform)
		if value != null and _material.get_shader_parameter(uniform) != value:
			_material.set_shader_parameter(uniform, value)
	return true


## The two rows of motes of one lip of a gate at `centre` whose way through runs `across` (unit),
## its up `up`, its lens `tall` and `wide` (half, px) now: the lip on the right of the way (`right`)
## or the left, running up or down by whether the gate is a `mouth`; motes of `kind`, `source` in
## the core colour `core`, by the gate's `key` (`gate_key`).
func lips(centre: Vector2, across: Vector2, up: Vector2, tall: float, wide: float, right: bool, is_mouth: bool, kind: int, source: int, core: Color, key: float) -> void:
	var code: int = LIP | (RIGHT if right else 0) | _gate_flags(across, up, is_mouth)
	_row(across.angle(), key, tall, wide, centre, code, kind, source, 0, core)
	motes += QUADS


## A gate's loose motes in its `slot`th infusion of `infusions` (every `infusions`-th of them, from
## the `slot`th): spiralling into a mouth, thrown out of an exit, by the gate's `size` (its radius
## over the look's RADIUS). As `lips` for the rest.
func loose(centre: Vector2, across: Vector2, up: Vector2, size: float, is_mouth: bool, slot: int, infusions: int, kind: int, source: int, core: Color, key: float) -> void:
	var turns: int = maxi(infusions, 1)
	_row(across.angle(), key, size, float(slot), centre, LOOSE | _gate_flags(across, up, is_mouth), kind, source, turns, core)
	motes += ceili(float(LOOSE_MOTES - slot) / turns)


## The dots `first` to `last` (the one past it) of a dotted line from `from`, `step` apart, each a
## mote of `kind`, `source` and `core` (QUADS dots a row; a longer line takes more rows).
func line(from: Vector2, step: Vector2, first: int, last: int, kind: int, source: int, core: Color) -> void:
	var at: int = first
	while at < last:
		var upto: int = mini(at + QUADS, last)
		_row(step.x, step.y, float(at), float(upto), from, LINE, kind, source, 0, core)
		motes += upto - at
		at = upto


## Ends the frame: the rows written since `begin` are drawn, and only those.
func finish() -> void:
	if not _drawing or rows == 0:
		_node.visible = false
		return
	_node.multimesh.visible_instance_count = rows
	_node.multimesh.buffer = _buffer
	_node.visible = true


## Row `row` as written last frame (for tests; STRIDE floats).
func row_data(row: int) -> PackedFloat32Array:
	var at: int = row * STRIDE
	return _buffer.slice(at, at + STRIDE)


## The material it draws by (for tests; not `material`, which would hide the node's own `CanvasItem.material`).
func draw_material() -> ShaderMaterial:
	return _material


## The flags of a gate whose way runs `across` with its up `up`, a mouth or not.
static func _gate_flags(across: Vector2, up: Vector2, is_mouth: bool) -> int:
	# The shader's up is across turned a quarter (-y, x); FLIP when the look turned it the other way.
	var turned: bool = Vector2(-across.y, across.x).dot(up) < 0.0
	return (MOUTH if is_mouth else 0) | (FLIP if turned else 0)


## A row: its transform's x axis (`x0`, `x1`), y axis (`y0`, `y1`) and origin `origin`, and its
## colour and custom data (the shader's header says what each is).
func _row(x0: float, x1: float, y0: float, y1: float, origin: Vector2, code: int, kind: int, source: int, count: int, core: Color) -> void:
	if rows >= _room:
		_fit(rows + 1)
	var i: int = rows * STRIDE
	_buffer[i] = x0
	_buffer[i + 1] = y0
	_buffer[i + 2] = 0.0
	_buffer[i + 3] = origin.x
	_buffer[i + 4] = x1
	_buffer[i + 5] = y1
	_buffer[i + 6] = 0.0
	_buffer[i + 7] = origin.y
	_buffer[i + 8] = float(source) / MotesScript.SOURCE_CODE
	_buffer[i + 9] = float(kind) / MotesScript.KIND_CODE
	_buffer[i + 10] = float(code) / 255.0
	_buffer[i + 11] = float(count) / 255.0
	_buffer[i + 12] = core.r
	_buffer[i + 13] = core.g
	_buffer[i + 14] = core.b
	_buffer[i + 15] = 0.0
	rows += 1


## Room for `wanted` rows: doubles, never shrinks.
func _fit(wanted: int) -> void:
	if wanted <= _room:
		return
	_room = maxi(wanted, _room * 2)
	_buffer.resize(_room * STRIDE)
	_node.multimesh.instance_count = _room
