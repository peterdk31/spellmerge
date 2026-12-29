extends Node2D
## The chakram rings in flight that no staff draws any more (`StandInView.add_ring`: a newer cast
## took over the staff while the ring still chases foes or flies home; the owner, 2026-12-18: "the
## caster can still cast multiple chakrams if the cool downs allow it"), drawn by Feel's stand-ins
## (`stand_ins.gd`) as one batch (core/projectiles/chakram_rings.gdshader), so any number of rings are
## seen in the air at once. Each is the ring its staff drew until then, where it is: the same drawing
## (staff_chakram.gdshaderinc), size, light and infusions, so it is handed over with no jump. One
## that is caught (gone from the view) shrinks and fades where it was caught, over GO_SECONDS, never
## gone in one jump (docs/STYLE.md, "Smooth"). One that was an echo (`StandInView.ring_echo`: a
## Double's other) stays as see-through as its echo was (`echo_alpha`), to its catch.
##
## An enemy's is never see-through, and has a pale cutting edge (`StandInView.ring_foe`).
##
## Pooled: its rows and its batch grow when more rings are out than ever before, never shrink; a frame
## allocates nothing else.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const SHADER: Shader = preload("res://core/projectiles/chakram_rings.gdshader")
## The square round a ring at size 1, each way (world units: its rim, teeth and light; the shader's
## RINGS_HALF).
const HALF: float = 16.0
## Seconds a caught ring takes to shrink and fade into the hand.
const GO_SECONDS: float = 0.12
## Seconds an enemy's ring takes to turn pale once thrown, and how its glow carries how far it has (the shader's).
const FOE_SECONDS: float = 0.12
const FOE_STEP: float = 16.0
const FOE_STEPS: float = 8.0
## Floats an instance: its transform (two rows of four), its colour and its custom data.
const STRIDE: int = 16
## Rings it has room for at first.
const ROOM_START: int = 8

## How opaque a loose ring that was an echo is (the stand-ins' echoes', set by `stand_ins.gd`).
var echo_alpha: float = 1.0

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The rings shown: each one's id (-1 free), whether the view had it this frame, how long it has been
## going (-1 while it flies), and its last numbers (as the view had them: where, how big, its light's
## colour, its glow and its infusions packed for the shader).
var _ids: PackedInt64Array = PackedInt64Array()
var _live: PackedByteArray = PackedByteArray()
var _going: PackedFloat32Array = PackedFloat32Array()
var _at: PackedVector2Array = PackedVector2Array()
var _size: PackedFloat32Array = PackedFloat32Array()
var _colour: PackedColorArray = PackedColorArray()
var _glow: PackedFloat32Array = PackedFloat32Array()
var _first: PackedFloat32Array = PackedFloat32Array()
var _second: PackedFloat32Array = PackedFloat32Array()
var _alpha: PackedFloat32Array = PackedFloat32Array()
## How far each is an enemy's (`StandInView.ring_foe`; 0 for a player's).
var _foe: PackedFloat32Array = PackedFloat32Array()
## The batch, its instances' floats, and how many it showed last frame.
var _node: MultiMeshInstance2D = null
var _rows: PackedFloat32Array = PackedFloat32Array()
var _shown: int = 0


func _init() -> void:
	name = "Rings"
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _unit_quad()
	multimesh.instance_count = ROOM_START
	multimesh.visible_instance_count = 0
	_node = MultiMeshInstance2D.new()
	_node.multimesh = multimesh
	var material := ShaderMaterial.new()
	material.shader = SHADER
	StaffChakram.shape(material)
	_node.material = material
	add_child(_node)
	_rows.resize(ROOM_START * STRIDE)


## Draws the loose rings `view` holds now, `delta` seconds on: `table` gives each one's colour.
func step(view: StandInView, table: ActorsScript, delta: float) -> void:
	_live.fill(0)
	var seen: ActorsView = table.view if table != null else null
	for n in view.rings:
		var at: int = _ids.find(view.ring_id[n])
		if at < 0:
			at = _take(view.ring_id[n])
		_live[at] = 1
		_going[at] = -1.0
		_at[at] = view.ring_at[n]
		_size[at] = view.ring_size[n]
		_glow[at] = view.ring_glow[n]
		_foe[at] = minf(_foe[at] + delta / FOE_SECONDS, 1.0) if view.ring_foe[n] != 0 else 0.0
		_alpha[at] = echo_alpha if view.ring_echo[n] != 0 else 1.0
		var tint: Color = view.ring_tint[n]
		var ramp: int = seen.ramp_of(view.ring_actor[n]) if seen != null else ActorsScript.NONE
		# As its staff lit it: its caster's light, or its spell's tint (`StaffLook._place_form`).
		_colour[at] = ProjectilesScript.ramp_light(ramp) if tint.is_equal_approx(Color.WHITE) else Color(tint.r, tint.g, tint.b, 1.0)
		var infusions: PackedColorArray = view.ring_infusions[n]
		_first[at] = packed(infusions[0]) if infusions.size() > 0 else -1.0
		_second[at] = packed(infusions[1]) if infusions.size() > 1 else -1.0
	var count: int = 0
	for at in _ids.size():
		if _ids[at] < 0:
			continue
		if _live[at] == 0:
			_going[at] = maxf(_going[at], 0.0) + delta
			if _going[at] >= GO_SECONDS:
				_ids[at] = -1
				continue
		var here: float = 1.0 - clampf(_going[at] / GO_SECONDS, 0.0, 1.0) if _going[at] >= 0.0 else 1.0
		_write(count, at, here)
		count += 1
	if count > 0 or _shown > 0:
		_node.multimesh.visible_instance_count = count
		if count > 0:
			_node.multimesh.buffer = _rows
	_shown = count


## How many rings are drawn now (flying or going), and where ring `id` is drawn (INF for none): for
## tests.
func shown() -> int:
	return _shown


func place_of(id: int) -> Vector2:
	var at: int = _ids.find(id)
	return _at[at] if at >= 0 else Vector2.INF


## How opaque ring `id` is drawn while it flies (1, or `echo_alpha` for one that was an echo; 0 for
## none): for tests.
func alpha_of(id: int) -> float:
	var at: int = _ids.find(id)
	return _alpha[at] if at >= 0 else 0.0


## How far ring `id` is here (1 flying, down to 0 as it goes once caught; 0 for none): for tests.
func here_of(id: int) -> float:
	var at: int = _ids.find(id)
	if at < 0:
		return 0.0
	return 1.0 - clampf(_going[at] / GO_SECONDS, 0.0, 1.0) if _going[at] >= 0.0 else 1.0


## How far ring `id` is drawn as an enemy's (1 with its pale edge; 0 for a player's or none): for tests.
func foe_of(id: int) -> float:
	var at: int = _ids.find(id)
	return _foe[at] if at >= 0 else 0.0


## The batch (for tests).
func batch() -> MultiMeshInstance2D:
	return _node


## `colour`'s RGB as a whole number of 8 bits each (exact in a float), as the shader unpacks it.
static func packed(colour: Color) -> float:
	return float(colour.r8 * 65536 + colour.g8 * 256 + colour.b8)


## A free row (a new one when every one is taken) made ring `id`'s.
func _take(id: int) -> int:
	var at: int = _ids.find(-1)
	if at < 0:
		at = _ids.size()
		_ids.append(-1)
		_live.append(0)
		_going.append(-1.0)
		_at.append(Vector2.ZERO)
		_size.append(1.0)
		_colour.append(Color.WHITE)
		_glow.append(0.0)
		_first.append(-1.0)
		_second.append(-1.0)
		_alpha.append(1.0)
		_foe.append(0.0)
	_ids[at] = id
	_foe[at] = 0.0
	return at


## Instance `n` of the batch: ring `at`, `here` of the way here.
func _write(n: int, at: int, here: float) -> void:
	var multimesh: MultiMesh = _node.multimesh
	if n >= multimesh.instance_count:
		var room: int = maxi(multimesh.instance_count * 2, ROOM_START)
		multimesh.instance_count = room
		multimesh.visible_instance_count = 0
		_rows.resize(room * STRIDE)
	# Shrinking as it goes: its square with it (the shader's scale is its size).
	var size: float = _size[at] * here
	var half: float = HALF * size
	var corner: Vector2 = _at[at] - Vector2.ONE * half
	var i: int = n * STRIDE
	_rows[i] = half * 2.0
	_rows[i + 1] = 0.0
	_rows[i + 2] = 0.0
	_rows[i + 3] = corner.x
	_rows[i + 4] = 0.0
	_rows[i + 5] = half * 2.0
	_rows[i + 6] = 0.0
	_rows[i + 7] = corner.y
	var colour: Color = _colour[at]
	_rows[i + 8] = colour.r
	_rows[i + 9] = colour.g
	_rows[i + 10] = colour.b
	_rows[i + 11] = _alpha[at] * here
	_rows[i + 12] = size
	_rows[i + 13] = _glow[at] + FOE_STEP * roundf(_foe[at] * FOE_STEPS)
	_rows[i + 14] = _first[at]
	_rows[i + 15] = _second[at]


## The batch's mesh: a quad from 0 to 1, its UV the same.
static func _unit_quad() -> ArrayMesh:
	var vertices := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(vertices)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
