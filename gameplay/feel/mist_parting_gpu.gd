extends RefCounted
## Where bodies part the rooms' mists, worked out by a compute shader on the GPU (the owner's decision
## of 2026-11-22, and of 2026-12-14: "Do 2 and 3", the mist first; gameplay/feel/README.md, "Compute
## effects"). MistParting's other way to work its cells out: a mist's grid handed one of these
## (`MistParting.use_gpu`) keeps its cells on the GPU (`Grid`: a float a cell, and the image the mist's
## density pass samples, a Texture2DRD), and each frame hands only the feet near it (`add`); the
## spectacle's `flush` then works out every grid handed that frame in one compute list
## (`mist_parting.glsl`), so the CPU neither parts nor eases a cell, writes no picture and uploads
## none, and nothing is read back. MistParting's own loops (and MoteKernel's) stay the reference and the
## fallback (the web, the OpenGL fallback, a GPU with no compute: `GpuCompute.available`).
##
## - **One pipeline, a grid a room:** the shader, its pipeline and the feet's buffer are made once,
##   here (the frame waits for them once, as the light grid's do); a grid's buffer and image are made
##   on the render thread the first frame a body comes near its room (`make_grid`, no wait: its
##   texture is set there, before the dispatch queued after it), so a room nobody walks into makes
##   nothing.
## - **Switched with its cells:** a grid put on the GPU starts as the CPU's cells stood
##   (`make_grid`'s `start`), and one put back reads its cells back once (`read_cells`), so a
##   switch shows no jump (docs/STYLE.md, "Smooth"). Never a frame.
## - **The render thread:** the dispatch runs there (`GpuCompute.on_render_thread`), in order with
##   the frame's other calls. What it reads of this object's own (the feet, the grids' numbers) is
##   written in one of two sets taken in turn, so the main thread never writes what the render
##   thread may still read.
##
## View only: nothing here touches the simulation.

## The most feet a frame over every grid (more are left out, with an error once), and the most grids.
const FEET_MOST: int = 1024
const GRIDS_MOST: int = 64
## The push constants (the shader's `Push`: 12 words).
const PUSH_BYTES: int = 48
## The threads of a group each way (the shader's local size).
const GROUP: int = 8

## Whether the shader, its pipeline and the feet's buffer were made (false: the grids stay on the CPU).
var ready: bool = false
## Grids worked out the last flush, and flushes (for tests and benchmarks). Read only.
var grids_last: int = 0
var flushed: int = 0

# The render thread's (made and used there only).
var _rd: RenderingDevice = null
var _shader: RID = RID()
var _pipeline: RID = RID()
var _feet_buffer: RID = RID()

## A frame's set (`Staged`), two taken in turn: `_turn` the main thread's this frame, `_render_turn`
## the render thread's next dispatch (one a flush, in order).
var _staged: Array[Staged] = []
var _turn: int = 0
var _render_turn: int = 0
## Whether a set is to be emptied before the main thread writes it again (it was flushed): emptied as
## it is taken, a frame after its flush at the soonest, when the render thread has read it.
var _taken_stale: PackedByteArray = PackedByteArray([0, 0])
var _too_many_said: bool = false
## The jobs the render thread runs (made once: no Callable a frame).
var _dispatch_job: Callable = Callable()
var _make_job: Callable = Callable()
## A grid's push constants, copied out of the staged set (the render thread's; made once).
var _push: PackedByteArray = PackedByteArray()
## The shader (mist_parting.glsl), loaded only here, on a renderer with a RenderingDevice: never on
## the web or the OpenGL fallback.
var _shader_file: RDShaderFile = null


## A grid's cells on the GPU: what it shows (a float a cell) and the image the density pass samples
## (`texture`). Its RIDs are the render thread's; `alive` is the main thread's word that they may be
## used (false once let go: a dispatch queued before skips it).
class Grid:
	extends RefCounted
	var width: int = 0
	var height: int = 0
	var texture: Texture2DRD = Texture2DRD.new()
	var alive: bool = true
	var state: RID = RID()
	var image: RID = RID()
	var uniforms: RID = RID()
	## What it starts as (a float a cell, as bytes; empty: every cell closed), let go once made, and
	## its cells as read back (`read_cells`).
	var start: PackedByteArray = PackedByteArray()
	var cells: PackedByteArray = PackedByteArray()


## What one flush hands the render thread: the feet (two floats each, as bytes) and the grids with
## their numbers (the shader's `Push`, PUSH_BYTES a grid).
class Staged:
	extends RefCounted
	var feet: PackedByteArray = PackedByteArray()
	var feet_count: int = 0
	var pushes: PackedByteArray = PackedByteArray()
	var grids: Array[Grid] = []
	var grid_count: int = 0

	func _init() -> void:
		feet.resize(FEET_MOST * 8)
		pushes.resize(GRIDS_MOST * PUSH_BYTES)
		grids.resize(GRIDS_MOST)

	## Empty again, its grids let go of (by the main thread, as it takes the set: the render thread
	## read it a frame or more before).
	func reset() -> void:
		for g in grid_count:
			grids[g] = null
		grid_count = 0
		feet_count = 0


## Made on the render thread at once (the frame waits for it, once): `ready` says whether it can run.
func _init() -> void:
	for turn in 2:
		_staged.append(Staged.new())
	_dispatch_job = _dispatch
	_make_job = _make
	_push.resize(PUSH_BYTES)
	if not GpuCompute.available():
		return
	_shader_file = load("res://gameplay/feel/mist_parting.glsl") as RDShaderFile
	GpuCompute.on_render_thread(_make_job)
	RenderingServer.force_sync()


## A grid of `width` x `height` cells, made on the render thread (its texture set there; nothing
## waits): each cell as `start` holds it (how far it is parted, a float a cell), or closed when it is
## empty. Null when this is not ready.
func make_grid(width: int, height: int, start: PackedFloat32Array = PackedFloat32Array()) -> Grid:
	if not ready:
		return null
	var grid := Grid.new()
	grid.width = width
	grid.height = height
	if start.size() == width * height:
		grid.start = start.to_byte_array()
	GpuCompute.on_render_thread(_make_grid.bind(grid))
	return grid


## Let go of `grid` (its room laid again, the mist freed or put back on the CPU): its texture shows
## nothing, and what it made is freed after every dispatch queued before.
func free_grid(grid: Grid) -> void:
	if grid == null or not grid.alive:
		return
	grid.alive = false
	# The texture let go of the image on the render thread, after its making and before its freeing.
	GpuCompute.on_render_thread(_free_grid.bind(grid))


## `grid` worked out at the next `flush`: `count` of `feet` (grid px, each one's feet already dropped,
## all near it), the cells opened by `opens` and closed by `closes` (MistParting's numbers times the
## frame's time), every cell closed first when `reset`. Its numbers are MistParting's (`cell`, `reach`,
## `reach_down`, `closed`).
## False when it is not taken (not ready, let go, or past GRIDS_MOST or FEET_MOST this frame).
func add(grid: Grid, feet: PackedVector2Array, count: int, cell: float, opens: float, closes: float, reset: bool, reach: float, reach_down: float, closed: float) -> bool:
	if not ready or grid == null or not grid.alive:
		return false
	var staged: Staged = _take()
	if staged.grid_count >= GRIDS_MOST or staged.feet_count + count > FEET_MOST:
		if not _too_many_said:
			_too_many_said = true
			push_error("MistPartingGpu: more than %d mists or %d feet in a frame; the rest are left out" % [GRIDS_MOST, FEET_MOST])
		return false
	var first: int = staged.feet_count
	for k in count:
		staged.feet.encode_float((first + k) * 8, feet[k].x)
		staged.feet.encode_float((first + k) * 8 + 4, feet[k].y)
	staged.feet_count += count
	var at: int = staged.grid_count * PUSH_BYTES
	var push: PackedByteArray = staged.pushes
	push.encode_s32(at, grid.width)
	push.encode_s32(at + 4, grid.height)
	push.encode_s32(at + 8, first)
	push.encode_s32(at + 12, count)
	push.encode_float(at + 16, cell)
	push.encode_float(at + 20, opens)
	push.encode_float(at + 24, closes)
	push.encode_float(at + 28, 1.0 if reset else 0.0)
	push.encode_float(at + 32, reach)
	push.encode_float(at + 36, reach_down)
	push.encode_float(at + 40, closed)
	push.encode_float(at + 44, 0.0)
	staged.grids[staged.grid_count] = grid
	staged.grid_count += 1
	return true


## The main thread's set this frame, emptied first when it was flushed before.
func _take() -> Staged:
	var staged: Staged = _staged[_turn]
	if _taken_stale[_turn] != 0:
		_taken_stale[_turn] = 0
		staged.reset()
	return staged


## The grids handed since the last flush worked out on the render thread, in one compute list.
func flush() -> void:
	var staged: Staged = _take()
	grids_last = staged.grid_count
	if not ready or staged.grid_count == 0:
		return
	flushed += 1
	# Not emptied now: the render thread reads it at its frame (the main thread may be a frame ahead).
	_taken_stale[_turn] = 1
	_turn = 1 - _turn
	GpuCompute.on_render_thread(_dispatch_job)


## How far each of `grid`'s cells is parted, as the GPU worked it out last (a float a cell; the frame
## waits for it: a switch back to the CPU, never in a frame).
func read_cells(grid: Grid) -> PackedFloat32Array:
	if not ready or grid == null or not grid.alive:
		return PackedFloat32Array()
	GpuCompute.on_render_thread(_read_cells.bind(grid))
	RenderingServer.force_sync()
	var out: PackedFloat32Array = grid.cells.to_float32_array()
	grid.cells = PackedByteArray()
	return out


## `grid`'s cells as the GPU last wrote them, a byte a cell (R; for tests: a read back, never in a frame).
func read_back(grid: Grid) -> PackedByteArray:
	if not ready or grid == null or not grid.alive:
		return PackedByteArray()
	RenderingServer.force_sync()
	var image: Image = RenderingServer.texture_2d_get(grid.texture.get_rid())
	if image == null:
		return PackedByteArray()
	var out := PackedByteArray()
	out.resize(grid.width * grid.height)
	for y in grid.height:
		for x in grid.width:
			out[y * grid.width + x] = image.get_pixel(x, y).r8
	return out


## Let go of everything made on the GPU (the mist switched off, or the effects put back on the CPU).
## Every grid is let go first (`free_grid`).
func release() -> void:
	var was_ready: bool = ready
	ready = false
	if was_ready:
		GpuCompute.free_later([_feet_buffer, _pipeline, _shader])


# --- The render thread's -------------------------------------------------------------------------

func _make() -> void:
	_rd = GpuCompute.device()
	if _rd == null:
		return
	_shader = GpuCompute.compile(_rd, _shader_file, "mist_parting.glsl")
	if not _shader.is_valid():
		return
	_pipeline = _rd.compute_pipeline_create(_shader)
	_feet_buffer = _rd.storage_buffer_create(FEET_MOST * 8)
	ready = _pipeline.is_valid() and _feet_buffer.is_valid()
	if not ready:
		for rid: RID in [_feet_buffer, _pipeline, _shader]:
			if rid.is_valid():
				_rd.free_rid(rid)


func _make_grid(grid: Grid) -> void:
	if _rd == null or not grid.alive:
		return
	var cells: int = grid.width * grid.height
	var start: PackedByteArray = grid.start
	grid.start = PackedByteArray()
	if start.size() != cells * 4:
		start.resize(cells * 4)
		start.fill(0)
	grid.state = _rd.storage_buffer_create(cells * 4, start)
	# The picture as the cells start (a byte a cell in R, as the CPU writes its picture).
	var picture := PackedByteArray()
	picture.resize(cells * 4)
	for at in cells:
		picture[at * 4] = roundi(clampf(start.decode_float(at * 4), 0.0, 1.0) * 255.0)
		picture[at * 4 + 3] = 255
	var format := RDTextureFormat.new()
	format.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	format.width = grid.width
	format.height = grid.height
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	grid.image = _rd.texture_create(format, RDTextureView.new(), [picture])
	var state_uniform := RDUniform.new()
	state_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	state_uniform.binding = 0
	state_uniform.add_id(grid.state)
	var image_uniform := RDUniform.new()
	image_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	image_uniform.binding = 1
	image_uniform.add_id(grid.image)
	var feet_uniform := RDUniform.new()
	feet_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	feet_uniform.binding = 2
	feet_uniform.add_id(_feet_buffer)
	grid.uniforms = _rd.uniform_set_create([state_uniform, image_uniform, feet_uniform], _shader, 0)
	# On the render thread, so the texture is the image before any draw or dispatch queued after.
	grid.texture.texture_rd_rid = grid.image


func _read_cells(grid: Grid) -> void:
	if _rd != null and grid.alive and grid.state.is_valid():
		grid.cells = _rd.buffer_get_data(grid.state)


func _free_grid(grid: Grid) -> void:
	grid.texture.texture_rd_rid = RID()
	if _rd == null:
		return
	# The set first: it is made over the buffer and the image.
	for rid: RID in [grid.uniforms, grid.state, grid.image]:
		if rid.is_valid():
			_rd.free_rid(rid)
	grid.uniforms = RID()
	grid.state = RID()
	grid.image = RID()


func _dispatch() -> void:
	var staged: Staged = _staged[_render_turn]
	_render_turn = 1 - _render_turn
	if _rd == null or not ready:
		return
	var feet: int = staged.feet_count
	if feet > 0:
		_rd.buffer_update(_feet_buffer, 0, feet * 8, staged.feet)
	var list: int = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipeline)
	for g in staged.grid_count:
		var grid: Grid = staged.grids[g]
		if grid != null and grid.alive and grid.uniforms.is_valid():
			for i in PUSH_BYTES:
				_push[i] = staged.pushes[g * PUSH_BYTES + i]
			_rd.compute_list_bind_uniform_set(list, grid.uniforms, 0)
			_rd.compute_list_set_push_constant(list, _push, PUSH_BYTES)
			_rd.compute_list_dispatch(list, (grid.width + GROUP - 1) / GROUP, (grid.height + GROUP - 1) / GROUP, 1)
	_rd.compute_list_end()
