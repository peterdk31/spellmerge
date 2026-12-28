extends SceneTree
## The shots on the GPU (performance, 2026-11-02; their heads, `shot_head.gdshader`, and the motes): a fixed scene of shots stepped by hand, in
## a window, timed and optionally saved frame by frame. Not run in the build (it needs a GPU, or a
## virtual display: llvmpipe stands in for one, slower, but its time follows the vertex count).
##
##   godot --path . --script res://tests/benchmark/shot_gpu.gd               time each scenario
##   godot --path . --script res://tests/benchmark/shot_gpu.gd -- --frames=DIR
##                                    also save each scenario's frames as DIR/<scenario>_<n>.png
##   ... -- --plain                   no lightning (one batch per layer: a change of
##                                    batching cannot move one shot over another)
##   ... -- --no-time                 save the frames only
##   ... -- --only=some               run one scenario (few, some, many)
##   ... -- --timed=N                 time N frames (TIMED_FRAMES; the first quarter left out)
##   ... -- --light                   with spell light (gameplay/feel/spell_light.gd, P3a) on the
##                                    shots: its light buffer's GPU time is printed too
##   ... -- --blockers                with --light: a crypt room's boxes that block light (atmosphere C:
##                                    BLOCKER_WALLS and BLOCKER_PILLARS, `SpellLight.set_blockers`),
##                                    so the lights near them test them
##   ... -- --mist                    with --light: the crypt's floor mist over the view (atmosphere F,
##                                    gameplay/feel/mist.gd; a crypt room's walls round it), so the
##                                    frame's GPU time holds its pass
##   ... -- --motes                   the mote scenes instead (P1c; `_mote_scene`): no shots, and
##                                    the mote ring full of motes in flight (none, the web's
##                                    default, the desktop's)
##   ... -- --marks                   the floor mark scene instead (P1c for P2a; `_mark_scene`):
##                                    frames with 300 new stamps and frames with none, by turns
##   ... -- --tail-motes              with a mote pool (Feel's, gameplay/feel/mote.gd) throwing the
##                                    shots' tails and particles (P1d, S5): the births' and the throws' CPU time is printed too, and
##                                    the motes are in the GPU time.
##   ... -- --giants=N                every shot a bolt by its card's shader, about N of them players' giants (docs/CARRIERS.md,
##                                    "Size"): half as big as four Bigger, half as five, an element each
##   ... -- --tailless-cap=N          the births' pool (TAILLESS_PARTICLE_CAP)
## (Since 2026-11-05 a shot's tail is motes, laid with --tail-motes: the shots are their cores
## and lights alone, and the trail rows and their `--no-tails` switch are gone.)
##
## Each scenario fills its own projectile manager (not the autoload) with `shots` shots from a
## seeded generator: four seats' and the enemies' (no actor) bolts, a fifth with lightning's look,
## the rest with up to three of the other card kinds, a third bouncing off the room's border. (The
## few orbit shots and the two wizards walking round as their anchors went with orbit as a
## modifier, 5A, 2026-11-09: a circling shot is drawn as the bolt it is, so it costs the GPU what a
## bolt does.) A shot that ends is replaced, so the count holds. The
## manager is stepped and drawn by hand at a fixed 60 steps a second, so a frame is the same on
## every run of the same code: a change that should look the same can be compared pixel by pixel
## (the saved frames of two checkouts). It prints `BENCH: shot gpu` lines: the GPU time of a frame
## (median and p95 over the measured frames, `RenderingServer` viewport timing), the shot
## instances, the vertices the batches send a frame (each runs the head's vertex stage) and the
## pool's shares.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const MarksScript := preload("res://gameplay/feel/marks.gd")
const MistScript := preload("res://gameplay/feel/mist.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
## Where motes are drawn (Feel's MOTE_Z), and the pool's rows (the desktop default).
const MOTE_Z: int = 16
const MOTE_CAP: int = 32768
## Where spell light is applied (Feel's LIGHT_Z).
const LIGHT_Z: int = 15

const ROOM := Rect2(0.0, 0.0, 640.0, 360.0)
const DT: float = 1.0 / 60.0
## `--giants`: a bolt's own shader, and the hit radius of one with four and with five Bigger.
const BOLT: Shader = preload("res://content/spells/carriers/bolt/bolt.gdshader")
const GIANT_RADIUS: Array[float] = [32.8, 52.4]
const GIANT_LOOKS: Array[int] = [ManagerScript.LOOK_EMBERS, ManagerScript.LOOK_FLECKS, ManagerScript.LOOK_SPARKS, ManagerScript.LOOK_PULL]
## Steps before the first frame is kept (the tails grow to their length), frames saved and frames timed.
const WARM_STEPS: int = 90
const SAVED_FRAMES: int = 4
const TIMED_FRAMES: int = 120
const SCENARIOS: Array[Dictionary] = [
	{"label": "few", "shots": 60},
	{"label": "some", "shots": 400},
	{"label": "many", "shots": 3000},
]
## The boxes that block light with `--blockers` (atmosphere C): a crypt room's, over the view: four
## low walls (128 x 32) and eight pillars (a 26 x 12 base with a 22 x 52 shaft over it).
const BLOCKER_WALLS: Array[Rect2] = [Rect2(96.0, 80.0, 128.0, 32.0), Rect2(416.0, 80.0, 128.0, 32.0), Rect2(96.0, 260.0, 128.0, 32.0), Rect2(416.0, 260.0, 128.0, 32.0)]
const BLOCKER_PILLARS: Array[Vector2] = [Vector2(80.0, 200.0), Vector2(200.0, 200.0), Vector2(320.0, 200.0), Vector2(440.0, 200.0), Vector2(560.0, 200.0), Vector2(260.0, 150.0), Vector2(380.0, 150.0), Vector2(320.0, 330.0)]
## The mote scenes (`--motes`): the ring's size, each row a mote in flight.
const MOTE_SCENES: Array[Dictionary] = [
	{"label": "no motes", "motes": 0},
	{"label": "motes web", "motes": MoteCap.DEFAULT_WEB},
	{"label": "motes desktop", "motes": MoteCap.DEFAULT_DESKTOP},
	{"label": "motes desktop, no glow", "motes": MoteCap.DEFAULT_DESKTOP, "glow": false},
]
## The mark scene (`--marks`): stamps on a frame with stamps, on a room the arena's size.
const MARK_STAMPS: int = 300
const MARK_ROOM := Rect2(0.0, 0.0, 704.0, 448.0)
## Frames in a run of the mark scene, and those left out at a run's start.
const MARK_RUN: int = 12
const MARK_SKIP: int = 4

var _mgr: ManagerScript = null
var _bus: EventsScript = null
var _table: Node = null
var _rng := RandomNumberGenerator.new()
var _frames_dir: String = ""
var _plain: bool = false
var _time: bool = true
var _only: String = ""
var _timed: int = TIMED_FRAMES
var _light: bool = false
var _blockers: bool = false
var _use_mist: bool = false
var _mist: MistScript = null
var _spell_light: SpellLightScript = null
var _motes_only: bool = false
var _marks_only: bool = false
var _use_motes: bool = false
var _tailless_cap: int = -1
var _giants: int = -1
var _bolt: int = 0
var _motes: MotesScript = null
var _mote_kinds: Array[MoteKind] = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
			DirAccess.make_dir_recursive_absolute(_frames_dir)
		elif arg == "--plain":
			_plain = true
		elif arg == "--no-time":
			_time = false
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
		elif arg == "--light":
			_light = true
		elif arg == "--blockers":
			_blockers = true
		elif arg == "--mist":
			_use_mist = true
		elif arg == "--motes":
			_motes_only = true
		elif arg == "--marks":
			_marks_only = true
		elif arg == "--tail-motes":
			_use_motes = true
		elif arg.begins_with("--tailless-cap="):
			_tailless_cap = maxi(arg.substr(15).to_int(), 0)
		elif arg.begins_with("--giants="):
			_giants = maxi(arg.substr(9).to_int(), 0)
		elif arg.begins_with("--timed="):
			_timed = maxi(arg.substr(8).to_int(), 4)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("BENCH: shot gpu on %s" % RenderingServer.get_video_adapter_name())
	if _use_motes:
		var registry := RegistryScript.new()
		registry.scan()
		for kind: Resource in registry.get_all(&"motes"):
			_mote_kinds.append(kind as MoteKind)
		registry.free()
	if _motes_only:
		for scene: Dictionary in MOTE_SCENES:
			await _mote_scene(scene)
	elif _marks_only:
		await _mark_scene()
	else:
		for scenario: Dictionary in SCENARIOS:
			if _only.is_empty() or scenario["label"] == _only:
				await _scenario(scenario)
	_teardown()
	print("TRAIL GPU OK")
	quit(0)


func _teardown() -> void:
	if _spell_light != null:
		_spell_light.free()
		_spell_light = null
	if _motes != null:
		_motes.free()
		_motes = null
	if _mist != null:
		_mist.free()
		_mist = null
	for node: Node in [_mgr, _table]:
		if node != null and is_instance_valid(node):
			node.free()
	_bus = null
	_mgr = null
	_bus = null
	_table = null


## Hand the spell light BLOCKER_WALLS and BLOCKER_PILLARS (pillars as `light_blockers.gd` writes a
## crypt pillar: its ground's box, its hurt box as the shaft).
func _block_light() -> void:
	var boxes := PackedVector4Array()
	var bodies := PackedVector4Array()
	for wall in BLOCKER_WALLS:
		boxes.append(Vector4(wall.position.x, wall.position.y, wall.end.x, wall.end.y))
		bodies.append(Vector4(wall.position.x, wall.position.y, wall.end.x, 1.0))
	for feet in BLOCKER_PILLARS:
		boxes.append(Vector4(feet.x - 13.0, feet.y - 12.0, feet.x + 13.0, feet.y))
		bodies.append(Vector4(feet.x - 13.0, feet.y - 54.0, feet.x + 13.0, 1.0))
	_spell_light.set_blockers(boxes, bodies, boxes.size())


func _scenario(scenario: Dictionary) -> void:
	_teardown()
	_rng.seed = 20261102
	_bus = EventsScript.new()
	_table = ActorSeats.table()
	_mgr = ManagerScript.new()
	_mgr.actors = _table
	_mgr.events = _bus
	_mgr.set_bounds(ROOM.grow(32.0))
	var shots: int = scenario["shots"]
	_mgr.set_cap(maxi(shots + 64, 256))
	if _tailless_cap >= 0:
		_mgr.tailless_particle_cap = _tailless_cap
	root.add_child(_mgr)
	if _giants >= 0:
		_bolt = _mgr.register_body(BOLT, ManagerScript.MESH_HEAD)
	if _light:
		_spell_light = SpellLightScript.new(LIGHT_Z)
		root.add_child(_spell_light)
		if _blockers:
			_block_light()
		if _use_mist:
			_mist = MistScript.new(-1)
			root.add_child(_mist)
			_mist.use_light(_spell_light.buffer())
			var walls: Array[Rect2] = BLOCKER_WALLS.duplicate()
			walls.append_array([Rect2(0.0, 0.0, 640.0, 24.0), Rect2(0.0, 336.0, 640.0, 24.0)] as Array[Rect2])
			_mist.lay(ROOM.size, walls, [] as Array[Rect2])
			_mist.use(load("res://content/rooms/crypt/crypt_mist.tres") as RoomMist)
	if _use_motes:
		_motes = MotesScript.new(MOTE_CAP, MOTE_Z, _mote_kinds)
		root.add_child(_motes)
		_mgr.shot_view.spark_motes = true
	# Stepped and drawn by hand only (see the top).
	_mgr.set_process(false)
	_mgr.set_walls([Rect2(0.0, 0.0, 640.0, 8.0), Rect2(0.0, 352.0, 640.0, 8.0), Rect2(0.0, 0.0, 8.0, 360.0), Rect2(632.0, 0.0, 8.0, 360.0)] as Array[Rect2])
	for i in shots:
		_spawn(shots)
	for _n in WARM_STEPS:
		_step(shots)
	var label: String = scenario["label"]
	if not _frames_dir.is_empty():
		for f in SAVED_FRAMES:
			_step(shots)
			_mgr.update_draw(1.0)
			_throw_motes(WARM_STEPS + f)
			await process_frame
			await process_frame
			var image: Image = root.get_texture().get_image()
			image.save_png("%s/%s_%d.png" % [_frames_dir, label, f])
	var times: PackedFloat64Array = PackedFloat64Array()
	var light_times: PackedFloat64Array = PackedFloat64Array()
	var draw_times: PackedFloat64Array = PackedFloat64Array()
	var wall_times: PackedFloat64Array = PackedFloat64Array()
	var mote_times: PackedFloat64Array = PackedFloat64Array()
	var step_times: PackedFloat64Array = PackedFloat64Array()
	var births: int = 0
	var last: int = Time.get_ticks_usec()
	for f in _timed if _time else 0:
		var stepped: int = Time.get_ticks_usec()
		_step(shots)
		if _mist != null:
			_mist.step(float(f) * DT, PackedVector2Array(), 0)
		step_times.append(float(Time.get_ticks_usec() - stepped) / 1000.0)
		var before: int = Time.get_ticks_usec()
		_mgr.update_draw(1.0)
		draw_times.append(float(Time.get_ticks_usec() - before) / 1000.0)
		births += _mgr.spark_birth_count
		before = Time.get_ticks_usec()
		_throw_motes(WARM_STEPS + SAVED_FRAMES + f)
		mote_times.append(float(Time.get_ticks_usec() - before) / 1000.0)
		await process_frame
		var now: int = Time.get_ticks_usec()
		wall_times.append(float(now - last) / 1000.0)
		last = now
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		if _spell_light != null:
			# Grid lighting: no light buffer is drawn; its cost is the CPU's (in the frame's wall time).
			light_times.append(0.0)
	if times.is_empty():
		print("BENCH: shot gpu %s: frames saved" % label)
		return
	# The first frames after a change of mesh compile and upload: leave a quarter out.
	times = times.slice(_timed / 4)
	var sorted: PackedFloat64Array = times.duplicate()
	sorted.sort()
	print("BENCH: shot gpu %s: %d shots (%d drawn, %d vertices a frame), GPU median %.2f ms, p95 %.2f ms; particles' share %.2f" % [
		label, shots, _mgr.drawn, _vertices(), sorted[sorted.size() / 2],
		sorted[int(float(sorted.size()) * 0.95)], _mgr.particle_share])
	draw_times = draw_times.slice(_timed / 4)
	draw_times.sort()
	wall_times = wall_times.slice(_timed / 4)
	wall_times.sort()
	step_times = step_times.slice(_timed / 4)
	step_times.sort()
	print("BENCH: shot gpu %s: update_draw CPU median %.2f ms; the step (with its new shots) median %.2f ms; a whole frame median %.1f ms (wall clock); native %s" % [
		label, draw_times[draw_times.size() / 2], step_times[step_times.size() / 2], wall_times[wall_times.size() / 2], "on" if _mgr.is_native() else "off"])
	if _motes != null:
		mote_times = mote_times.slice(_timed / 4)
		mote_times.sort()
		print("BENCH: shot gpu %s: %.1f births a frame, throwing them CPU median %.3f ms, %d mote chunks shown" % [
			label, float(births) / float(_timed), mote_times[mote_times.size() / 2], _motes.chunks_shown()])
	if not light_times.is_empty():
		light_times = light_times.slice(_timed / 4)
		light_times.sort()
		print("BENCH: shot gpu %s: spell light buffer GPU median %.2f ms, p95 %.2f ms (the apply pass is in the frame's)" % [
			label, light_times[light_times.size() / 2], light_times[int(float(light_times.size()) * 0.95)]])


## The shots' births (tails and particles) of the last `update_draw` thrown as motes, and the pool stepped to frame `n`.
func _throw_motes(n: int) -> void:
	if _motes == null:
		return
	_motes.give_off(_mgr.spark_births, _mgr.spark_birth_count)
	_motes.step(float(n) * DT)


## The vertices the batches send the GPU this frame: each batch's instances x its mesh's vertices.
func _vertices() -> int:
	var total: int = 0
	# A biome's batches draw by room, under each batch's node (core/projectiles/draw_regions.gd).
	var batches: Array[Node] = _mgr.get_children()
	for child in _mgr.get_children():
		batches.append_array(child.get_children())
	for child in batches:
		var batch := child as MultiMeshInstance2D
		if batch != null and batch.multimesh.mesh is ArrayMesh:
			total += batch.multimesh.visible_instance_count * (batch.multimesh.mesh as ArrayMesh).surface_get_array_len(0)
		elif batch != null:
			total += batch.multimesh.visible_instance_count * 4
	return total


## One step: the step, and new shots for the ones that ended.
func _step(shots: int) -> void:
	_mgr.step(DT)
	while _mgr.get_count() < shots:
		_spawn(shots)


func _spawn(shots: int) -> void:
	var caster: int = _rng.randi_range(-1, 3)
	var radius: float = _rng.randf_range(2.0, 8.0)
	var giant: bool = _giants > 0 and caster >= 0 and _rng.randf() < 1.25 * float(_giants) / float(shots)
	if giant:
		radius = GIANT_RADIUS[_rng.randi_range(0, 1)]
	var at := Vector2(_rng.randf_range(24.0, 616.0), _rng.randf_range(24.0, 336.0))
	var velocity := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(90.0, 520.0)
	var slot: int = _mgr.spawn(caster, at, velocity, _rng.randf_range(0.5, 2.0), radius)
	if slot >= 0 and _rng.randf() < 0.33:
		_mgr.set_bounce(slot, 3)
	if slot < 0:
		return
	if _giants >= 0:
		_mgr.set_body(slot, _bolt)
	if giant:
		_mgr.set_look(slot, ManagerScript.pack_look(PackedInt32Array([GIANT_LOOKS[_rng.randi_range(0, GIANT_LOOKS.size() - 1)]])))
		_mgr.set_core(slot, Color.from_hsv(_rng.randf(), 0.7, 1.0))
		return
	var kinds := PackedInt32Array()
	if _rng.randf() < 0.2 and not _plain:
		kinds.append(ManagerScript.LOOK_SPARKS)
	for k in _rng.randi_range(0, 3):
		var kind: int = _rng.randi_range(1, ManagerScript.LOOK_COUNT - 1)
		if kind != ManagerScript.LOOK_SPARKS:
			kinds.append(kind)
	_mgr.set_look(slot, ManagerScript.pack_look(kinds))
	_mgr.set_core(slot, Color.from_hsv(_rng.randf(), 0.7, 1.0))


## A mote scene (`--motes`): a pool of `scene.motes` rows with the real kinds (content/motes), every
## row a mote in flight (thrown a frame's FRAME_ROWS at a time, living 3.5 to 4 s, so all are in
## the air or lying while timed), and no shots. Prints the frame's GPU time and the vertices the
## motes send (every row of a shown chunk runs the vertex stage, alive or not).
func _mote_scene(scene: Dictionary) -> void:
	_teardown()
	var label: String = scene["label"]
	var cap: int = scene["motes"]
	var registry: RegistryScript = RegistryScript.new()
	registry.scan()
	var kinds: Array[MoteKind] = []
	for found: Resource in registry.get_all(&"motes"):
		if found is MoteKind:
			kinds.append(found as MoteKind)
	registry.free()
	var motes: MotesScript = null
	var now: float = 0.0
	if cap > 0:
		motes = MotesScript.new(cap, 0, kinds)
		root.add_child(motes)
		_rng.seed = 20261104
		var left: int = cap
		while left > 0:
			motes.step(now)
			var n: int = mini(left, MotesScript.FRAME_ROWS)
			var at := Vector2(_rng.randf_range(40.0, 600.0), _rng.randf_range(40.0, 320.0))
			motes.burst(_rng.randi_range(0, kinds.size() - 1), at, Vector2.RIGHT, n, Vector2(20.0, 160.0), 360.0, Vector2(10.0, 90.0), Vector2(3.5, MotesScript.LIFE_MAX), 0, Color(1.0, 0.6, 0.2))
			left -= n
		motes.step(now)
		if not bool(scene.get("glow", true)):
			# The glow's pixels round a hot mote (more fragments a mote) off: the rest is the
			# vertex stage and the motes' own pixels.
			((motes.get_child(0) as MultiMeshInstance2D).material as ShaderMaterial).set_shader_parameter(&"glow_strength", 0.0)
	var times: PackedFloat64Array = PackedFloat64Array()
	for f in _timed:
		now += DT
		if motes != null:
			motes.step(now)
		await process_frame
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	var vertices: int = (motes.rows_drawn() * 4) if motes != null else 0
	if motes != null:
		motes.free()
	times = times.slice(_timed / 4)
	times.sort()
	print("BENCH: shot gpu %s: %d motes in flight (%d vertices a frame), GPU median %.2f ms, p95 %.2f ms" % [
		label, cap, vertices, times[times.size() / 2], times[int(float(times.size()) * 0.95)]])


## The mark scene (`--marks`): a floor mark layer (gameplay/feel/marks.gd) the arena's size with
## the real kinds (content/marks), and runs of MARK_RUN frames by turns with MARK_STAMPS new stamps
## each and with none (a GPU time is read some frames late, so the first frames of a run are left
## out). Prints the layer's GPU time on a frame with stamps (its tiles' viewports' together, each
## timed from its first mark), the layer's renders on the frames with none (a viewport that did not
## render keeps its last time, so its time says nothing there: it should render none), and the whole
## frame's GPU time on each.
func _mark_scene() -> void:
	_teardown()
	var registry: RegistryScript = RegistryScript.new()
	registry.scan()
	var kinds: Array[MarkKind] = []
	for found: Resource in registry.get_all(&"marks"):
		if found is MarkKind:
			kinds.append(found as MarkKind)
	registry.free()
	var marks: MarksScript = MarksScript.new(-1, kinds)
	root.add_child(marks)
	marks.enter(MARK_ROOM, null, 16.0)
	marks.set_floor_colors(PackedColorArray([Color(0.45, 0.42, 0.5), Color(0.3, 0.28, 0.35), Color(0.18, 0.16, 0.22)]))
	_rng.seed = 20261104
	var stamp_layer: PackedFloat64Array = PackedFloat64Array()
	var stamp_frame: PackedFloat64Array = PackedFloat64Array()
	var none_frame: PackedFloat64Array = PackedFloat64Array()
	var none_renders: int = 0
	var none_frames: int = 0
	for f in _timed * 2:
		var stamping: bool = (f / MARK_RUN) % 2 == 0
		if stamping:
			for n in MARK_STAMPS:
				var at := Vector2(_rng.randf_range(16.0, MARK_ROOM.size.x - 16.0), _rng.randf_range(16.0, MARK_ROOM.size.y - 16.0))
				marks.stamp(_rng.randi_range(0, kinds.size() - 1), at, _rng.randf_range(4.0, 24.0), marks.random_turn(), 0, Color(1.0, 0.6, 0.2))
		var renders: int = marks.renders
		marks.step()
		# A tile is made at its first mark: timed from then on.
		var tiles: Array[SubViewport] = marks.tile_viewports()
		for tile in tiles:
			RenderingServer.viewport_set_measure_render_time(tile.get_viewport_rid(), true)
		await process_frame
		# Only the tiles that rendered this frame: one that did not keeps its last time.
		var layer: float = 0.0
		for tile in tiles:
			if tile.render_target_update_mode == SubViewport.UPDATE_ONCE:
				layer += RenderingServer.viewport_get_measured_render_time_gpu(tile.get_viewport_rid())
		var frame: float = RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		if f < MARK_RUN * 2 or f % MARK_RUN < MARK_SKIP:
			continue
		if stamping:
			stamp_layer.append(layer)
			stamp_frame.append(frame)
		else:
			none_frame.append(frame)
			none_renders += marks.renders - renders
			none_frames += 1
	var made: int = marks.tiles_made()
	var bytes: int = marks.texture_bytes()
	marks.free()
	for list: PackedFloat64Array in [stamp_layer, stamp_frame, none_frame]:
		list.sort()
	print("BENCH: shot gpu marks: %d stamps a frame: layer GPU median %.2f ms (p95 %.2f), whole frame median %.2f ms; no stamps: %d layer renders in %d frames, whole frame median %.2f ms; layer %dx%d, %d tiles made (%.1f MB)" % [
		MARK_STAMPS, stamp_layer[stamp_layer.size() / 2], stamp_layer[int(float(stamp_layer.size()) * 0.95)], stamp_frame[stamp_frame.size() / 2],
		none_renders, none_frames, none_frame[none_frame.size() / 2],
		int(MARK_ROOM.size.x), int(MARK_ROOM.size.y), made, bytes / 1048576.0])
