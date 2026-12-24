extends "res://tests/support/suite.gd"
## The GPU census (bench/gpu_census.gd; the owner's report of 2026-12-13, 25-30 fps in a run on the
## web): it counts what a frame asks of the GPU (render targets drawn, screen reads, the fill of shaded
## rects, the pictures uploaded), and a run's start stays within what it asked when it was measured, so
## a new full-screen pass, a second screen read, a room-sized layer shaded where it draws nothing or a
## texture uploaded every frame shows here; and its render targets hold little video memory (the
## floors' bakes near the picture alone, one panel's picture a seat shown). Headless runs draw
## nothing: these are the nodes' counts.

const GpuCensusScript := preload("res://bench/gpu_census.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const GroundLayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const DT: float = 1.0 / 60.0
## A run's start with one wizard, as measured on 2026-12-13 (cover_flat cut to the cells it draws): no
## screen read (the light's apply pass multiplies by blending since the owner's choice of 2026-12-14;
## a hole's lens reads its own rect, only while one is in view), the window's target and the mist's
## and the light's half-resolution targets drawn every frame (RUN_TARGET_NAMES), the shaded rects
## at most this many screens (the light, the mist, the floors), the flat cover none, and at most this
## many bytes uploaded a frame.
const RUN_SCREEN_READS: int = 0
## The targets drawn every frame, by the census's names: the window's, and since #1293 (the owner's
## "draw the mist at half resolution", 2026-12-14; this test's one target was not moved with it) the
## mist's thickness target of the one view (`gameplay/feel/mist_targets.gd`, MistTarget0: half the
## picture each way and a texel over), drawn every frame while the mist exists (spell light and fog
## on, as here), whatever of it is on screen; and since #1321 (the owner's choice of 2026-12-14, after
## the drawing audit) the spell light's factor target of the one view (`gameplay/feel/light_targets.gd`,
## LightTarget0: half the picture each way and a texel over), worked out there a quarter of the pixels
## and read back by the apply rect, while the spell light is on (as here). Any other target drawn
## every frame is new work for the GPU, to be named here with its reason.
const RUN_TARGET_NAMES: PackedStringArray = ["root", "LightTargets/LightTarget0", "MistTargets/MistTarget0"]
const RUN_FILL_MOST: float = 3.5
const RUN_FLAT_FILL_MOST: float = 0.01
const RUN_UPLOAD_BYTES_MOST: float = 256.0 * 1024.0
## The video memory a run's render targets hold (the owner's "cut it" of 2026-12-13): the floors'
## bakes of the pieces near the picture alone (`GroundLayout.keep_near`), and one cached panel's
## picture a seat shown (`CachedView` lets a hidden one's go). Measured on MEMORY_SEED's crypt map
## once the pieces' looks are done (2026-12-14): 171.6 MB (164.4 of bakes, 7.0 of a panel), and
## 227.5 MB with every laid piece's bake kept (no `keep_near`), counted the same way. It was
## first counted at the 40th frame with the looks still being drawn (118.7 MB, the limit 128 then),
## which a loaded machine reached later, holding more: the count followed the machine's speed.
## Since the owner's "pool 2 bake render targets" (2026-12-14), the two bakes let go last are kept for
## a later bake of their size (`FloorBake.POOL_MOST`): 13.3 MB more here (186.6 MB), the limit 176 then.
const RUN_TARGETS_HELD_MOST_MB: float = 192.0
const RUN_PANEL_PICTURES_MOST_MB: float = 7.1
## The crypt map the memory is measured on (shot_laid_pieces.gd's).
const MEMORY_SEED: int = 1
## The frames drawn counted from, in place of the engine's (none headless).
const DRAWN_FROM: int = 1000
## The frames a run's start waits at most for the pieces' looks to be done before the memory is
## counted, and the frames counted after none waits (the last bakes shown, the far ones let go).
const SETTLE_FRAMES_MOST: int = 600
const SETTLE_AFTER_DONE: int = 3

var flow: FlowScript
var tick: TickScript
var input: Node
var registry: Node
var feel: Node
var _light_was: bool = false


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	feel = root.get_node("Feel")


func test_it_counts_targets_screen_reads_fill_and_uploads() -> void:
	# Read before and after with no frame between: what the game draws meanwhile is the same.
	var picture: Vector2 = root.get_visible_rect().size
	var before: Dictionary = GpuCensusScript.report(root.get_tree(), "test before", 1)
	var reading := ColorRect.new()
	var reads := ShaderMaterial.new()
	reads.shader = preload("res://gameplay/feel/warp_lens.gdshader")
	reading.material = reads
	reading.size = picture * 2.0
	reading.position = -picture * 0.5
	own(reading)
	root.add_child(reading)
	var half := ColorRect.new()
	var plain := ShaderMaterial.new()
	plain.shader = preload("res://gameplay/feel/mist.gdshader")
	half.material = plain
	half.size = Vector2(picture.x * 0.5, picture.y)
	own(half)
	root.add_child(half)
	var drawn := SubViewport.new()
	drawn.size = Vector2i(100, 50)
	drawn.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	own(drawn)
	root.add_child(drawn)
	var asked := SubViewport.new()
	asked.size = Vector2i(400, 400)
	asked.render_target_update_mode = SubViewport.UPDATE_ONCE
	own(asked)
	root.add_child(asked)
	var census: Dictionary = GpuCensusScript.report(root.get_tree(), "test", 1)
	var fill_was: Dictionary = before[&"fill_by_shader"]
	var fill_now: Dictionary = census[&"fill_by_shader"]
	check_equal(int(census[&"screen_reads"]) - int(before[&"screen_reads"]), 1, "the rect that reads the screen")
	check(absf(float(fill_now["warp_lens.gdshader"]) - float(fill_was.get("warp_lens.gdshader", 0.0)) - 1.0) < 0.001, "a rect past the picture: one screen, clipped")
	check(absf(float(fill_now["mist.gdshader"]) - float(fill_was.get("mist.gdshader", 0.0)) - 0.5) < 0.001, "and half a screen")
	check_equal(int(census[&"targets"]) - int(before[&"targets"]), 1, "the SubViewport drawn every frame, not the one drawn once")
	var uploads: int = TextureUpload.all_uploads
	var bytes: int = TextureUpload.all_bytes
	TextureUpload.new().hand(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
	check_equal(TextureUpload.all_uploads - uploads, 1, "a picture handed to the GPU is counted")
	check_equal(TextureUpload.all_bytes - bytes, 64, "with its bytes")


func test_a_runs_start_asks_no_more_of_the_gpu() -> void:
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_light_was = feel.call(&"spectacle").get(&"light") != null
	feel.call(&"set_spell_light", true)
	var map: BiomeMap = BiomeMaps.split(registry, [0, 0, 0] as Array[int], [BiomeMaps.FIRST, BiomeMaps.MIDDLE, BiomeMaps.LAST] as Array[StringName], [&"fight", &"start", &"fountain"] as Array[StringName])
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.new(), RoomFight.new()]
	check(flow.start_biome(0, map, fights), "the biome starts")
	for frame in 10:
		tick.run(DT)
		await process_frame
	GpuCensusScript.begin()
	for frame in 30:
		tick.run(DT)
		await process_frame
	_draw_half_targets()
	var census: Dictionary = GpuCensusScript.report(root.get_tree(), "run start", 30)
	var fill: Dictionary = census[&"fill_by_shader"]
	check_equal(int(census[&"screen_reads"]), RUN_SCREEN_READS, "nothing reads the screen: the light multiplies by blending, and no hole's lens is in view")
	check_equal(census[&"target_names"] as PackedStringArray, RUN_TARGET_NAMES, "the window's target, the light's and the mist's alone drawn every frame")
	check(float(census[&"fill"]) <= RUN_FILL_MOST, "the shaded rects fill at most %.1f screens (%.2f: %s)" % [RUN_FILL_MOST, float(census[&"fill"]), str(fill)])
	check(float(fill.get("cover_flat.gdshader", 0.0)) <= RUN_FLAT_FILL_MOST, "the flat cover shades only the cells it draws (%.3f screens)" % float(fill.get("cover_flat.gdshader", 0.0)))
	check(float(census[&"upload_bytes"]) <= RUN_UPLOAD_BYTES_MOST, "at most %d bytes uploaded a frame (%.0f)" % [int(RUN_UPLOAD_BYTES_MOST), float(census[&"upload_bytes"])])
	feel.call(&"set_spell_light", _light_was)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	input.leave(0)
	tick.begin_run()


## What a drawn frame does before it draws (`HalfTargets.follow`, on `RenderingServer.frame_pre_draw`,
## which a headless run never emits: it draws no frame, so no view's target is made): each half-size
## target fitted to its view, drawn or, when it has readers and none is in view, left undrawn. The
## light's has no readers (its apply rect covers every view), the mist's are its rects in the world.
func _draw_half_targets() -> void:
	var spectacle: Object = feel.call(&"spectacle")
	for targets: Object in [spectacle.get(&"light").get(&"targets"), spectacle.get(&"mist_targets")]:
		targets.call(&"follow")


func test_a_runs_start_holds_little_video_memory() -> void:
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	# Headless draws no viewport, but the bakes are laid and held all the same (their sizes are the
	# memory they would hold): baked here as on a machine with a renderer.
	var ground := feel.get_node("Ground") as GroundLayoutScript
	var bake: FloorBakeScript = ground.bake
	var baking_was: bool = bake.enabled
	bake.enabled = true
	# A crypt biome of the game's own (its pieces laid round the wizard, some past the picture's margin).
	var crypt := registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition
	var map: BiomeMap = BiomeGenerator.generate(crypt, registry.call(&"run_content"), registry.call(&"run_shapes", crypt), Sim.seeded(MEMORY_SEED))
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	check(flow.start_biome(0, map, fights), "the biome starts")
	for frame in 40:
		tick.run(DT)
		await process_frame
		# Headless counts no frame drawn: the bakes are shown as a drawn frame would show them.
		bake.step(DRAWN_FROM + frame)
	# The pieces' looks done (`LaidLooks` does a frame's far jobs within a time budget, so a loaded
	# machine is still drawing them at the 40th frame, and a bake not yet shown is not let go): frames
	# with no tick until no job waits, then a few more for the last bakes to show and the far ones to go.
	var settle: int = 0
	var after_done: int = 0
	while settle < SETTLE_FRAMES_MOST and after_done < SETTLE_AFTER_DONE:
		await process_frame
		bake.step(DRAWN_FROM + 40 + settle)
		settle += 1
		after_done = after_done + 1 if (ground.later == null or ground.later.waiting() == 0) and bake.pending_count() == 0 else 0
	check(after_done >= SETTLE_AFTER_DONE, "the pieces' looks are done within %d frames" % SETTLE_FRAMES_MOST)
	var census: Dictionary = GpuCensusScript.report(root.get_tree(), "run start memory", 1)
	var held: Dictionary = census[&"targets_held"]
	check(float(census[&"targets_held_mb"]) <= RUN_TARGETS_HELD_MOST_MB, "the render targets hold at most %.0f MB (%.1f: %s)" % [RUN_TARGETS_HELD_MOST_MB, float(census[&"targets_held_mb"]), str(held)])
	check(float(held.get("View on cached_view", 0.0)) <= RUN_PANEL_PICTURES_MOST_MB, "one seat shown: one panel's picture held (%.2f MB)" % float(held.get("View on cached_view", 0.0)))
	check(float(held.get("FloorBake", 0.0)) > 0.0, "the floors near the picture baked")
	var picture: Rect2 = _picture()
	var far: Rect2 = picture.grow(GroundLayoutScript.RELEASE_MARGIN)
	var held_far: PackedStringArray = PackedStringArray()
	for tiles: Node in root.find_children(String(FloorBakeScript.BAKE), "", true, false):
		var piece: Node = tiles.get_parent()
		if FloorBakeScript.is_baked(piece) and not _box_of(piece).intersects(far):
			held_far.append(String(piece.name))
	check(held_far.is_empty(), "no bake is held for a piece past the release margin of the picture %s (%s)" % [str(picture), ", ".join(held_far)])
	check(ground.let_go() > 0, "the far pieces' bakes let go (%d)" % ground.let_go())
	bake.enabled = baking_was
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	input.leave(0)
	tick.begin_run()


## The world the party camera shows (Feel's picture: one view in this run).
func _picture() -> Rect2:
	var view: Viewport = root.get_viewport()
	return view.get_canvas_transform().affine_inverse() * view.get_visible_rect()


## A baked piece's floor's box in the world: its tiles' (a shown bake's floor has no texture of its own to
## measure).
func _box_of(piece: Node) -> Rect2:
	var box := Rect2()
	for tile: Sprite2D in piece.get_node(NodePath(FloorBakeScript.FLOOR)).get_node(NodePath(FloorBakeScript.SHOWN)).get_children():
		var lies: Rect2 = tile.get_global_transform() * tile.get_rect()
		box = lies if not box.has_area() else box.merge(lies)
	return box
