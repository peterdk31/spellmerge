extends SceneTree
## The hub's idle frame as the floor marks pile up (the owner's report of 2026-12-14: "When standing
## in the hub, with a lot of 'ground' marks, I get reduced performance"): one wizard in the real hub
## casts real spells at the training dummies (the cheat code's cards on its LB staff, held through
## its virtual device, as a player holds it) for CAST seconds before each count of stamps (TARGETS),
## the floor marks topped up to the count by stamps as a cue makes them (`Marks.stamp`, round the
## wizard: a real build marks too slowly or by thousands a cast to meet a count), then stands still
## for SETTLE seconds and measures FRAMES idle frames: the frame, the
## process pass, Feel's step and its spectacle part, the renderer's CPU, the draw calls and
## primitives, the marks' renders, fill, tiles in view and render targets (every tile's sprite, the
## layer's tiles: gameplay/feel/marks.gd) and the GPU census (bench/gpu_census.gd: render targets,
## fill, video memory). Each count is measured again with the marks' layer hidden, and with the whole
## spectacle off (the developer's view's `spectacle`, the F3 overlay's 6), so what the marks and the
## spectacle cost is read beside it. Prints `BENCH: hub marks` lines and a table, then `HUB MARKS
## OK`, or `HUB MARKS FAILED` when the hub did not start, the stamps never came or an idle frame
## rendered the marks' layer. Not a unit test; it needs a window (a GPU, or `xvfb-run`).
##
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility --script res://tests/benchmark/hub_marks.gd
## ... -- --targets=0,200,1000,5000   the stamp counts measured at (TARGETS)
## ... -- --cards=fire,nova,bolt         the staff's cards (CARDS: card ids, as the builder sends them)
## ... -- --frames=240                idle frames measured a row (FRAMES)

const GpuCensusScript := preload("res://bench/gpu_census.gd")
const BotScript := preload("res://bench/bots/bot.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")

const PLAYER: int = 0
## The staff on LB (a hub wizard holds RB and RT) and its button, the premade staff the cheat code
## puts there (its cards replaced by CARDS), and where the wizard stands (among the dummies).
const STAFF: int = 2
const STAFF_ACTION: StringName = &"staff_3"
const STAFF_ITEM: StringName = &"frostfire_cascade"
const STAND_AT: Vector2 = Vector2(416.0, 544.0)
const TARGETS: PackedInt32Array = [0, 200, 1000, 5000]
## A fire nova bolt: a few dozen marks a cast, so the counts are met closely.
const CARDS: Array[StringName] = [&"fire", &"nova", &"bolt"]
const FRAMES: int = 180
## Game seconds cast before each count, and stood still before the measuring (every shot, mote and
## flash of the casts gone).
const CAST: float = 6.0
const SETTLE: float = 5.0
## The box round STAND_AT the top-up stamps fall in (px), and their radii.
const SPREAD: Vector2 = Vector2(480.0, 300.0)
const RADII: Vector2 = Vector2(4.0, 24.0)

var _events: EventBus = null
var _feel: Node = null
var _input: Node = null
var _projectiles: Node = null
var _marks: Object = null
var _rows: Array[Dictionary] = []


func _initialize() -> void:
	await process_frame
	var failed: String = await _run()
	if failed != "":
		print("HUB MARKS FAILED: %s" % failed)
		quit(1)
		return
	_table()
	print("HUB MARKS OK")
	quit(0)


func _run() -> String:
	_events = EventBus.of(root)
	_feel = root.get_node_or_null("Feel")
	_input = root.get_node_or_null("PlayerInput")
	_projectiles = root.get_node_or_null("Projectiles")
	var flow: Node = root.get_node_or_null("Flow")
	if _events == null or _feel == null or _input == null or flow == null:
		return "the Events, Feel, PlayerInput and Flow autoloads must exist"
	_input.call("add_virtual_device", PLAYER)
	_events.emit_signal("hub_requested", PLAYER)
	for i in 900:
		await process_frame
		if flow.get("mode") == FlowScript.MODE_HUB and flow.call("get_wizard", PLAYER) != null:
			break
	await _seconds(1.0)
	var wizard := flow.call("get_wizard", PLAYER) as Actor
	if wizard == null:
		return "the hub did not start"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var targets: PackedInt32Array = TARGETS
	var cards: Array[StringName] = CARDS
	var frames: int = FRAMES
	for arg in args:
		if arg.begins_with("--targets="):
			targets = PackedInt32Array(Array(arg.trim_prefix("--targets=").split(",", false)).map(func(word: String) -> int: return word.to_int()))
		elif arg.begins_with("--cards="):
			cards.assign(Array(arg.trim_prefix("--cards=").split(",", false)).map(func(word: String) -> StringName: return StringName(word)))
		elif arg.begins_with("--frames="):
			frames = maxi(arg.trim_prefix("--frames=").to_int(), 10)
	# The cheat code's staffs, the premade one onto LB, then its cards (as the hub storm, hub_storm_runner.gd).
	_events.emit_signal("all_cards_requested", PLAYER)
	await _seconds(0.1)
	var item := root.get_node("Registry").call("get_resource", &"items", STAFF_ITEM) as StaffItem
	var bagged: int = BotScript.HubScript.bagged_premade(wizard, item)
	if bagged == Inventory.NO_STAFF:
		return "the cheat code gave no %s" % STAFF_ITEM
	_events.emit_signal("staff_hand_requested", PLAYER, bagged, STAFF, wizard.key())
	await _seconds(0.1)
	var number: int = PlayerController.loadout_of(wizard).hands()[STAFF]
	_events.emit_signal("staff_cards_requested", PLAYER, number, cards, wizard.key(), PackedInt32Array())
	await _seconds(0.1)
	Actor.set_place_of(wizard, STAND_AT)
	_marks = (_feel.call(&"spectacle") as Object).get(&"marks")
	if _marks == null:
		return "the floor marks are off"
	print("BENCH: hub marks: %s, cards %s, %d idle frames a row, %s" % [RenderingServer.get_current_rendering_method(), ", ".join(PackedStringArray(cards)), frames, OS.get_name()])
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var kinds: int = (_marks.call(&"kinds") as Array).size()
	var cast_stamps: int = 0
	for target in targets:
		if target > 0:
			var before: int = int(_marks.get(&"stamped"))
			_input.call("send_virtual", PLAYER, STAFF_ACTION, 1.0)
			for i in ceili(CAST * Engine.physics_ticks_per_second):
				await physics_frame
				Actor.set_place_of(wizard, STAND_AT)
			_input.call("send_virtual", PLAYER, STAFF_ACTION, 0.0)
			cast_stamps += int(_marks.get(&"stamped")) - before
		while int(_marks.get(&"stamped")) < target:
			for i in mini(target - int(_marks.get(&"stamped")), 256):
				var at: Vector2 = STAND_AT + Vector2(rng.randf_range(-SPREAD.x, SPREAD.x), rng.randf_range(-SPREAD.y, SPREAD.y))
				_marks.call(&"stamp", rng.randi_range(0, kinds - 1), at, rng.randf_range(RADII.x, RADII.y), rng.randf() * TAU, 1, Color(0.9, 0.4, 0.2))
			await process_frame
		await _seconds(SETTLE)
		var stamped: int = int(_marks.get(&"stamped"))
		var view: DevView = DevView.main()
		view.all_on()
		var row: Dictionary = await _measure("%d stamps" % stamped, frames, true)
		row["stamped"] = stamped
		row["cast_stamps"] = cast_stamps
		if int(row["renders"]) > 0:
			return "an idle frame rendered the marks' layer (%d renders over %d frames at %d stamps)" % [int(row["renders"]), frames, stamped]
		_marks.call(&"set_layer_shown", 0, false)
		row["hidden"] = await _measure("%d stamps, marks hidden" % stamped, frames, false)
		_marks.call(&"set_layer_shown", 0, true)
		view.set_on(&"spectacle", false)
		row["off"] = await _measure("%d stamps, spectacle off" % stamped, frames, false)
		view.all_on()
		_rows.append(row)
	return ""


## `frames` idle frames measured, printed under `label` (with the GPU census when `census`).
func _measure(label: String, frames: int, census: bool) -> Dictionary:
	await _seconds(0.25)
	_feel.call(&"profile_parts", Time.get_ticks_usec)
	GpuCensusScript.begin()
	var renders: int = int(_marks.get(&"renders"))
	var process_ms: float = 0.0
	var render_ms: float = 0.0
	var calls: float = 0.0
	var primitives: float = 0.0
	var started: int = Time.get_ticks_usec()
	for i in frames:
		await process_frame
		process_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		render_ms += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var frame_ms: float = float(Time.get_ticks_usec() - started) / 1000.0 / frames
	var profile: PackedInt64Array = _feel.get(&"step_profile")
	var names: PackedStringArray = _feel.get(&"PROFILE_PARTS")
	var feel_usec: int = 0
	var spectacle_usec: int = 0
	for i in profile.size():
		feel_usec += profile[i]
		if names[i] == "spectacle":
			spectacle_usec = profile[i]
	_feel.set(&"step_profile", PackedInt64Array())
	# Every tile's sprite on screen (one layer before the tiles: its `sprite()` alone).
	var sprites: Array = _marks.call(&"tile_sprites") if _marks.has_method(&"tile_sprites") else [_marks.call(&"sprite")]
	var marks_fill: float = 0.0
	var marks_in_view: int = 0
	var picture: Rect2 = root.get_visible_rect()
	for sprite: Sprite2D in sprites:
		if sprite != null and sprite.is_visible_in_tree():
			var area: float = (sprite.get_global_transform_with_canvas() * sprite.get_rect()).intersection(picture).get_area()
			marks_fill += area / picture.get_area()
			marks_in_view += 1 if area > 0.0 else 0
	var row: Dictionary = {"frame": frame_ms, "process": process_ms / frames, "feel": feel_usec / 1000.0 / frames,
		"spectacle": spectacle_usec / 1000.0 / frames, "render": render_ms / frames, "calls": calls / frames,
		"primitives": primitives / frames, "renders": int(_marks.get(&"renders")) - renders, "marks_fill": marks_fill,
		"marks_mb": int(_marks.call(&"texture_bytes")) / 1048576.0, "marks_sprites": marks_in_view,
		"marks_targets": (_marks.call(&"tile_viewports") as Array).size() if _marks.has_method(&"tile_viewports") else (1 if _marks.call(&"viewport") != null else 0)}
	print("BENCH: hub marks %s: frame %.2f ms, process %.2f, feel %.2f (spectacle %.2f), render cpu %.2f, %.1f draw calls, %.0f primitives, marks: %d renders, fill %.2f screens, %d sprites in view, %d targets, %.1f MB" % [
		label, row["frame"], row["process"], row["feel"], row["spectacle"], row["render"], row["calls"], row["primitives"], row["renders"], marks_fill, marks_in_view, row["marks_targets"], row["marks_mb"]])
	if census:
		var counts: Dictionary = GpuCensusScript.report(self, label, frames)
		row["fill"] = float(counts.get("fill", 0.0))
		row["video_mb"] = float(counts.get("video_mb", 0.0))
		row["targets"] = int(counts.get("targets", 0))
	return row


func _table() -> void:
	print("BENCH: hub marks table: | stamps (cast) | frame ms | marks hidden | spectacle off | process ms | Feel ms (spectacle) | render CPU ms | draw calls | primitives | marks renders | marks fill (screens) | marks sprites in view | marks targets | marks MB | video MB |")
	for row in _rows:
		print("BENCH: hub marks table: | %d (%d) | %.2f | %.2f | %.2f | %.2f | %.2f (%.2f) | %.2f | %.1f | %.0f | %d | %.2f | %d | %d | %.1f | %.1f |" % [row["stamped"], row["cast_stamps"], row["frame"], row["hidden"]["frame"], row["off"]["frame"],
			row["process"], row["feel"], row["spectacle"], row["render"], row["calls"], row["primitives"], row["renders"], row["marks_fill"],
			row["marks_sprites"], row["marks_targets"], row["marks_mb"], row.get("video_mb", 0.0)])


func _seconds(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await physics_frame
