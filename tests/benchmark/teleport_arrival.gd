extends SceneTree
## Map teleports far across a world on the real game (the owner, 2026-12-13: "Short fade"; Flow's
## `MoveFade`): for each seed, the world of tests/support/world_walk.gd begun (no fights), its first
## SETTLE frames played, then seat 0's wizard teleported from the map to TELEPORTS far rooms of the
## start biome in turn (each marked cleared first), each frame timed by the wall clock (the tick, the
## laying at its boundary and the views' frame) with the seat's view's darkness as drawn (Feel's `ViewFades`).
## Says, over every teleport from its pick until AFTER frames past its view's clearing, the frames over
## the budget (1/60 s) in the dark (the view drawn fully dark: what the fade hides) and outside it, the
## longest of each, and the frames whose layings (the Tick's `close.layings`) took more than LAYING_MS
## outside the dark. Run it under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 godot --headless --path . \
##         --script res://tests/benchmark/teleport_arrival.gd -- --seeds=0-2
##
## `--each-over` also names every frame over the budget outside the dark, with its laying.

const WorldWalk := preload("res://tests/support/world_walk.gd")
const BUDGET_MS: float = 1000.0 / 60.0
const SETTLE: int = 90
const TELEPORTS: int = 4
const AFTER: int = 60
## Frames a teleport is followed at most (it gives up past this).
const MOST: int = 400
const LAYING_MS: float = 2.0


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var span: PackedStringArray = _arg("seeds", "0-2").split("-")
	var each_over: bool = (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--each-over")
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var flow: Node = root.get_node("Flow")
	var tick: Node = root.get_node("Tick")
	var events: EventBus = EventBus.of(root)
	var all_dark_over: int = 0
	var all_light_over: int = 0
	var all_light_most: float = 0.0
	var all_dark_most: float = 0.0
	var all_layings_over: int = 0
	var all_went: int = 0
	for seed_value in range(int(span[0]), int(span[span.size() - 1]) + 1):
		var walk := WorldWalk.new(root)
		if not walk.begin(seed_value):
			print("seed %d: no world" % seed_value)
			continue
		for _i in SETTLE:
			tick.call(&"run", WorldWalk.DT)
			await process_frame
		tick.call(&"profile_steps", Time.get_ticks_usec)
		var feel: Node = root.get_node("Feel")
		feel.call(&"profile_parts", Time.get_ticks_usec)
		var feel_names: PackedStringArray = feel.get(&"PROFILE_PARTS")
		var step_names: PackedStringArray = tick.call(&"step_names")
		var lay_at: int = (tick.call(&"step_names") as PackedStringArray).find("close.layings")
		var biome: BiomeWorld = flow.get(&"biome")
		var life: RoomLife = flow.get(&"life")
		var fades: MoveFade = flow.get(&"fades")
		var teleports: MapTeleport = flow.get(&"teleports")
		var targets: PackedInt32Array = _far_rooms(walk.map, biome, (flow.call(&"get_wizard", 0) as Actor).local_place())
		var dark_over: int = 0
		var light_over: int = 0
		var dark_most: float = 0.0
		var light_most: float = 0.0
		var layings_over: int = 0
		var went: int = 0
		for room: int in targets:
			life.set_flag(room, RoomLife.ENTERED, true)
			life.set_flag(room, RoomLife.CLEARED, true)
			events.map_teleport_requested.emit(0, room)
			var cleared_for: int = -1
			var was: PackedInt64Array = (tick.get(&"step_profile") as PackedInt64Array).duplicate()
			var feel_was: PackedInt64Array = (feel.get(&"step_profile") as PackedInt64Array).duplicate()
			for frame in MOST:
				var started: int = Time.get_ticks_usec()
				tick.call(&"run", WorldWalk.DT)
				await process_frame
				var ms: float = float(Time.get_ticks_usec() - started) / 1000.0
				var now: PackedInt64Array = tick.get(&"step_profile")
				var lay_ms: float = float(now[lay_at] - was[lay_at]) / 1000.0 if lay_at >= 0 and now.size() == was.size() else 0.0
				# Where the frame's time went: the ticks' steps and Feel's parts over 1 ms.
				var parts := PackedStringArray()
				for step in mini(now.size(), was.size()):
					if float(now[step] - was[step]) >= 1000.0:
						parts.append("%s %.1f" % [step_names[step] if step < step_names.size() else str(step), float(now[step] - was[step]) / 1000.0])
				var feel_now: PackedInt64Array = feel.get(&"step_profile")
				for part in mini(feel_now.size(), feel_was.size()):
					if float(feel_now[part] - feel_was[part]) >= 1000.0:
						parts.append("%s %.1f" % [feel_names[part], float(feel_now[part] - feel_was[part]) / 1000.0])
				feel_was = feel_now.duplicate()
				was = now.duplicate()
				# Dark as drawn: the view's darkness (Feel's `ViewFades`, which holds dark for the arrival's looks).
				var drawn: float = (feel.call(&"view_fades") as Object).get(&"darkness")[0]
				var dark: bool = drawn >= 1.0
				if each_over and frame < 16:
					print("  frame %d %.1f ms drawn %.2f told %d waiting %d room %d: %s" % [frame, ms, drawn, fades.darkness[0], teleports.waiting[0], (flow.call(&"get_wizard", 0) as Actor).room, ", ".join(parts)])
				if dark:
					dark_most = maxf(dark_most, ms)
					if ms > BUDGET_MS:
						dark_over += 1
				else:
					light_most = maxf(light_most, ms)
					if ms > BUDGET_MS:
						light_over += 1
						if each_over:
							print("seed %d: room %d frame %d: %.1f ms outside the dark (drawn %.2f, told %d, layings %.1f): %s" % [seed_value, room, frame, ms, drawn, fades.darkness[0], lay_ms, ", ".join(parts)])
					if lay_ms > LAYING_MS:
						layings_over += 1
				if teleports.waiting[0] == MapTeleport.NONE and (flow.call(&"get_wizard", 0) as Actor).room == room and cleared_for < 0 and fades.darkness[0] == 0 and drawn <= 0.0:
					cleared_for = 0
					went += 1
				if cleared_for >= 0:
					cleared_for += 1
					if cleared_for > AFTER:
						break
		print("seed %d: %d of %d teleports made; in the dark %d frames over budget (longest %.1f ms); outside it %d over budget (longest %.1f ms), %d frames' layings over %.0f ms" % [seed_value, went, targets.size(), dark_over, dark_most, light_over, light_most, layings_over, LAYING_MS])
		all_dark_over += dark_over
		all_light_over += light_over
		all_dark_most = maxf(all_dark_most, dark_most)
		all_light_most = maxf(all_light_most, light_most)
		all_layings_over += layings_over
		all_went += went
		flow.call(&"stop_run")
	print("ALL: %d teleports; in the dark %d frames over budget (longest %.1f ms); outside it %d over budget (longest %.1f ms), %d frames' layings over %.0f ms" % [all_went, all_dark_over, all_dark_most, all_light_over, all_light_most, all_layings_over, LAYING_MS])
	quit()


## Up to TELEPORTS rooms of the start biome, each the farthest from the last (the first from `from`),
## none twice: every teleport lands where little is laid.
static func _far_rooms(map: BiomeMap, biome: BiomeWorld, from: Vector2) -> PackedInt32Array:
	var picked := PackedInt32Array()
	var at: Vector2 = from
	for _i in TELEPORTS:
		var best: int = -1
		var best_far: float = -1.0
		for room in range(map.first_room(0), map.first_room(1)):
			if picked.has(room) or map.pocket_of(room) >= 0:
				continue
			var far: float = biome.room_rect(room).get_center().distance_squared_to(at)
			if far > best_far:
				best_far = far
				best = room
		if best < 0:
			break
		picked.append(best)
		at = biome.room_rect(best).get_center()
	return picked


func _arg(named: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % named):
			return arg.get_slice("=", 1)
	return fallback
