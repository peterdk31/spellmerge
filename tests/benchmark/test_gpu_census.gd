extends "res://tests/support/suite.gd"
## The GPU census (bench/gpu_census.gd; the owner's report of 2026-12-13, 25-30 fps in a run on the
## web): it counts what a frame asks of the GPU (render targets drawn, screen reads, the fill of shaded
## rects, the pictures uploaded), and a run's start stays within what it asked when it was measured, so
## a new full-screen pass, a second screen read, a room-sized layer shaded where it draws nothing or a
## texture uploaded every frame shows here. Headless runs draw nothing: these are the nodes' counts.

const GpuCensusScript := preload("res://bench/gpu_census.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
## A run's start with one wizard, as measured on 2026-12-13 (cover_flat cut to the cells it draws): one
## screen read (the light's apply pass), the window's target alone drawn every frame, the shaded rects
## at most this many screens (the light, the mist, the floors), the flat cover none, and at most this
## many bytes uploaded a frame.
const RUN_SCREEN_READS: int = 1
const RUN_TARGETS: int = 1
const RUN_FILL_MOST: float = 3.5
const RUN_FLAT_FILL_MOST: float = 0.01
const RUN_UPLOAD_BYTES_MOST: float = 256.0 * 1024.0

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
	reads.shader = preload("res://gameplay/feel/light_apply.gdshader")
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
	check(absf(float(fill_now["light_apply.gdshader"]) - float(fill_was.get("light_apply.gdshader", 0.0)) - 1.0) < 0.001, "a rect past the picture: one screen, clipped")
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
	var census: Dictionary = GpuCensusScript.report(root.get_tree(), "run start", 30)
	var fill: Dictionary = census[&"fill_by_shader"]
	check_equal(int(census[&"screen_reads"]), RUN_SCREEN_READS, "the light's apply pass alone reads the screen")
	check_equal(int(census[&"targets"]), RUN_TARGETS, "the window's target alone drawn every frame")
	check(float(census[&"fill"]) <= RUN_FILL_MOST, "the shaded rects fill at most %.1f screens (%.2f: %s)" % [RUN_FILL_MOST, float(census[&"fill"]), str(fill)])
	check(float(fill.get("cover_flat.gdshader", 0.0)) <= RUN_FLAT_FILL_MOST, "the flat cover shades only the cells it draws (%.3f screens)" % float(fill.get("cover_flat.gdshader", 0.0)))
	check(float(census[&"upload_bytes"]) <= RUN_UPLOAD_BYTES_MOST, "at most %d bytes uploaded a frame (%.0f)" % [int(RUN_UPLOAD_BYTES_MOST), float(census[&"upload_bytes"])])
	feel.call(&"set_spell_light", _light_was)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	input.leave(0)
	tick.begin_run()
