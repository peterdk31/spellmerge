extends RefCounted
## Where bodies part a room's mist (docs/milestones/atmosphere.md, F): a grid of the room, a cell
## CELL px (bigger in a room wider than MOST_CELLS of them), each cell how far the mist there is
## parted (0 to 1). Each frame the feet handed over (`step`: a short list, the bodies the ground cover
## already gathers near the camera's middle, `Cover.bodies`) part the cells within REACH of them (an
## oval, flatter than wide: the floor seen from above), and a cell left behind closes again:
## what a cell shows opens toward its parting at most OPEN_RATE a second (5 frames from closed to
## open, so a body that comes never pops a hole) and closes at CLOSE_RATE (over about 1.2 s), so a
## wizard walking through leaves a short trail closing behind it. Handed to `mist.gdshader` as a small
## R8 texture (filtered on every renderer), written only where a cell changed.
##
## Only the cells that are not closed are walked (`_live`); every array is sized when a room is laid
## (`lay`), never a frame. View only, Feel's clock.
##
## **On the GPU** (`use_gpu`, a desktop with compute: `GpuCompute.available`): the cells are worked
## out by `mist_parting.glsl` (`mist_parting_gpu.gd`), and `texture` is the GPU's image; the CPU only
## keeps the feet near the room (`work`) and hands them over (`upload`), while a body is near and until
## every cell can have closed again (CLOSE_LEFT), so a room nobody walks in costs nothing. The
## CPU's grid (`_shown`, `parted_at`, `picture_data`) is not stepped then; a switch carries the cells
## over either way (`use_gpu`: read back once, never a frame), so nothing jumps. The GPU's cells are
## the CPU's within a byte (tests/gameplay/feel/test_mist_parting_gpu.gd).

const NativeScript := preload("res://core/native/native.gd")
const MistPartingGpuScript := preload("res://gameplay/feel/mist_parting_gpu.gd")

## A cell (px) and the most cells a side.
const CELL: float = 8.0
const MOST_CELLS: int = 256
## How far a body parts the mist round its feet (px; across, and up and down), and how far below its
## position its feet are (px).
const REACH: float = 13.0
const REACH_DOWN: float = 7.0
const FEET_DROP: float = 2.0
## How fast a cell opens toward its parting and closes again (a second; 1 is all the way).
const OPEN_RATE: float = 12.0
const CLOSE_RATE: float = 0.85
## Below this a cell is closed.
const CLOSED: float = 0.004
## How far a cell may still have to close once no body is near (a cell all the way open, and a
## margin): the GPU's grid is worked out until the frames handed over have closed it that far.
const CLOSE_LEFT: float = 1.05

## The grid's texture (`width` x `height` cells, red how far each is parted: the CPU's, or on the GPU
## its image) and how many px a cell is. Read only.
var texture: Texture2D = null
var cell: float = CELL
## Where the grid's first cell begins (world px): the room's place. Read only.
var origin: Vector2 = Vector2.ZERO
var width: int = 0
var height: int = 0

var _image: Image = null
## The texture's one upload point: `_image` is only ever this grid's to write (on a worker thread
## too), and the upload hands a copy (core/base/texture_upload.gd).
var _upload: TextureUpload = TextureUpload.new()
## How far each cell should be parted this frame, how far it is, and the cells not closed (`_live`,
## `_live_count`, `_is_live` a byte a cell).
var _wanted: PackedFloat32Array = PackedFloat32Array()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _live: PackedInt32Array = PackedInt32Array()
var _is_live: PackedByteArray = PackedByteArray()
var _live_count: int = 0
var _dirty: bool = false
## The native kernel (`MoteKernel.part_work`, native/src/feel_loops.cpp) that parts and eases the cells, the
## same to the bit, or null to do it here (`work`'s own loops: the reference and the fallback).
## `native` switches it. The cells whose parting it changed (`_changed`) are written into the image
## here.
var native: bool = true:
	set = set_native
var _kernel: Object = null
var _changed: PackedInt32Array = PackedInt32Array()
## The GPU's pipeline this grid is worked out by (`use_gpu`; null: on the CPU) and its cells there
## (made the first frame a body comes near), the feet near the room this frame (grid px, dropped) and
## how many, the frame's time, how long the cells may still be closing, and whether the GPU's cells are
## to be closed at the next hand-over.
var _gpu: MistPartingGpuScript = null
var _gpu_grid: MistPartingGpuScript.Grid = null
var _near_feet: PackedVector2Array = PackedVector2Array()
var _near_count: int = 0
var _gpu_delta: float = 0.0
var _closing_left: float = 0.0
var _gpu_due: bool = false
var _gpu_reset: bool = false


func _init() -> void:
	set_native(native)


## Part and ease the cells with the native kernel when `on` and the module is loaded. The kernel is
## handed the numbers it needs and checks the members it reads.
func set_native(on: bool) -> void:
	native = on
	_kernel = NativeScript.mote_kernel() if on else null
	if _kernel == null:
		return
	var numbers: Dictionary = {"REACH": REACH, "REACH_DOWN": REACH_DOWN, "FEET_DROP": FEET_DROP, "OPEN_RATE": OPEN_RATE, "CLOSE_RATE": CLOSE_RATE, "CLOSED": CLOSED}
	var wrong: PackedStringArray = _kernel.call(&"check_parting_fields", self)
	if not _kernel.call(&"configure_parting", numbers):
		wrong.append("its numbers")
	if not wrong.is_empty():
		push_error("MistParting: the native MoteKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
		_kernel = null


## Worked out by `gpu` (a MistPartingGpu that is `ready`), or on the CPU (null), the cells as they
## stand carried over (from the GPU's read back once: `carry`; false for a grid let go of with its
## mist, which waits for nothing). True when on the GPU.
func use_gpu(gpu: MistPartingGpuScript, carry: bool = true) -> bool:
	if gpu != null and not gpu.ready:
		gpu = null
	if gpu == _gpu:
		return _gpu != null
	# A clear not handed over yet: the GPU's cells are closed whatever it holds.
	var read: bool = carry and _gpu != null and _gpu_grid != null and not _gpu_reset
	var cells: PackedFloat32Array = _gpu.read_cells(_gpu_grid) if read else PackedFloat32Array()
	_let_gpu_go()
	_gpu = gpu
	if _image == null:
		return _gpu != null
	if _gpu == null:
		_take_cells(cells)
	elif _live_count > 0:
		# Open cells go on closing on the GPU, from where they stand.
		_gpu_grid = _gpu.make_grid(width, height, _shown)
		if _gpu_grid != null:
			texture = _gpu_grid.texture
			_closing_left = CLOSE_LEFT
	return _gpu != null


## The CPU's cells as `cells` holds them (a float a cell, as read back from the GPU; empty: all
## closed), the picture written and handed over.
func _take_cells(cells: PackedFloat32Array) -> void:
	if cells.size() != width * height:
		clear()
		return
	_live_count = 0
	for at in cells.size():
		var now: float = cells[at]
		_shown[at] = now
		_wanted[at] = 0.0
		_is_live[at] = 1 if now > 0.0 else 0
		if now > 0.0:
			_live[_live_count] = at
			_live_count += 1
		_image.set_pixel(at % width, at / width, Color(now, 0.0, 0.0, 1.0))
	texture = _upload.hand(_image)


## Whether the cells are worked out on the GPU (`use_gpu`).
func on_gpu() -> bool:
	return _gpu != null


## The GPU's cells (for tests: null before a body came near, or on the CPU).
func gpu_grid() -> MistPartingGpuScript.Grid:
	return _gpu_grid


## The GPU's cells let go of (the texture the CPU's again).
func _let_gpu_go() -> void:
	if _gpu != null and _gpu_grid != null:
		_gpu.free_grid(_gpu_grid)
	_gpu_grid = null
	_near_count = 0
	_closing_left = 0.0
	_gpu_due = false
	_gpu_reset = false
	if _image != null:
		texture = _upload.hand(_image)


## The grid for a room of `size` px from `at` (world px, its place): every cell closed.
func lay(size: Vector2, at: Vector2 = Vector2.ZERO) -> void:
	origin = at
	cell = maxf(CELL, ceilf(maxf(size.x, size.y) / float(MOST_CELLS)))
	width = maxi(ceili(size.x / cell), 1)
	height = maxi(ceili(size.y / cell), 1)
	var cells: int = width * height
	_wanted.resize(cells)
	_wanted.fill(0.0)
	_shown.resize(cells)
	_shown.fill(0.0)
	_live.resize(cells)
	_changed.resize(cells)
	_is_live.resize(cells)
	_is_live.fill(0)
	_live_count = 0
	_image = Image.create_empty(width, height, false, Image.FORMAT_R8)
	# A grid of the old size on the GPU is let go; the next is made as a body comes near.
	_let_gpu_go()
	_dirty = false


## The px the grid covers (`width` x `height` cells).
func size() -> Vector2:
	return Vector2(float(width), float(height)) * cell


## Once a frame, `delta` s after the last: the mist parted round the first `count` of `feet` (bodies'
## positions, world px) and every cell eased toward it; the texture updated when a cell changed.
## `work` then `upload`.
func step(delta: float, feet: PackedVector2Array, count: int) -> void:
	work(delta, feet, count)
	upload()


## `step`'s part on this grid's own arrays and picture, which may run on a worker thread
## (`feel_jobs.gd`): it touches no texture, no node and nothing another grid holds.
func work(delta: float, feet: PackedVector2Array, count: int) -> void:
	if _image == null:
		return
	if _gpu != null:
		_keep_near(delta, feet, count)
		return
	if _kernel != null:
		var changed: int = int(_kernel.call(&"part_work", self, delta, feet, count))
		for k in changed:
			var at: int = _changed[k]
			_image.set_pixel(at % width, at / width, Color(_shown[at], 0.0, 0.0, 1.0))
		if changed > 0:
			_dirty = true
		return
	delta = clampf(delta, 0.0, 0.25)
	for n in _live_count:
		_wanted[_live[n]] = 0.0
	for k in mini(count, feet.size()):
		_part(feet[k] + Vector2(0.0, FEET_DROP) - origin)
	var opens: float = OPEN_RATE * delta
	var closes: float = CLOSE_RATE * delta
	var kept: int = 0
	for n in _live_count:
		var at: int = _live[n]
		var was: float = _shown[at]
		var wanted: float = _wanted[at]
		var now: float = minf(was + opens, wanted) if wanted > was else maxf(was - closes, wanted)
		if now < CLOSED and wanted <= 0.0:
			now = 0.0
			_is_live[at] = 0
		else:
			_live[kept] = at
			kept += 1
		if now != was:
			_shown[at] = now
			_image.set_pixel(at % width, at / width, Color(now, 0.0, 0.0, 1.0))
			_dirty = true
	_live_count = kept


## `work` on the GPU: the feet near the room kept (dropped, in the grid's px, as `_part` takes them),
## whether the grid is due this frame (a body near, or cells that may still be closing), and how far
## they may be left to close after it (the frame's own closing counted only as it is handed over).
func _keep_near(delta: float, feet: PackedVector2Array, count: int) -> void:
	_gpu_delta = clampf(delta, 0.0, 0.25)
	_near_count = 0
	var span: Vector2 = size()
	var most: int = mini(count, feet.size())
	if _near_feet.size() < most:
		_near_feet.resize(most)
	for k in most:
		var foot: Vector2 = feet[k] + Vector2(0.0, FEET_DROP) - origin
		if not foot.is_finite() or foot.x <= -REACH or foot.y <= -REACH_DOWN or foot.x >= span.x + REACH or foot.y >= span.y + REACH_DOWN:
			continue
		_near_feet[_near_count] = foot
		_near_count += 1
	_gpu_due = _near_count > 0 or _closing_left > 0.0 or (_gpu_reset and _gpu_grid != null)
	if _near_count > 0:
		_closing_left = CLOSE_LEFT
	elif _gpu_due:
		_closing_left -= CLOSE_RATE * _gpu_delta


## `step`'s part on the main thread, after `work`: the picture handed to the texture when a cell
## changed; on the GPU, the near feet handed over while the cells may be open (its grid made the first
## time).
func upload() -> void:
	if _gpu != null:
		_hand_to_gpu()
		return
	if _dirty and texture != null:
		_dirty = false
		texture = _upload.hand(_image)


func _hand_to_gpu() -> void:
	if not _gpu_due:
		return
	_gpu_due = false
	if _gpu_grid == null:
		_gpu_grid = _gpu.make_grid(width, height)
		if _gpu_grid == null:
			return
		texture = _gpu_grid.texture
		_gpu_reset = true
	if _gpu.add(_gpu_grid, _near_feet, _near_count, cell, OPEN_RATE * _gpu_delta, CLOSE_RATE * _gpu_delta, _gpu_reset, REACH, REACH_DOWN, CLOSED):
		_gpu_reset = false
	elif _near_count <= 0:
		# Not taken this frame (too many): its closing is still to come.
		_closing_left = maxf(_closing_left, CLOSE_RATE * _gpu_delta)


## Every cell within REACH of `foot` (the grid's px) wants to be parted as much as it is near.
func _part(foot: Vector2) -> void:
	if not foot.is_finite():
		return
	var x0: int = maxi(floori((foot.x - REACH) / cell), 0)
	var x1: int = mini(floori((foot.x + REACH) / cell), width - 1)
	var y0: int = maxi(floori((foot.y - REACH_DOWN) / cell), 0)
	var y1: int = mini(floori((foot.y + REACH_DOWN) / cell), height - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var off := Vector2((float(x) + 0.5) * cell - foot.x, ((float(y) + 0.5) * cell - foot.y) * REACH / REACH_DOWN)
			var near: float = 1.0 - off.length() / REACH
			if near <= 0.0:
				continue
			var at: int = y * width + x
			# Full well inside its reach, easing out at its rim.
			near = minf(near * 2.0, 1.0)
			_wanted[at] = maxf(_wanted[at], near)
			if _is_live[at] == 0:
				_is_live[at] = 1
				_live[_live_count] = at
				_live_count += 1


## How far the cell holding `point` (world px) is parted (0 outside the grid).
func parted_at(point: Vector2) -> float:
	var x: int = floori((point.x - origin.x) / cell)
	var y: int = floori((point.y - origin.y) / cell)
	if x < 0 or y < 0 or x >= width or y >= height:
		return 0.0
	return _shown[y * width + x]


## The picture's bytes as `work` left them (for tests: the texture's own copy is the renderer's).
func picture_data() -> PackedByteArray:
	return _image.get_data() if _image != null else PackedByteArray()


## How many cells are not closed (for tests).
func live_cells() -> int:
	return _live_count


## Every cell closed at once (a new room).
func clear() -> void:
	if _image == null:
		return
	_wanted.fill(0.0)
	_shown.fill(0.0)
	_is_live.fill(0)
	_live_count = 0
	_image.fill(Color(0.0, 0.0, 0.0, 1.0))
	if _gpu_grid != null:
		# The GPU's cells closed at its next hand-over (one is due).
		_gpu_reset = true
		_closing_left = 0.0
		return
	texture = _upload.hand(_image)
