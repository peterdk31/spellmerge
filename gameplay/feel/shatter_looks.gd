extends Node2D
## Shots breaking: a boss's as a phase clears the air (`PhaseLook.shatter`, content/bosses/README.md) or as it falls, and
## what the fallen left as a room is won (gameplay/flow, `ClearedAir`): the
## game has none of them any more, and what is seen here hurts nobody. From the rows the manager told of them
## (`ShotBreaks`, read through `ShotView.breaks`), each shot
##  - **stops** where it was, drawn by its own shader with its clock stopped (`ShotView.batch_twin`);
##  - **pales** and **cracks** over `ShotShatter.hold`, all of them at once: shards laid over it come in and draw apart,
##    and under them its own look fades out whole;
##  - **bursts**, those nearest the boss first and the farthest `ShotShatter.spread` later: its shards fly on outwards,
##    take its own colour again, turn, and shrink to nothing.
## Each stage begins as the last one ends, so nothing jumps. What is told to fade alone (`ShotBreaks.fades`: a
## pool, a field, a wall) is no thing that breaks: it stops and fades out whole, with no shard and no sound. One sound for all of them (`play`), as they stop.
##
## One batch for each kind of shot that broke, in place of the shots' own (which are empty then), and one for all the
## shards (a big shot, `BIG`, is cut into more pieces; the mesh holds both cuts, the shader shows a shot its own): a row
## a shot, written once, its flight worked out in the shader (`shatter.gdshader`) from `clock`.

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
## The share of the hold after which a stopped shot begins to fade under its shards.
const FADES_FROM: float = 0.65
## The seconds in which one way of breaking is heard once.
const HEARD_FOR: float = 0.5
const STRIDE: int = ProjectilesScript.DRAW_STRIDE


## The stopped shots of one batch in one clearing: their node, their rows, and when it begins and has ended to fade.
class Stopped:
	var node: MultiMeshInstance2D = null
	var rows: PackedFloat32Array = PackedFloat32Array()
	var fades: float = 0.0
	var gone: float = 0.0

	## How much of them is seen at `clock` (prop_tops.gdshaderinc, `whole_share`).
	func share_at(clock: float) -> float:
		return 1.0 - smoothstep(fades, gone, clock)


## Plays a sound (its id, where): Feel's.
var play: Callable = Callable()
var _stopped: Array[Stopped] = []
var _shards: MultiMeshInstance2D = null
var _rows: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
## The ways of breaking heard, and the seconds (`_clock`) each was heard at last.
var _sounded: Dictionary[ShotShatter, float] = {}
## Feel's clock as the first of these broke, the seconds since, and when the last shard is gone.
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
	if _ends > 0.0:
		_clock = now - _from
		if _clock >= _ends or _clock < 0.0:
			clear()
	var told: ShotBreaks = projectiles.shot_view.breaks if projectiles != null else null
	if told != null and told.rows > 0:
		if _ends == 0.0:
			_from = now
			_clock = 0.0
		_take(told, projectiles)
		told.clear()
	if _ends == 0.0:
		return
	(_shards.material as ShaderMaterial).set_shader_parameter(&"clock", _clock)
	for n in range(_stopped.size() - 1, -1, -1):
		var stopped: Stopped = _stopped[n]
		if _clock >= stopped.gone:
			stopped.node.queue_free()
			_stopped.remove_at(n)
			continue
		(stopped.node.material as ShaderMaterial).set_shader_parameter(&"whole_share", stopped.share_at(_clock))


## Nothing breaks any more.
func clear() -> void:
	_count = 0
	_ends = 0.0
	_sounded.clear()
	_rows.clear()
	_shards.visible = false
	for stopped: Stopped in _stopped:
		stopped.node.queue_free()
	_stopped.clear()


func _take(told: ShotBreaks, projectiles: ProjectilesScript) -> void:
	var far: float = 1.0
	for n in told.rows:
		far = maxf(far, told.at[n].distance_to(told.origin[n]))
	var heard: ShotShatter = null
	# This clearing's own, by batch: its shots' clock stops now, and they fade together.
	var fresh: Dictionary[int, Stopped] = {}
	for n in told.rows:
		var how: ShotShatter = told.how[n]
		var out: Vector2 = told.at[n] - told.origin[n]
		var waits: float = how.hold + how.spread * out.length() / far
		var batch: int = told.batch[n]
		if not fresh.has(batch):
			fresh[batch] = _stop(batch, how, told.fades[n] == 1, projectiles.shot_view)
		if fresh[batch] != null:
			fresh[batch].rows.append_array(told.drawn.slice(n * STRIDE, (n + 1) * STRIDE))
			_ends = maxf(_ends, fresh[batch].gone)
		if told.fades[n] == 1:
			continue
		_count += 1
		_lay_shards(told, n, out, waits)
		_ends = maxf(_ends, _clock + waits + FLIES)
		if how != heard:
			heard = how
			# One sound for one way of breaking at a time: a boss falls, and its room is won with it.
			if how.sound != &"" and play.is_valid() and _clock - _sounded.get(how, -INF) >= HEARD_FOR:
				_sounded[how] = _clock
				play.call(how.sound, told.origin[n])
	for batch: int in fresh:
		var stopped: Stopped = fresh[batch]
		if stopped != null:
			stopped.node.multimesh.instance_count = stopped.rows.size() / STRIDE
			stopped.node.multimesh.buffer = stopped.rows
	_shards.multimesh.instance_count = _count
	if _count > 0:
		_shards.multimesh.buffer = _rows
	_shards.visible = _count > 0


## The node the shots of `batch` stand still in, in their own look, until they have faded: after `how`'s hold under their
## shards, or slowly, over all of it, where they only fade (`alone`); null for a batch that is not made.
func _stop(batch: int, how: ShotShatter, alone: bool, view: ShotView) -> Stopped:
	var node: MultiMeshInstance2D = view.batch_twin(batch)
	if node == null:
		return null
	add_child(node)
	var stopped := Stopped.new()
	stopped.node = node
	stopped.fades = _clock + (0.0 if alone else how.hold * FADES_FROM)
	stopped.gone = _clock + how.hold + (how.spread if alone else 0.0)
	_stopped.append(stopped)
	return stopped


## The shards of row `n` of `told`, which flies on along `out` once `waits` seconds are over.
func _lay_shards(told: ShotBreaks, n: int, out: Vector2, waits: float) -> void:
	var radius: float = told.radius[n]
	var at: Vector2 = told.at[n]
	var colour: Color = LobLooksScript.colour_of(told.core[n], told.ramp[n])
	# Its own turn of the pieces, the same for the same place.
	var turn: float = fposmod(at.x * 0.37 + at.y * 0.61, 1.0)
	_rows.append_array([radius, 0.0, 0.0, at.x, 0.0, radius, 0.0, at.y,
			colour.r, colour.g, colour.b, told.how[n].hold, _clock, waits, turn, out.angle()])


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
