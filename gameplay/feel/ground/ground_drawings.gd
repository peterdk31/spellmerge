extends RefCounted
## The mirrored pieces' ground drawings, kept and drawn ahead (open world OW10, "No hitch";
## the crossing task of 2026-12-11): `GroundLayout`'s store of `GroundShape.draw` results by template
## and mirroring (a drawing is a function of those alone, so a kept one is the same, pixel for pixel).
##
## - **Kept, the one wanted last let go** (`KEEP_BYTES`): past the limit the kept drawing ranked
##   farthest by `rank_of` goes (without it, the one used longest ago: a drawing put on or asked for
##   again becomes the newest). The look-ahead's ring holds more than the limit, so letting the
##   oldest go dropped the near drawings done first for the far ones done after. A drawing bigger
##   than half of it is not kept.
## - **Drawn ahead on a worker thread** (`prepare`): a piece about to be laid (Feel's look-ahead,
##   `laid_looks.gd`) has its drawing started on a worker thread (`FeelJobs.start_beside`), so no frame of the game's
##   thread draws a whole piece. The native kernel draws it there on one thread of its own (its spec's
##   `threads` 1: the module's loop pool is the game thread's, native/src/jobs.h), with the same bits
##   on any count of threads (jobs.h, rule T2). At most `AHEAD_MOST` at once (`AHEAD_MOST_WEB` on the
##   web, whose workers are few); the rest wait, and the one wanted soonest starts next (`rank_of`,
##   asked as a worker frees: its pieces' distance from the wizards now; without it, in the order
##   asked). In the order asked, the piece a wizard reached next waited behind a ring of far pieces
##   queued before it (every piece comes into the look-ahead at its edge) and was drawn on the game's
##   thread (70 to 150 ms a frame; the frame-dips task of 2026-12-13). Without the native module, or where Feel
##   runs nothing on threads (`FeelJobs.default_threaded`), nothing is drawn ahead: the drawing is
##   drawn on the game's thread when the piece is laid, as before.
## - **Taken when laid** (`take`): kept, it is put on at once; still drawing, the game's thread waits
##   for the rest of it (on one thread: a drawing just started can take a few times what all the
##   module's threads would; the look-ahead starts it a second or more before it is needed); not
##   started, it is drawn now, on all the module's threads, as before the look-ahead.
## - **Too big to keep:** a drawing drawn ahead that is too big to keep is not drawn ahead again
##   (`prepare` says no, `was_dropped`) until it is taken: it is drawn as its piece is laid, as before,
##   so the workers never draw it over and over. One let go for newer ones may be drawn ahead again
##   (its waiting piece asks, `GroundLayout._drawing_ready`); done, it is the newest, and the piece's
##   job takes it the next frame. Measured: marking those too sent the crossing's worst frame back to
##   120 to 180 ms (the look-ahead's ring holds more than KEEP_BYTES of drawings). So a piece laid before its drawing is ready (a
##   teleport, a join) is still drawn correctly at once.
##
## View only: it draws pictures, never anything the simulation reads.

const ShapeScript := preload("res://gameplay/feel/ground/ground_shape.gd")
const NativeScript := preload("res://core/native/native.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")

## The most bytes of drawings kept. A crypt fight room's at 2x is 13 to 18 MB, a walkway's a few
## hundred KB; one walk of #1250's crossing benchmark meets about 35 drawings, 350 MB. Measured
## 2026-12-11 (tests/benchmark/world_crossing.gd, seeds 0 to 2): with the drawings drawn ahead, 64, 96
## and 160 MB give the same worst crossing frames, and 160 MB holds about 75 MB more at the most, so it
## stays 64 MB; the least used drawing is let go first.
const KEEP_BYTES: int = 64 * 1024 * 1024
## The most drawings drawn ahead at once (worker threads taken), on the desktop and on the web.
const AHEAD_MOST: int = 2
const AHEAD_MOST_WEB: int = 1

## Whether drawings may be drawn ahead on worker threads (off: never; tests of the plain path).
var ahead: bool = true
## A key's rank (`func(key: String) -> float`, lower: wanted sooner; its pieces' distance squared
## from the wizards): the waiting drawing ranked lowest starts first, and the kept one ranked highest
## is let go first. Unset: in the order asked, and the least used let go.
var rank_of: Callable = Callable()
## How many drawings were drawn (on any thread), drawn ahead, and waited for when laid.
var drawn: int = 0
var drawn_ahead: int = 0
var waited: int = 0
## The kept drawings by key, the least recently used first, and their bytes.
var _kept: Dictionary = {}
var _kept_bytes: int = 0
## The drawings being drawn ahead by key (`Ahead`), and those waiting for a worker, in order.
var _running: Dictionary = {}
var _queued: Array[Ahead] = []
## The drawings drawn ahead too big to keep, not taken yet (key: true; see the class doc).
var _dropped: Dictionary = {}
var _kernel: Object = null


## One drawing drawn ahead: its spec, the worker's task and what it drew.
class Ahead:
	extends RefCounted
	var key: String = ""
	var spec: Dictionary = {}
	var task: int = -1
	var art: Dictionary = {}
	var kernel: Object = null

	## On a worker thread: the drawing, its pictures made Images (reads only its own spec, writes
	## only `art`; no texture, no RenderingServer: `GroundShape.imaged`).
	func run() -> void:
		art = ShapeScript.imaged(ShapeScript.draw_with(kernel, spec))


## Let go (Feel freed, a test's part gone): the drawings under way are waited for first, so no worker
## writes into a job freed under it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for job: Ahead in _running.values():
			FeelJobsScript.wait(job.task)


## True when the drawing under `key` is kept (put on at once).
func is_kept(key: String) -> bool:
	return _kept.has(key)


## True when drawings may be drawn ahead here (on, a native module, worker threads): what `prepare`
## needs besides its key, so a caller builds no spec for nothing.
func can_prepare() -> bool:
	return ahead and FeelJobsScript.default_threaded() and _has_kernel()


## True when the drawing under `key` was drawn ahead too big to keep and not taken since (not drawn
## ahead again until it is).
func was_dropped(key: String) -> bool:
	return _dropped.has(key)


## True when the drawing under `key` is kept or being drawn ahead (or waits for a worker).
func is_known(key: String) -> bool:
	return _kept.has(key) or _running.has(key)


## How many drawings are being drawn ahead or wait for a worker.
func pending() -> int:
	return _running.size()


## The bytes kept.
func kept_bytes() -> int:
	return _kept_bytes


## Start drawing `spec` under `key` on a worker thread unless it is kept or already drawing (a kept
## one becomes the newest). True when it was started or queued.
func prepare(key: String, spec: Dictionary) -> bool:
	if _kept.has(key):
		_touch(key)
		return false
	if _running.has(key) or _dropped.has(key) or spec.is_empty() or not can_prepare():
		return false
	var job := Ahead.new()
	job.key = key
	job.spec = spec.duplicate()
	job.spec["threads"] = 1
	job.kernel = _kernel
	_running[key] = job
	_queued.append(job)
	_start_queued()
	return true


## Once a frame: the drawings drawn ahead that are done kept, and the waiting ones started.
func step() -> void:
	if _running.is_empty():
		return
	for key: String in _running.keys():
		var job: Ahead = _running[key]
		if job.task >= 0 and FeelJobsScript.is_done(job.task):
			_finish(job)
	_start_queued()


## The drawing of `spec` under `key`, for a piece laid now: kept, at once; drawing ahead, when done
## (the game's thread waits for the rest); else drawn now with `native` (see the class doc).
func take(key: String, spec: Dictionary, native: bool) -> Dictionary:
	_dropped.erase(key)
	if _kept.has(key):
		_touch(key)
		return _kept[key]
	var job: Ahead = _running.get(key, null)
	if job != null:
		if job.task < 0:
			# Still waiting for a worker: drawn now on all the module's threads instead.
			_queued.erase(job)
			_running.erase(key)
		else:
			waited += 1
			_finish(job)
			if not job.art.is_empty():
				return job.art
	var art: Dictionary = ShapeScript.imaged(ShapeScript.draw(spec, native))
	drawn += 1
	_keep(key, art)
	return art


## Every kept drawing let go; the ones drawing ahead are waited for and dropped.
func forget() -> void:
	for key: String in _running.keys():
		var job: Ahead = _running[key]
		FeelJobsScript.wait(job.task)
	_running.clear()
	_queued.clear()
	_dropped.clear()
	_kept.clear()
	_kept_bytes = 0


func _has_kernel() -> bool:
	if _kernel == null and NativeScript.loaded():
		_kernel = NativeScript.ground_kernel()
	return _kernel != null


func _start_queued() -> void:
	var most: int = AHEAD_MOST_WEB if OS.has_feature("web") else AHEAD_MOST
	var busy: int = _running.size() - _queued.size()
	while not _queued.is_empty() and busy < most:
		var job: Ahead = _queued[_soonest()]
		_queued.erase(job)
		job.task = FeelJobsScript.start_beside(job.run)
		if job.task < 0:
			_running.erase(job.key)
			continue
		busy += 1


## The waiting drawing to start next: the one ranked lowest by `rank_of` (the first asked among
## equals), or the first asked.
func _soonest() -> int:
	if not rank_of.is_valid():
		return 0
	var best: int = 0
	var best_rank: float = INF
	for at in _queued.size():
		var rank: float = float(rank_of.call(_queued[at].key))
		if rank < best_rank:
			best_rank = rank
			best = at
	return best


## The key that starts next of those waiting for a worker ("" when none; for tests).
func next_queued() -> String:
	return _queued[_soonest()].key if not _queued.is_empty() else ""


## The kept drawing to let go first, but `keeping`: the one ranked highest by `rank_of` (the least
## used among equals), or the least used.
func _farthest_kept(keeping: String) -> String:
	var worst: String = ""
	var worst_rank: float = -INF
	for key: String in _kept.keys():
		if key == keeping:
			continue
		if not rank_of.is_valid():
			return key
		var rank: float = float(rank_of.call(key))
		if rank > worst_rank or worst == "":
			worst_rank = rank
			worst = key
	return worst


## `job` waited for (done or not) and its drawing kept.
func _finish(job: Ahead) -> void:
	FeelJobsScript.wait(job.task)
	_running.erase(job.key)
	if job.art.is_empty():
		return
	drawn += 1
	drawn_ahead += 1
	_keep(job.key, job.art, true)


## `key` made the newest, when it is kept.
func touch(key: String) -> void:
	if _kept.has(key):
		_touch(key)


func _touch(key: String) -> void:
	var art: Dictionary = _kept[key]
	_kept.erase(key)
	_kept[key] = art


## Keep `art` under `key` as the newest, others let go past KEEP_BYTES (`_farthest_kept`; one bigger
## than half of it: not kept).
## `drawn_before`: drawn ahead (too big to keep, it is not drawn ahead again: `was_dropped`).
func _keep(key: String, art: Dictionary, drawn_before: bool = false) -> void:
	var bytes: int = bytes_of(art)
	if bytes > KEEP_BYTES / 2:
		if drawn_before:
			_dropped[key] = true
		return
	if _kept.has(key):
		_kept_bytes -= bytes_of(_kept[key])
		_kept.erase(key)
	while _kept_bytes + bytes > KEEP_BYTES and not _kept.is_empty():
		var gone: String = _farthest_kept(key)
		_kept_bytes -= bytes_of(_kept[gone])
		_kept.erase(gone)
	_kept[key] = art
	_kept_bytes += bytes


## The bytes of a drawing's pictures, bytes or Images (what keeping it holds).
static func bytes_of(art: Dictionary) -> int:
	var bytes: int = 0
	for value: Variant in art.values():
		if value is PackedByteArray:
			bytes += (value as PackedByteArray).size()
		elif value is Image:
			bytes += (value as Image).get_data_size()
	return bytes
