extends "res://tests/support/suite.gd"
## Feel's per-frame pieces on the worker threads (gameplay/feel/feel_jobs.gd; the owner's decision of
## 2026-11-22): every piece runs once, on one thread or many; and what the threaded effects draw is the
## same either way, to the byte: the light grid lit a view a thread (the kernel's view range against
## every view in one call, and the GDScript's), and the rooms' mists parted a room a thread.

const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const LightGridScript := preload("res://gameplay/feel/light_grid.gd")
const MistPartingScript := preload("res://gameplay/feel/mist_parting.gd")
const NativeScript := preload("res://core/native/native.gd")
const LightGridTest := preload("res://tests/gameplay/feel/test_light_grid.gd")

const ROWS: int = 160
const PIECES: int = 37


## One piece's own record (each piece writes only its own).
class Seen:
	extends RefCounted
	var runs: int = 0
	var sum: int = 0


var _seen: Array[Seen] = []


func _mark(piece: int) -> void:
	var own: Seen = _seen[piece]
	own.runs += 1
	for k in 2000:
		own.sum += (piece * 31 + k) % 7


func test_every_piece_runs_once_on_one_thread_or_many() -> void:
	for threaded: bool in [false, true]:
		var jobs := FeelJobsScript.new()
		jobs.threaded = threaded
		_seen.clear()
		for piece in PIECES:
			_seen.append(Seen.new())
		jobs.run(_mark, PIECES)
		var once: bool = true
		var sums_same: bool = true
		for piece in PIECES:
			once = once and _seen[piece].runs == 1
			var want: int = 0
			for k in 2000:
				want += (piece * 31 + k) % 7
			sums_same = sums_same and _seen[piece].sum == want
		check(once, "every piece ran exactly once (threaded %s)" % threaded)
		check(sums_same, "and did all of its work before `run` returned (threaded %s)" % threaded)
		check(jobs.groups == (1 if threaded else 0), "a group on the threads only when threaded (%d)" % jobs.groups)
		jobs.run(_mark, 0)
		check(jobs.pieces == PIECES, "no pieces, nothing run")


func test_threads_by_default_wherever_the_build_has_them_the_web_too() -> void:
	# The switch's default is the build's: never threads where the engine has none; the threaded web
	# build has them (#998; perf plan F5).
	if not OS.has_feature("threads"):
		check(not FeelJobsScript.default_threaded(), "no threads by default")
	else:
		check(FeelJobsScript.default_threaded() == (OS.has_feature("web") or OS.get_processor_count() >= FeelJobsScript.CORES_FOR_THREADS), "threads by default on a machine of enough cores, and on the web")
	var source: String = FileAccess.get_file_as_string("res://gameplay/feel/feel_jobs.gd")
	check(not source.contains("not OS.has_feature(\"web\")"), "the web is not left out")


func test_threads_by_default_only_with_four_cores_or_more() -> void:
	# The owner's answer on #917: on fewer cores the workers take what the rest of the frame needs.
	check(FeelJobsScript.CORES_FOR_THREADS == 4, "four cores")
	for cores in [1, 2, 3]:
		check(not FeelJobsScript.threads_by_default(true, cores), "no threads by default on %d cores" % cores)
	for cores in [4, 6, 16]:
		check(FeelJobsScript.threads_by_default(true, cores), "threads by default on %d cores" % cores)
	check(not FeelJobsScript.threads_by_default(false, 16), "none where the build has no threads, whatever the cores")


func test_threads_by_default_on_the_web_whatever_cores_it_says() -> void:
	# The engine's web build says at most 2 cores on any machine (the room-load hitches of 2026-12-14:
	# under the cores' rule no web build ever drew a room's ground ahead), so the threaded web takes
	# its threads (#998) without that rule; a web build without threads still has none.
	for cores in [1, 2, 8]:
		check(FeelJobsScript.threads_by_default(true, cores, true), "the threaded web has threads saying %d cores" % cores)
	check(not FeelJobsScript.threads_by_default(false, 2, true), "a web build without threads has none")


## A grid over three views (the third over the first's middle) with tints and boxes, as the light
## grid's own test lays it.
static func _grid(native: bool) -> LightGridScript:
	var grid := LightGridScript.new()
	grid.set_cell(LightGridScript.CELL)
	var boxes := PackedVector4Array([Vector4(-40.0, -30.0, 600.0, 330.0), Vector4(1985.0, 993.0, 2310.0, 1170.0), Vector4(150.0, 90.0, 470.0, 270.0)])
	grid.fit(boxes, 3)
	var tints := PackedColorArray()
	tints.resize(32)
	tints[2] = Color(0.31, 0.84, 0.86, LightGridScript.INFUSION_MARK)
	tints[9] = Color(0.63, 0.19, 0.60, LightGridScript.INFUSION_MARK)
	grid.use_tints(tints)
	var walls := PackedVector4Array([Vector4(100.0, 100.0, 132.0, 116.0), Vector4(300.0, 60.0, 340.0, 200.0)])
	var bodies := PackedVector4Array([Vector4(100.0, 60.0, 132.0, 1.0), Vector4(300.0, 60.0, 340.0, 0.6)])
	grid.set_blockers(walls, bodies, 2)
	grid.use_native(native)
	return grid


## The lights of a frame on the views `first` to `first` + `views` - 1 of `grid`.
static func _light_views(grid: LightGridScript, first: int, views: int) -> void:
	grid.add_rows(LightGridTest._rows(LightGridScript.ROWS_FLASH, 11), ROWS, LightGridScript.ROWS_FLASH, 1.0, 0.0, 3.25, false, first, views)
	grid.add_rows(LightGridTest._rows(LightGridScript.ROWS_FLASH, 13), ROWS, LightGridScript.ROWS_FLASH, 1.6, 10.0, 3.25, true, first, views)
	grid.add_rows(LightGridTest._rows(LightGridScript.ROWS_SPOT, 15), ROWS, LightGridScript.ROWS_SPOT, 1.0, 0.0, 3.25, true, first, views)
	grid.add_rows(LightGridTest._rows(LightGridScript.ROWS_CUE, 17), ROWS, LightGridScript.ROWS_CUE, 1.0, 0.0, 3.25, true, first, views)


var _split_grid: LightGridScript = null


func _light_one_view(view: int) -> void:
	_light_views(_split_grid, view, 1)


func test_the_grid_lit_a_view_a_thread_is_the_grid_lit_at_once() -> void:
	var whole: LightGridScript = _grid(false)
	whole.clear()
	_light_views(whole, 0, LightGridScript.VIEWS_MOST)
	whole.bake()
	var by_view: LightGridScript = _grid(false)
	by_view.clear()
	for view in by_view.view_count:
		_light_views(by_view, view, 1)
	by_view.bake()
	check(by_view.rgb.to_byte_array() == whole.rgb.to_byte_array(), "the GDScript: each view lit alone, every cell the same to the bit")
	var lit: int = 0
	for c in whole.rgb.size():
		lit += 1 if whole.rgb[c] > 0.0 else 0
	check(lit > 500, "and the frame lights cells in every view (%d channels)" % lit)
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "the native module is loaded")
		return
	_split_grid = _grid(true)
	check(_split_grid.can_split(), "the kernel's grid lights its views apart")
	check(not whole.can_split(), "the GDScript's keeps to one thread")
	var jobs := FeelJobsScript.new()
	jobs.threaded = true
	for round in 3:
		_split_grid.clear()
		jobs.run(_light_one_view, _split_grid.view_count)
		_split_grid.bake()
		check(_split_grid.rgb.to_byte_array() == whole.rgb.to_byte_array(), "the kernel, a view a thread: every cell as the GDScript's at once (round %d)" % round)
		check(_split_grid.baked() == whole.baked(), "and every byte handed to the texture (round %d)" % round)
	check(jobs.groups == 3, "the views ran on the threads")


var _mists: Array[MistPartingScript] = []
var _feet := PackedVector2Array()


func _part_one(room: int) -> void:
	_mists[room].work(1.0 / 60.0, _feet, _feet.size())


static func _rooms() -> Array[MistPartingScript]:
	var out: Array[MistPartingScript] = []
	for room in 5:
		var grid := MistPartingScript.new()
		grid.lay(Vector2(320.0 + 64.0 * room, 240.0), Vector2(400.0 * room, 0.0))
		out.append(grid)
	return out


func test_the_rooms_mists_parted_a_room_a_thread_are_the_same() -> void:
	var alone: Array[MistPartingScript] = _rooms()
	_mists = _rooms()
	var jobs := FeelJobsScript.new()
	jobs.threaded = true
	var same: bool = true
	for frame in 90:
		# Feet walking through every room, some of them in two.
		_feet.resize(0)
		for room in 5:
			_feet.append(Vector2(400.0 * room + 40.0 + 3.0 * frame, 60.0 + 1.5 * frame))
			_feet.append(Vector2(400.0 * room + 300.0 - 2.0 * frame, 200.0))
		for room in 5:
			alone[room].step(1.0 / 60.0, _feet, _feet.size())
		jobs.run(_part_one, _mists.size())
		for room in 5:
			_mists[room].upload()
			for x in [3, 11, 20, 33]:
				for y in [2, 9, 17, 25]:
					var at := Vector2(400.0 * room + 8.0 * x + 4.0, 8.0 * y + 4.0)
					same = same and _mists[room].parted_at(at) == alone[room].parted_at(at)
			same = same and _mists[room].live_cells() == alone[room].live_cells()
	check(same, "every room's cells parted as on one thread, every frame")
	var picture_same: bool = true
	var parted: bool = false
	for room in 5:
		picture_same = picture_same and _mists[room].picture_data() == alone[room].picture_data()
		parted = parted or _mists[room].live_cells() > 0
	check(picture_same, "and every room's picture the same, byte for byte")
	check(parted, "with cells parted to compare")
	check(jobs.groups == 90, "the rooms ran on the threads")


## The game's own scripts that put work on the engine's pool, and how many tasks of high priority each has under
## way at the most: with the workers the low ones take, one is left for a frame's groups (feel_jobs.gd, "Who may
## take a worker").
## `FeelJobs.start` has one for all its callers.
## The two in core/ are of low priority and nobody waits for them: a friend's machine comes in, and its list of the
## game's files and the packing of the state go beside the frames (core/sim/README.md, "The state on the wire").
const POOL_USERS: Dictionary[String, int] = {
	"res://core/registry/game_files.gd": 0, "res://core/sim/state_writer.gd": 0,
	"res://gameplay/feel/feel_jobs.gd": 1, "res://gameplay/run/world_ahead.gd": 1,
}


func test_only_these_put_work_on_the_pool() -> void:
	var found: Dictionary[String, int] = {}
	for folder: String in ["res://core", "res://gameplay", "res://hud", "res://net", "res://content", "res://bench"]:
		_pool_users(folder, found)
	var files: Array = found.keys()
	files.sort()
	check_equal(files, POOL_USERS.keys(), "who names WorkerThreadPool: another long job goes through FeelJobs.start_beside")
	for file: String in found:
		check_equal(found[file], POOL_USERS.get(file, 0), "%s: its tasks of high priority" % file)


## The files under `folder` that call the pool, each with how many calls start a task of high priority.
func _pool_users(folder: String, found: Dictionary[String, int]) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd") or file.begins_with("test_"):
			continue
		for line: String in FileAccess.get_file_as_string(folder.path_join(file)).split("\n"):
			if line.contains("WorkerThreadPool.") and not line.strip_edges().begins_with("#"):
				var path: String = folder.path_join(file)
				found[path] = int(found.get(path, 0)) + (1 if line.contains("add_task(") and line.contains(", true") else 0)
	for sub: String in DirAccess.get_directories_at(folder):
		_pool_users(folder.path_join(sub), found)


func test_the_webs_pool_has_a_worker_for_a_frames_group() -> void:
	var high: int = 0
	for file: String in POOL_USERS:
		high += POOL_USERS[file]
	var share: float = float(ProjectSettings.get_setting("threading/worker_pool/low_priority_thread_ratio"))
	var presets := ConfigFile.new()
	check_equal(presets.load("res://export_presets.cfg"), OK, "the presets")
	var webs: int = 0
	for section: String in presets.get_sections():
		if presets.has_section_key(section, "threads/godot_pool_size"):
			webs += 1
			var workers: int = int(presets.get_value(section, "threads/godot_pool_size"))
			check(high + maxi(1, int(workers * share)) < workers, "%s: %d workers, %d at tasks of high priority and the low ones' share" % [section, workers, high])
	check(webs > 0, "the web's presets")


## Holds its worker until it is let go.
func _hold(begun: Semaphore, gate: Semaphore) -> void:
	begun.post()
	gate.wait()


func _nothing(_piece: int) -> void:
	pass


## What is begun in a frame goes one after another on one worker; what no worker took up yet is done by who waits for it.
func test_what_is_begun_in_a_frame_is_done_in_a_line_and_never_waited_behind() -> void:
	var jobs := FeelJobsScript.new()
	jobs.threaded = true
	var begun := Semaphore.new()
	var gate := Semaphore.new()
	var on: Array[int] = [0, 0]
	var slow := FeelJobsScript.InFrame.new(func() -> void:
		on[0] = OS.get_thread_caller_id()
		_hold(begun, gate))
	var second := FeelJobsScript.InFrame.new(func() -> void: on[1] = OS.get_thread_caller_id())
	check(second.is_done(), "nothing begun: nothing to do")
	check(jobs.start(slow), "begun")
	begun.wait()
	check(jobs.start(second), "begun behind it")
	check(not slow.is_done() and not second.is_done() and on[1] == 0, "the second waits for its turn, on no other worker")
	second.wait()
	check(on[1] == OS.get_thread_caller_id() and second.is_done(), "waited for, it is done here, the first still under way")
	on[1] = 0
	jobs.start(second)
	second.let_go()
	check(on[1] == 0 and second.is_done(), "let go of before its turn, it is not done")
	var order: Array[int] = []
	var late := FeelJobsScript.InFrame.new(func() -> void: order.append(2))
	var soon := FeelJobsScript.InFrame.new(func() -> void: order.append(1))
	jobs.start(late)
	jobs.start(soon, true)
	gate.post()
	while not late.is_done() or not soon.is_done():
		OS.delay_usec(50)
	check_equal(order, [1, 2] as Array[int], "what the frame waits for goes before the rest")
	late.wait()
	soon.wait()
	slow.wait()
	check(on[0] != OS.get_thread_caller_id() and slow.is_done(), "the first on a worker")
	var times: Array[int] = [0]
	var often := FeelJobsScript.InFrame.new(func() -> void: times[0] += 1)
	for k in 500:
		jobs.start(often)
		if k % 3 == 0:
			OS.delay_usec(20)
		often.wait()
		if times[0] != k + 1:
			break
	check_equal(times[0], 500, "each time it is begun it is done once")
	jobs.threaded = false
	check(not jobs.start(often) and often.is_done(), "with no threads its caller does it")


## The game's work at its fullest, each held: a frame's group is done all the same.
func test_a_frames_group_runs_while_the_games_long_work_does() -> void:
	if not OS.has_feature("threads") or OS.get_processor_count() < FeelJobsScript.CORES_FOR_THREADS:
		return
	var high: int = 0
	for file: String in POOL_USERS:
		high += POOL_USERS[file]
	if high + 2 > OS.get_processor_count():
		check(false, "more tasks of high priority than leave a worker on %d cores" % OS.get_processor_count())
		return
	var begun := Semaphore.new()
	var gate := Semaphore.new()
	var held: Array[int] = []
	for file: String in POOL_USERS:
		for k in POOL_USERS[file]:
			held.append(WorkerThreadPool.add_task(_hold.bind(begun, gate), true))
			begun.wait()
	for k in 12:
		held.append(FeelJobsScript.start_beside(_hold.bind(begun, gate)))
	begun.wait()
	var group: int = WorkerThreadPool.add_group_task(_nothing, 8, -1, true)
	var from: int = Time.get_ticks_msec()
	while not WorkerThreadPool.is_group_task_completed(group) and Time.get_ticks_msec() - from < 5000:
		OS.delay_usec(200)
	check(WorkerThreadPool.is_group_task_completed(group), "the group is done with every long job still held")
	for task in held:
		gate.post()
	WorkerThreadPool.wait_for_group_task_completion(group)
	for task in held:
		FeelJobsScript.wait(task)
