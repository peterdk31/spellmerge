extends Node2D
## A boss's shots breaking as a phase clears the air (`PhaseLook.shatter`, content/bosses/README.md; the wizard): the
## game has none of them any more, and what is seen here hurts nobody. From the rows the manager told of them
## (`ShotBreaks`, read through `ShotView.breaks`), each shot
##  - **stops** where it was, drawn by its own shader with its clock stopped (`ProjectileManager.batch_twin`);
##  - **pales** and **cracks**, all of them at once, over `ShotShatter.hold`: shards laid over it draw apart, and
##    its own light is seen through the cracks and goes out;
##  - **bursts**, those nearest the boss first and the farthest `ShotShatter.spread` later: its shards fly on outwards,
##    take its own colour again, turn, and shrink to nothing.
## Each stage begins as the last one ends, so nothing jumps. One sound for all of them (`play`), as they stop.
##
## One batch for each kind of shot that broke, in place of the shots' own (which are empty then), and one for all the
## shards (a big shot, `BIG`, is cut into more pieces; the mesh holds both cuts, the shader shows a shot its own): a row a shot, written once, its flight worked out in the shader (`shatter.gdshader`) from `clock`. The shots'
## own rows are written again only while they go out (`CLOSE` seconds before each bursts).

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const LobLooksScript := preload("res://gameplay/feel/lob_looks.gd")
const SHADER: Shader = preload("res://gameplay/feel/shatter.gdshader")

const VIEW_ONLY: bool = true

## How a shot is cut, by its size: each piece the corners it has, as numbers of CORNERS, a fan from its first. Uneven, so
## no two pieces are the same.
const SMALL_CUT: Array[Array] = [[0, 9, 10, 11], [0, 11, 12], [0, 12, 13, 14], [0, 14, 15], [0, 15, 16, 9]]
const BIG_CUT: Array[Array] = [[0, 1, 2], [0, 2, 3], [0, 3, 4, 5], [0, 5, 1], [5, 16, 9, 1], [1, 9, 10], [1, 10, 11, 2], [2, 11, 12, 3],
		[3, 12, 13], [3, 13, 14, 4], [4, 14, 15, 5], [5, 15, 16]]
## The corners in a shot of radius 1: its middle (a little off), five round it, then (from 9) eight on its rim, each its
## angle in degrees and its distance.
const CORNERS: Array[Vector2] = [Vector2(320.0, 0.12), Vector2(10.0, 0.5), Vector2(85.0, 0.42), Vector2(150.0, 0.55), Vector2(220.0, 0.4), Vector2(300.0, 0.5),
		Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0.0, 1.0), Vector2(50.0, 1.0), Vector2(92.0, 1.0), Vector2(130.0, 1.0), Vector2(178.0, 1.0), Vector2(225.0, 1.0), Vector2(262.0, 1.0), Vector2(318.0, 1.0)]
## From this hit radius on a shot is a big one.
const BIG: float = 10.0
## How far to the right the middles of BIG_CUT's pieces are told (`shard_mesh`; the shader's CUT_AT).
const CUT_AT: float = 4.0
## How many seconds the shards fly.
const FLIES: float = 0.5
## The seconds a shot's own light goes out in under its shards, until it bursts.
const CLOSE: float = 0.12
const STRIDE: int = ProjectilesScript.DRAW_STRIDE


## The stopped shots of one batch: their rows as they were told and as they are drawn, and when each bursts.
class Stopped:
	var node: MultiMeshInstance2D = null
	var quad: bool = false
	var count: int = 0
	var told: PackedFloat32Array = PackedFloat32Array()
	var drawn: PackedFloat32Array = PackedFloat32Array()
	var bursts: PackedFloat32Array = PackedFloat32Array()
	var radius: PackedFloat32Array = PackedFloat32Array()
	var ramp: PackedInt32Array = PackedInt32Array()


## Plays a sound (its id, where): Feel's.
var play: Callable = Callable()
## The stopped shots by batch, each batch's node kept for the next time its look is the same.
var _stopped: Dictionary[int, Stopped] = {}
var _shards: MultiMeshInstance2D = null
var _rows: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
## Feel's clock as the first of these broke, this one's seconds since, when the first of them begins to go out and when
## the last shard is gone.
var _from: float = 0.0
var _clock: float = 0.0
var _ends: float = 0.0


func _init() -> void:
	_shards = MultiMeshInstance2D.new()
	_shards.name = "Shards"
	_shards.multimesh = BatchesScript.multimesh()
	_shards.multimesh.use_colors = true
	_shards.multimesh.use_custom_data = true
	_shards.multimesh.mesh = shard_mesh()
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"flies", FLIES)
	material.set_shader_parameter(&"big", BIG)
	_shards.material = material
	_shards.top_level = true
	# Over the stopped shots, both ramps' (`ProjectileManager._batch_z`).
	_shards.z_index = ProjectilesScript.DRAW_Z + 2
	_shards.visible = false
	add_child(_shards)
	ShaderWarmupScript.want(SHADER, ShaderWarmupScript.BATCH)


## How many shots are breaking now (for tests).
func breaking() -> int:
	return _count


## Once a frame, at Feel's clock `now`: what `projectiles` told of is taken, and what breaks is drawn.
func step(now: float, projectiles: ProjectilesScript) -> void:
	if _count > 0:
		_clock = now - _from
		if _clock >= _ends or _clock < 0.0:
			clear()
	var told: ShotBreaks = projectiles.shot_view.breaks if projectiles != null else null
	if told != null and told.rows > 0:
		if _count == 0:
			_from = now
			_clock = 0.0
		_take(told, projectiles)
		told.clear()
	if _count == 0:
		return
	(_shards.material as ShaderMaterial).set_shader_parameter(&"clock", _clock)
	for batch: int in _stopped:
		_go_out(_stopped[batch])


## Nothing breaks any more.
func clear() -> void:
	_count = 0
	_ends = 0.0
	_rows.clear()
	_shards.visible = false
	for batch: int in _stopped:
		_stopped[batch].node.queue_free()
	_stopped.clear()


func _take(told: ShotBreaks, projectiles: ProjectilesScript) -> void:
	var far: float = 1.0
	for n in told.rows:
		far = maxf(far, told.at[n].distance_to(told.origin[n]))
	var heard: ShotShatter = null
	var touched: Dictionary[int, bool] = {}
	for n in told.rows:
		var how: ShotShatter = told.how[n]
		var out: Vector2 = told.at[n] - told.origin[n]
		var waits: float = how.hold + how.spread * out.length() / far
		var batch: int = told.batch[n]
		_stop(told, n, batch, _clock + waits, projectiles)
		touched[batch] = true
		_lay_shards(told, n, out, waits)
		_ends = maxf(_ends, _clock + waits + FLIES)
		if how != heard:
			heard = how
			if how.sound != &"" and play.is_valid():
				play.call(how.sound, told.origin[n])
	for batch: int in touched:
		var stopped: Stopped = _stopped.get(batch)
		if stopped != null:
			stopped.node.multimesh.instance_count = stopped.count
			stopped.node.multimesh.buffer = stopped.drawn
	_count += told.rows
	_shards.multimesh.instance_count = _count
	_shards.multimesh.buffer = _rows
	_shards.visible = true


## Row `n` of `told` stands still in its batch's look until it bursts at `bursts`.
func _stop(told: ShotBreaks, n: int, batch: int, bursts: float, projectiles: ProjectilesScript) -> void:
	var stopped: Stopped = _stopped.get(batch)
	if stopped == null:
		var node: MultiMeshInstance2D = projectiles.batch_twin(batch)
		if node == null:
			return
		stopped = Stopped.new()
		stopped.node = node
		stopped.quad = projectiles.batch_mesh(batch) == ProjectilesScript.MESH_QUAD
		add_child(node)
		_stopped[batch] = stopped
	var row: PackedFloat32Array = told.drawn.slice(n * STRIDE, (n + 1) * STRIDE)
	stopped.told.append_array(row)
	stopped.drawn.append_array(row)
	stopped.bursts.append(bursts)
	stopped.radius.append(told.radius[n])
	stopped.ramp.append(told.ramp[n])
	stopped.count += 1


## The shards of row `n` of `told`, which flies on along `out` once `waits` seconds are over.
func _lay_shards(told: ShotBreaks, n: int, out: Vector2, waits: float) -> void:
	var radius: float = told.radius[n]
	var at: Vector2 = told.at[n]
	var colour: Color = LobLooksScript.colour_of(told.core[n], told.ramp[n])
	# Its own turn of the pieces, the same for the same place.
	var turn: float = fposmod(at.x * 0.37 + at.y * 0.61, 1.0)
	_rows.append_array([radius, 0.0, 0.0, at.x, 0.0, radius, 0.0, at.y,
			colour.r, colour.g, colour.b, 1.0, _clock, waits, turn, out.angle()])


## The shots of `stopped` about to burst go out: smaller and smaller under their shards, then gone.
func _go_out(stopped: Stopped) -> void:
	var changed: bool = false
	for n in stopped.count:
		var left: float = stopped.bursts[n] - _clock
		if left >= CLOSE or stopped.radius[n] < 0.0:
			continue
		changed = true
		var row: int = n * STRIDE
		var share: float = maxf(left, 0.0) / CLOSE
		if share <= 0.0:
			# Gone: a row of nothing draws nothing.
			stopped.radius[n] = -1.0
			for f in STRIDE:
				stopped.drawn[row + f] = 0.0
		elif stopped.quad:
			for f: int in [0, 1, 4, 5]:
				stopped.drawn[row + f] = stopped.told[row + f] * share
		else:
			var zoom: int = ProjectilesScript.look_core_zoom(stopped.radius[n] * share)
			stopped.drawn[row + 8] = float(ProjectilesScript.look_red(stopped.ramp[n], zoom)) / float(ProjectilesScript.LOOK_CHANNEL_MAX)
	if changed:
		stopped.node.multimesh.buffer = stopped.drawn


## A disc of radius 1 cut both ways (CORNERS): a vertex says where the middle of its piece is in UV, of the
## BIG_CUT moved by CUT_AT to the right, for the shader to tell the two apart (a canvas shader has one UV).
static func shard_mesh() -> ArrayMesh:
	var points := PackedVector2Array()
	var middles := PackedVector2Array()
	for which in 2:
		for piece: Array in (BIG_CUT if which == 1 else SMALL_CUT):
			var corners := PackedVector2Array()
			var middle: Vector2 = Vector2.ZERO
			for corner: int in piece:
				corners.append(Vector2.from_angle(deg_to_rad(CORNERS[corner].x)) * CORNERS[corner].y)
				middle += corners[-1] / piece.size()
			for corner in range(1, corners.size() - 1):
				points.append_array([corners[0], corners[corner], corners[corner + 1]])
				var told: Vector2 = middle + Vector2(CUT_AT * which, 0.0)
				middles.append_array([told, told, told])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = middles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
