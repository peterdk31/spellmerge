extends SceneTree
## One player standing still in the start room of a world of N places: tick, frame, nodes, bodies, memory.
const WorldWalk := preload("res://tests/support/world_walk.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const Census := preload("res://bench/gpu_census.gd")
class Edge:
	extends Node
	static var at: int = 0
	static var spent := PackedFloat32Array()
	var last: bool = false
	func _process(_delta: float) -> void:
		if last: spent.append((Time.get_ticks_usec() - at) / 1000.0)
		else: at = Time.get_ticks_usec()
func _initialize() -> void:
	_go.call_deferred()
func _arg(named: String, otherwise: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % named): return arg.get_slice("=", 1)
	return otherwise
func _put(walk: WorldWalk, seat: int, room: int) -> void:
	var biome: BiomeWorld = walk.flow.get(&"biome")
	var middle: Vector2 = biome.room_rect(room).get_center()
	var laying: Object = walk.flow.get(&"laying")
	if laying != null and laying.call(&"want_near", PackedVector2Array([middle])):
		walk.flow.call(&"_lay_pieces")
	var grid: RoomGrid = (walk.flow.get(&"projectiles") as Object).call(&"grid")
	var wizard := walk.flow.call(&"get_wizard", seat) as Actor
	wizard.set_place(grid.nearest_ground(middle + Vector2(0, 90), 8.0))
	wizard.placed()
	wizard.find_room()
func _median(of: PackedFloat32Array) -> float:
	of.sort()
	return of[of.size() / 2]
func _go() -> void:
	var n: int = _arg("n", "3").to_int()
	var at: int = _arg("seed", "0").to_int()
	var tick: Node = root.get_node("Tick")
	var mem0: int = OS.get_static_memory_usage()
	for seat in 4:
		root.get_node("PlayerInput").call(&"add_virtual_device", seat)
	var walk := WorldWalk.new(root)
	if not walk.begin(at, n):
		print("ZS no world"); quit(); return
	for last: bool in [false, true]:
		var edge := Edge.new()
		edge.last = last
		edge.process_priority = 1000000 if last else -1000000
		root.add_child(edge)
	var biome: BiomeWorld = walk.flow.get(&"biome")
	var spots: Array = [["start", 0]]
	for of_biome in n:
		spots.append(["boss%d" % of_biome, walk.boss_room(of_biome)])
	var brief: bool = OS.get_cmdline_user_args().has("--brief")
	var actors := root.get_node("Actors") as ActorsScript
	for spot: Array in [["apart", 0]]:
		var room: int = 0
		var grid: RoomGrid = (walk.flow.get(&"projectiles") as Object).call(&"grid")
		tick.call(&"settle")
		var where := PackedInt32Array()
		for seat in 4:
			var to: int = walk.boss_room(seat) if seat < n else 0
			where.append(to)
			var wizard := walk.flow.call(&"get_wizard", seat) as Actor
			if wizard == null:
				print("ZS no wizard ", seat)
				continue
			if to != 0:
				_put(walk, seat, to)
		for i in (90 if brief else 240):
			await process_frame
		tick.call(&"settle")
		var ids := PackedInt32Array()
		var props: int = 0
		var laid: int = 0
		var area: Rect2 = biome.room_rect(room).grow(700.0)
		for piece in walk.map.rooms():
			if biome.room_rect(piece).intersects(area): laid += 1
		tick.set_physics_process(false)
		tick.call(&"profile_steps", Time.get_ticks_usec)
		var ticks := PackedFloat32Array()
		for i in (10 if brief else 300):
			var began: int = Time.get_ticks_usec()
			tick.call(&"run", WorldWalk.DT)
			tick.call(&"settle")
			ticks.append((Time.get_ticks_usec() - began) / 1000.0)
		var names: PackedStringArray = tick.call(&"step_names")
		var flow_ms: float = (tick.get(&"step_profile") as PackedInt64Array)[names.find("Flow.Flow")] / (10000.0 if brief else 300000.0)
		tick.call(&"stop_profile")
		tick.set_physics_process(true)
		for i in (3 if brief else 60):
			await process_frame
		Edge.spent.clear()
		for i in (3 if brief else 120):
			await process_frame
		var frames: PackedFloat32Array = Edge.spent.duplicate()
		var at_rooms := PackedInt32Array()
		for seat in 4:
			var body := walk.flow.call(&"get_wizard", seat) as Actor
			at_rooms.append(body.room if body != null else -9)
		print("ZS where asked ", where, " stand ", at_rooms)
		print("ZS n %d seed %d %s style %s rooms %d near %d nodes %d play %d MB %.0f tex %.0f video %.0f draws %d tick %.2f flow %.2f frame %.2f" % [n, at, spot[0], walk.world.style if walk.world.style != &"" else &"one", walk.map.rooms(), laid, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), actors.open_ids(ids), OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _median(ticks), flow_ms, _median(frames)])
	quit()
