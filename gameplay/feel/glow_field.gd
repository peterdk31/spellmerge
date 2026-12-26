extends RefCounted
## The spells' light worked out on a small grid (`spell_glow.gd` writes the lights): what the floor's and the
## bodies' own shaders read (spell_glow.gdshaderinc), so no light costs a draw call, a second sprite or a
## pixel drawn twice, and many cost a pixel what one does.
##
## - **A slot a view** (SLOT cells of `cell` px round the view's middle, on the world's grid, so it does not swim
##   as the camera moves), side by side in one picture. A view that shows more of the world has larger cells.
## - **Two texels a cell,** one in the upper half, one in the lower: the light's colour and how much of it only
##   edges catch (frost, a hit); the way to it (0.5: none), how warm it is (fire) and its place's gain.
## - **Capped:** the lights' sum bends to at most CAP times a light of 1, so a full fight lays no haze.
##
## - **Lights that stand still** (`hold_still`, still_glow.gd) are summed apart, a view at a time, only as they change
##   or the view crosses a cell; each frame's sum begins from theirs, and a frame with no other light does nothing.
##
## - **Beside the frame's other work:** `begin` hands it to a worker thread where there are any, `hand_over` gives the
##   picture to the shaders just before the frame is drawn (`WorldGlow.hand_over`). **No frame waits for it** (the web's
##   few workers may all be at long work, a world or a ground made ahead): not done yet, the last picture stays, and
##   `busy` says that nothing here or in the rows handed in may be written. Only `finish` waits, where the light goes.
##
## The native module does it where it is loaded (`LightKernel.glow_field`), the GDScript the same to the byte
## (tests/gameplay/feel/test_spell_glow.gd). The pictures' places are global uniforms, set as they change.

const GlowScript := preload("res://gameplay/feel/spell_glow.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const NativeScript := preload("res://core/native/native.gd")

const VIEWS_MOST: int = 4
const SLOT_WIDTH: int = 112
const SLOT_HEIGHT: int = 72
const CELL: float = 8.0
## Cells kept round a view past its box, each side.
const SPARE: int = 4
## How far inside smaller cells' slot a view comes before it takes them again.
const CLOSER: float = 0.9
## Floats a cell sums: the colour, the weight, the way (weighed), the edges' share, the warmth, the gain.
const SUMS: int = 9
## The warmest a wake cools to, and how far it does by kind (spell_glow.gd's kinds).
const EMBER: Vector3 = Vector3(1.0, 0.16, 0.03)
const EMBERS: PackedFloat64Array = [0.35, 0.85, 0.0, 0.0]
## How much of a light only edges catch, by kind, and a burst's.
const EDGES: PackedFloat64Array = [0.1, 0.0, 1.0, 0.25]
const BURST_EDGES: float = 0.75
## A gain's most (the byte's 1).
const GAIN_MOST: float = 4.0

const MAP: StringName = &"spell_glow_map"
const NOISE: StringName = &"spell_glow_noise"
const NOW: StringName = &"spell_glow_now"
const NOISE_SIZE: int = 32
const VIEWS: Array[StringName] = [&"spell_glow_view_0", &"spell_glow_view_1", &"spell_glow_view_2", &"spell_glow_view_3"]

var cell: float = CELL
var views: int = 0
## Each view's slot: its first cell's corner (x, y).
var corners: PackedVector2Array = PackedVector2Array()
var sums: PackedFloat32Array = PackedFloat32Array()
var bytes: PackedByteArray = PackedByteArray()
## The still lights' sums, a view after the other, whether there are any (0: none read) and their most gain.
var still_sums: PackedFloat32Array = PackedFloat32Array()
var stills: int = 0
var still_rest: float = 0.0
## How many times a view's still lights were summed. Read only.
var still_summed: int = 0
var _still_rows: PackedFloat32Array = PackedFloat32Array()
## Each view's corner and cell its still sums were made for (z 0: none), and how many lights moved last frame.
var _still_at: PackedVector3Array = PackedVector3Array()
var _moved: int = 0
## Whether the picture handed over holds any light. Read only.
var lit: bool = false
var _other: PackedByteArray = PackedByteArray()
## What `begin` began: its lights, whether a picture is being made of them, and the task that makes it (-1: none).
var _rows: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
var _now: float = 0.0
var _begun: bool = false
var _made: bool = false
var _task: int = -1
var _job: Callable = _make
var _kernel: Object = null
var _image: Image = null
var _upload: TextureUpload = TextureUpload.new()
var _keys: PackedVector4Array = PackedVector4Array()
var _bound: Texture2D = null
var _noise: ImageTexture = null


func _init() -> void:
	corners.resize(VIEWS_MOST)
	_keys.resize(VIEWS_MOST)
	_still_at.resize(VIEWS_MOST)
	_noise = ImageTexture.create_from_image(_noises())
	RenderingServer.global_shader_parameter_set(NOISE, _noise)
	use_native(true)


## Four white noises, a channel each: what the light's edge runs out by.
static func _noises() -> Image:
	var dots := PackedByteArray()
	dots.resize(NOISE_SIZE * NOISE_SIZE * 4)
	for k in dots.size():
		dots[k] = int(GlowScript.hashed(k, 7) * 255.0)
	return Image.create_from_data(NOISE_SIZE, NOISE_SIZE, false, Image.FORMAT_RGBA8, dots)


func use_native(on: bool) -> bool:
	_kernel = NativeScript.light_kernel() if on else null
	if _kernel != null and not _kernel.has_method(&"check_glow_field"):
		_kernel = null
	if _kernel != null:
		var wrong: PackedStringArray = _kernel.call(&"check_glow_field", self)
		if not wrong.is_empty():
			push_error("Glow field: the native module does not know this script: %s" % ", ".join(wrong))
			_kernel = null
	return _kernel != null


## A slot for each of `boxes` (x0, y0, x1, y1; the views' parts of the world).
func fit(boxes: PackedVector4Array) -> void:
	finish()
	var wanted: int = clampi(boxes.size(), 0, VIEWS_MOST)
	var across: float = 1.0
	var down: float = 1.0
	for k in wanted:
		across = maxf(across, boxes[k].z - boxes[k].x)
		down = maxf(down, boxes[k].w - boxes[k].y)
	# A view that just fits smaller cells again keeps its larger ones, so a zoom at the edge does not flicker.
	var was: float = cell if wanted == views else CELL
	cell = CELL
	while not _fits(across, down, 1.0 if cell >= was else CLOSER):
		cell *= 2.0
	for k in wanted:
		corners[k] = Vector2(floorf((boxes[k].x + boxes[k].z) * 0.5 / cell) * cell - cell * float(SLOT_WIDTH / 2), floorf((boxes[k].y + boxes[k].w) * 0.5 / cell) * cell - cell * float(SLOT_HEIGHT / 2))
	if wanted != views:
		views = wanted
		_still_at.fill(Vector3.ZERO)
		sums.resize(SLOT_WIDTH * SLOT_HEIGHT * SUMS)
		bytes.resize(maxi(views, 1) * SLOT_WIDTH * SLOT_HEIGHT * 2 * 4)
		_other.resize(bytes.size())
		_image = Image.create_empty(maxi(views, 1) * SLOT_WIDTH, SLOT_HEIGHT * 2, false, Image.FORMAT_RGBA8)


## Whether a view so large lies within `share` of a slot of cells of `cell`.
func _fits(across: float, down: float, share: float) -> bool:
	return across <= cell * float(SLOT_WIDTH - 2 * SPARE) * share and down <= cell * float(SLOT_HEIGHT - 2 * SPARE) * share


## The first `count` rows of `rows` (spell_glow.gd's) worked out into the picture, and handed over, at the clock
## `now`. With none, the shaders are told so and read nothing.
func work(rows: PackedFloat32Array, count: int, now: float = 0.0) -> void:
	begin(rows, count, now)
	finish()


## `work` begun, on a worker thread of `jobs` (null, or none there: at once); `finish` hands it over, before the
## frame is drawn. Nothing of this or of `rows` is written until then.
func begin(rows: PackedFloat32Array, count: int, now: float, jobs: FeelJobsScript = null) -> void:
	finish()
	var was: bool = lit
	lit = (count > 0 or stills > 0) and views > 0
	var changed: bool = _sum_stills() if lit and stills > 0 else false
	_made = lit and (count > 0 or changed or _moved > 0 or not was)
	_moved = count
	_begun = true
	if not _made:
		return
	# The picture still holds the last bytes: written over they would be copied first.
	var last: PackedByteArray = bytes
	bytes = _other
	_other = last
	_rows = rows
	_count = count
	_now = now
	_task = jobs.start(_job) if jobs != null else -1
	if _task < 0:
		_make()


func _make() -> void:
	if _kernel != null:
		_kernel.call(&"glow_field", self, _rows, _count)
	else:
		_work(_rows, _count)


## Whether `begin` began what is not handed over yet.
func begun() -> bool:
	return _begun


## Whether a worker is still making what `begin` began.
func busy() -> bool:
	return _begun and not FeelJobsScript.is_done(_task)


## What `begin` began given to the shaders if it is done; whether it is (or nothing was begun). Never waits.
func hand_over() -> bool:
	if busy():
		return false
	finish()
	return true


## What `begin` began, waited for and handed over (nothing begun: nothing done).
func finish() -> void:
	if not _begun:
		return
	_begun = false
	if _task >= 0:
		FeelJobsScript.wait(_task)
		_task = -1
	if _made:
		_image.set_data(views * SLOT_WIDTH, SLOT_HEIGHT * 2, false, Image.FORMAT_RGBA8, bytes)
		var texture: Texture2D = _upload.hand(_image)
		if texture != _bound:
			_bound = texture
			RenderingServer.global_shader_parameter_set(MAP, texture)
		RenderingServer.global_shader_parameter_set(NOW, _now)
	_tell()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		FeelJobsScript.wait(_task)


## The first `count` of `rows` light still from now on (0: none), until told anew.
func hold_still(rows: PackedFloat32Array, count: int) -> void:
	finish()
	# The picture is worked out once more, without those that went.
	_moved = maxi(_moved, stills)
	stills = count
	still_rest = 0.0
	for k in count:
		still_rest = maxf(still_rest, rows[k * GlowScript.ROW + GlowScript.R_GAIN])
	_still_rows = rows.duplicate()
	_still_at.fill(Vector3.ZERO)


## The still lights summed anew for each view that moved to another cell; whether any was.
func _sum_stills() -> bool:
	var any: bool = false
	still_sums.resize(views * SLOT_WIDTH * SLOT_HEIGHT * SUMS)
	for view in views:
		var key := Vector3(corners[view].x, corners[view].y, cell)
		if key == _still_at[view]:
			continue
		_still_at[view] = key
		still_summed += 1
		any = true
		if _kernel != null:
			_kernel.call(&"glow_still", self, view, _still_rows, stills)
		else:
			_still(view)
	return any


func _still(view: int) -> void:
	sums.fill(0.0)
	for k in stills:
		_light(_still_rows, k * GlowScript.ROW, corners[view].x, corners[view].y)
	var from: int = view * SLOT_WIDTH * SLOT_HEIGHT * SUMS
	for k in SLOT_WIDTH * SLOT_HEIGHT * SUMS:
		still_sums[from + k] = sums[k]


## Every view's slot on the global uniforms, where it changed: its corner, its cell and its number from 1 (0: no
## light).
func _tell() -> void:
	for k in VIEWS_MOST:
		var key := Vector4(corners[k].x, corners[k].y, cell, float(k + 1)) if lit and k < views else Vector4.ZERO
		if key != _keys[k]:
			_keys[k] = key
			RenderingServer.global_shader_parameter_set(VIEWS[k], key)


## No light until the next `begin`, whatever a worker is still at: nothing is waited for. Before this is freed: `finish`.
func dark() -> void:
	lit = false
	_tell()


func _work(rows: PackedFloat32Array, count: int) -> void:
	var rest: float = still_rest if stills > 0 else 0.0
	for k in count:
		rest = maxf(rest, rows[k * GlowScript.ROW + GlowScript.R_GAIN])
	for view in views:
		if stills > 0:
			var each: int = SLOT_WIDTH * SLOT_HEIGHT * SUMS
			sums = still_sums.slice(view * each, (view + 1) * each)
		else:
			sums.fill(0.0)
		for k in count:
			_light(rows, k * GlowScript.ROW, corners[view].x, corners[view].y)
		_bake(view, rest)


func _light(rows: PackedFloat32Array, i: int, ox: float, oy: float) -> void:
	var ax: float = rows[i + GlowScript.R_AT]
	var ay: float = rows[i + GlowScript.R_AT + 1]
	var bx: float = rows[i + GlowScript.R_END] - ax
	var by: float = rows[i + GlowScript.R_END + 1] - ay
	var strength: float = rows[i + GlowScript.R_STRENGTH]
	var reach: float = maxf(rows[i + GlowScript.R_REACH], cell * 1.5)
	var kind: int = int(rows[i + GlowScript.R_KIND])
	var burst: float = rows[i + GlowScript.R_BURST]
	var line: bool = rows[i + GlowScript.R_LINE] > 0.0
	var wx: float = rows[i + GlowScript.R_WAY]
	var wy: float = rows[i + GlowScript.R_WAY + 1]
	var most: float = reach * 1.3
	var c0: int = maxi(floori((minf(ax, ax + bx) - most - ox) / cell), 0)
	var c1: int = mini(floori((maxf(ax, ax + bx) + most - ox) / cell), SLOT_WIDTH - 1)
	var l0: int = maxi(floori((minf(ay, ay + by) - most - oy) / cell), 0)
	var l1: int = mini(floori((maxf(ay, ay + by) + most - oy) / cell), SLOT_HEIGHT - 1)
	var long: float = bx * bx + by * by
	# A short wake is hardly one: it cools by how long it is, so no edge stands behind the light.
	var wake: float = 0.0 if line else _smooth((sqrt(long) - 6.0) / 94.0)
	var ember: float = EMBERS[kind]
	var edges: float = lerpf(EDGES[kind], BURST_EDGES, burst)
	var warm: float = (1.0 if kind == GlowScript.FIRE else 0.0) * (1.0 - burst)
	for l in range(l0, l1 + 1):
		var py: float = oy + (float(l) + 0.5) * cell - ay
		for c in range(c0, c1 + 1):
			var px: float = ox + (float(c) + 0.5) * cell - ax
			var along: float = clampf((px * bx + py * by) / maxf(long, 1.0), 0.0, 1.0)
			var dx: float = bx * along - px
			var dy: float = (by * along - py) * 1.2
			var far: float = sqrt(dx * dx + dy * dy)
			var cold: float = along * wake
			# Brighter ahead of it than beside it.
			var lean: float = 1.0 - 0.3 * ((dx * wx + dy * wy) / maxf(far, 8.0)) * (1.0 - cold)
			var f: float = 1.0 - far / (reach * lean * (1.0 - 0.5 * cold))
			if f <= 0.0:
				continue
			var cool: float = _smooth(1.0 - cold)
			var w: float = strength * f * f * cool
			var red: float = cold * ember
			var s: int = (l * SLOT_WIDTH + c) * SUMS
			sums[s] += (rows[i + GlowScript.R_COLOUR] * (1.0 - red) + EMBER.x * red) * w
			sums[s + 1] += (rows[i + GlowScript.R_COLOUR + 1] * (1.0 - red) + EMBER.y * red) * w
			sums[s + 2] += (rows[i + GlowScript.R_COLOUR + 2] * (1.0 - red) + EMBER.z * red) * w
			sums[s + 3] += w
			sums[s + 4] += dx / (far + 6.0) * w
			sums[s + 5] += dy / (far + 6.0) * w
			sums[s + 6] += edges * w
			sums[s + 7] += warm * w
			sums[s + 8] += rows[i + GlowScript.R_GAIN] * w


static func _smooth(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func _bake(view: int, rest: float) -> void:
	var wide: int = views * SLOT_WIDTH
	for l in SLOT_HEIGHT:
		for c in SLOT_WIDTH:
			var s: int = (l * SLOT_WIDTH + c) * SUMS
			var up: int = (l * wide + view * SLOT_WIDTH + c) * 4
			var low: int = ((l + SLOT_HEIGHT) * wide + view * SLOT_WIDTH + c) * 4
			var w: float = sums[s + 3]
			if w <= 0.0:
				bytes[up] = 0
				bytes[up + 1] = 0
				bytes[up + 2] = 0
				bytes[up + 3] = 0
				bytes[low] = 128
				bytes[low + 1] = 128
				bytes[low + 2] = 0
				bytes[low + 3] = _byte(rest / GAIN_MOST)
				continue
			# The sum bent to at most 1 (the brightest channel), its hue kept.
			var top: float = maxf(sums[s], maxf(sums[s + 1], sums[s + 2]))
			var bend: float = 1.0 / sqrt(1.0 + top * top)
			bytes[up] = _byte(sums[s] * bend)
			bytes[up + 1] = _byte(sums[s + 1] * bend)
			bytes[up + 2] = _byte(sums[s + 2] * bend)
			bytes[up + 3] = _byte(sums[s + 6] / w)
			bytes[low] = _byte(sums[s + 4] / w * 0.5 + 0.502)
			bytes[low + 1] = _byte(sums[s + 5] / w * 0.5 + 0.502)
			bytes[low + 2] = _byte(sums[s + 7] / w)
			bytes[low + 3] = _byte(sums[s + 8] / w / GAIN_MOST)


static func _byte(share: float) -> int:
	return int(clampf(share, 0.0, 1.0) * 255.0 + 0.5)
