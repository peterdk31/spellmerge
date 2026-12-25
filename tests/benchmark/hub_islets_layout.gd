extends SceneTree
## The hub's layout with its islets (meta progression MP7, gameplay/flow/hub_islets.gd): the real hub
## landed ROUNDS times with no islet and ROUNDS times with every islet up, four seats; times each landing
## (`hub_requested` to the hub standing: the room laid, its islets' grounds laid and the grid with them),
## the grid laid again alone (`_set_walls`, as a raising's end lays it), a raising's tick (`_step_islets`)
## and the hub's static memory after each landing, and prints them. Not a unit test.
##
## flock -w 1200 /tmp/spellmerge-bench.lock godot --headless --path . --script res://tests/benchmark/hub_islets_layout.gd

const FlowScript := preload("res://gameplay/flow/flow.gd")

const ROUNDS: int = 8
const TICKS: int = 300


func _initialize() -> void:
	await process_frame
	var input: Node = root.get_node("PlayerInput")
	var flow := root.get_node("Flow") as FlowScript
	var frames: Node = root.get_node("Frames")
	for seat in 4:
		input.call("add_virtual_device", seat)
	var every := RunMeta.new()
	for data: IsletBase in HubIslets.islets_of(root.get_node("Registry")):
		every.add(RunMeta.ISLETS, data.id)
	var lines: PackedStringArray = PackedStringArray()
	for case: Array in [["no islet", RunMeta.new()], ["every islet up", every]]:
		var land := PackedInt64Array()
		var walls := PackedInt64Array()
		var step := PackedInt64Array()
		var memory: float = 0.0
		for round_at in ROUNDS:
			frames.call(&"hold_meta", case[1])
			flow.stop_run()
			await process_frame
			var started: int = Time.get_ticks_usec()
			EventBus.of(root).emit_signal("hub_requested", 0)
			for wait in 240:
				if flow.mode == FlowScript.MODE_HUB and flow.get_wizard(0) != null:
					break
				await process_frame
			land.append(Time.get_ticks_usec() - started)
			if flow.mode != FlowScript.MODE_HUB or flow.get_wizard(0) == null:
				print("ISLETS LAYOUT FAILED: the hub did not stand")
				quit(1)
				return
			await process_frame
			memory = maxf(memory, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
			started = Time.get_ticks_usec()
			flow.call(&"_set_walls", flow.world)
			walls.append(Time.get_ticks_usec() - started)
			for i in TICKS / ROUNDS:
				started = Time.get_ticks_usec()
				flow.call(&"_step_islets")
				step.append(Time.get_ticks_usec() - started)
		lines.append("BENCH: hub with %s: landing mean %.1f ms, max %.1f ms; grid laid again mean %.1f ms; islets' tick mean %.1f us; static memory %.1f MB (%d islets laid)" % [case[0], _mean(land) / 1000.0, float(_max(land)) / 1000.0, _mean(walls) / 1000.0, _mean(step), memory, _laid(flow)])
	flow.stop_run()
	frames.call(&"hold_meta", null)
	for line in lines:
		print(line)
	print("ISLETS LAYOUT OK")
	quit(0)


func _laid(flow: FlowScript) -> int:
	var layout: Node = flow.get(&"_layout") as Node
	var holder: Node = layout.get_node_or_null(NodePath(HubIslets.HOLDER)) if layout != null else null
	return holder.get_child_count() if holder != null else 0


func _mean(values: PackedInt64Array) -> float:
	var sum: float = 0.0
	for value in values:
		sum += float(value)
	return sum / maxf(1.0, float(values.size()))


func _max(values: PackedInt64Array) -> int:
	var most: int = 0
	for value in values:
		most = maxi(most, value)
	return most
