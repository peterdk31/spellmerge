extends "res://tests/support/screenshot.gd"
## What the zap card costs a frame (the owner, 2026-11-28; zap_cost.gd is its tick alone): four
## seats cast a fan of four bolts with zap at their fastest rate into a crowd that sways to and fro,
## against the same fan without zap, on the real autoloads (the Tick, the projectile manager, the
## spell runtime and Feel, which draws a zap's lightning, plays its cue and its sound). For each it
## prints `BENCH: zap frames <build>`: the zaps and sparks a frame, the tick's milliseconds (all its
## steps, and the spells' alone, which play the zaps' cues: `Tick.profile_steps`), Feel's milliseconds a frame (its whole
## step, and its flashes and beams part: `Feel.profile_parts`), the draw calls a frame, the GPU's
## milliseconds, and the objects and nodes made while measured (zap should make none). Not run in
## the build: it needs a display (a virtual one, llvmpipe, stands in, slower).
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --fixed-fps 60 --rendering-method gl_compatibility \
##     --script res://tests/benchmark/zap_frames.gd          the web's renderer (mobile: the desktop's)
##
## `-- --shots=<dir>` also saves a picture every SHOT_EVERY measured frames there (ten a build), to
## compare two runs pixel by pixel (with `--fixed-fps 60` they play the same frames).

const ActorSeats := preload("res://tests/support/actor_seats.gd")
const STAFF: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")
const PLAYERS: int = 4
const CROWD: int = 100
const CROWD_CENTER: Vector2 = Vector2(430.0, 180.0)
const WARM: int = 60
const FRAMES: int = 300
## With `--shots=<dir>`, a picture every this many measured frames.
const SHOT_EVERY: int = 30
const BUILDS: Dictionary = {
	"+3 bolt": [&"plus_three", &"bolt"],
	"+3 zap bolt": [&"plus_three", &"zap", &"bolt"],
}

var _zaps: int = 0


func take() -> void:
	if not need(["Spells", "Projectiles", "Feel", "Tick", "Events"]):
		return
	draw_between = true
	_set_drawing(true)
	var spells: Node = root.get_node("Spells")
	var feel: Node = root.get_node("Feel")
	var projectiles: Node = root.get_node("Projectiles")
	var tick: Node = root.get_node("Tick")
	projectiles.call("set_bounds", Rect2(Vector2.ZERO, SCREEN))
	root.get_node("Events").connect(&"carrier_shown", _on_shown)
	var shots_dir: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	var actors: ActorSeats.ActorsScript = ActorSeats.autoload()
	var wizards: PackedInt32Array = ActorSeats.seat_wizards(actors, PLAYERS)
	var camera := Camera2D.new()
	camera.zoom = Vector2(2.0, 2.0)
	camera.position = SCREEN * 0.5
	root.add_child(camera)
	camera.make_current()
	var crowd: Array[Node2D] = []
	for i in CROWD:
		var node := Node2D.new()
		root.add_child(node)
		Actor.set_place_of(node, _crowd_at(i, 0))
		projectiles.call("add_target", node, 6.0, 1)
		crowd.append(node)
	var viewport: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	feel.call(&"profile_parts", Time.get_ticks_usec)
	tick.call(&"profile_steps", Time.get_ticks_usec)
	var names: PackedStringArray = tick.call(&"step_names")
	for build: String in BUILDS:
		spells.call("clear")
		projectiles.call("clear")
		var cards: Array[StringName] = []
		cards.assign(BUILDS[build])
		for seat in PLAYERS:
			spells.call("install_staff", wizards[seat], 0, spells.call("compile_staff", cards, STAFF))
		var feel_usec: int = 0
		var flashes_usec: int = 0
		var part_usec: PackedInt64Array = PackedInt64Array()
		var tick_usec: int = 0
		var spells_usec: int = 0
		var calls: int = 0
		var gpu: float = 0.0
		var zaps_at: int = 0
		var objects_at: int = 0
		var nodes_at: int = 0
		for frame in WARM + FRAMES:
			for i in crowd.size():
				Actor.set_place_of(crowd[i], _crowd_at(i, frame))
			for seat in PLAYERS:
				var origin: Vector2 = Vector2(120.0, 90.0 + 60.0 * seat)
				var way: Vector2 = origin.direction_to(CROWD_CENTER + Vector2(0.0, 30.0 * (seat - 1.5)))
				projectiles.call("set_anchor", wizards[seat], origin)
				spells.call("set_aim", wizards[seat], origin, way)
				spells.call("cast_staff", wizards[seat], 0, origin, way, 1.0e9)
			var profile: PackedInt64Array = feel.get(&"step_profile")
			profile.fill(0)
			feel.set(&"step_profile", profile)
			var steps: PackedInt64Array = tick.get(&"step_profile")
			steps.fill(0)
			tick.set(&"step_profile", steps)
			if frame == WARM:
				zaps_at = _zaps
				objects_at = int(Performance.get_monitor(Performance.OBJECT_COUNT))
				nodes_at = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			await RenderingServer.frame_post_draw
			if frame < WARM:
				continue
			if shots_dir != "" and (frame - WARM) % SHOT_EVERY == SHOT_EVERY - 1:
				DirAccess.make_dir_recursive_absolute(shots_dir)
				root.get_texture().get_image().save_png(shots_dir.path_join("zap_frames_%s_%03d.png" % [build.replace(" ", "_").replace("+", "plus"), frame - WARM]))
			var parts: PackedInt64Array = feel.get(&"step_profile")
			for part: int in parts:
				feel_usec += part
			flashes_usec += parts[1]
			part_usec.resize(parts.size())
			for n in parts.size():
				part_usec[n] += parts[n]
			steps = tick.get(&"step_profile")
			for n in mini(steps.size(), names.size()):
				tick_usec += steps[n]
				if names[n].begins_with("Spells"):
					spells_usec += steps[n]
			calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		print("BENCH: zap frames %s: zaps and sparks %.2f a frame, tick %.3f ms (the spells' step %.3f ms), feel %.3f ms (its beams, flashes and markers %.3f ms), draw calls %.1f, gpu %.3f ms; objects made %d, nodes made %d" % [
			build, float(_zaps - zaps_at) / FRAMES, tick_usec / 1000.0 / FRAMES, spells_usec / 1000.0 / FRAMES, feel_usec / 1000.0 / FRAMES, flashes_usec / 1000.0 / FRAMES,
			float(calls) / FRAMES, gpu / FRAMES, int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects_at,
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - nodes_at])
		var by_part: PackedStringArray = PackedStringArray()
		var part_names: PackedStringArray = feel.get(&"PROFILE_PARTS")
		for n in part_usec.size():
			by_part.append("%s %.3f" % [part_names[n] if n < part_names.size() else str(n), part_usec[n] / 1000.0 / FRAMES])
		print("BENCH: zap frames %s: feel by part (ms): %s" % [build, ", ".join(by_part)])


func _on_shown(_caster: int, card: StringName, _origin: Vector2, _direction: Vector2, _length: float, _tint: Color, _look: int) -> void:
	if card == &"zap":
		_zaps += 1


## Body `i` of the crowd at frame `n`: a grid that sways up and down (zap_cost.gd's).
func _crowd_at(i: int, n: int) -> Vector2:
	var sway: float = sin(float(n) * 0.02 + float(i % 10) * 0.6) * 30.0
	return CROWD_CENTER + Vector2(float(i % 10) - 4.5, float(i / 10) - 4.5) * 16.0 + Vector2(0.0, sway)
