extends SceneTree
## What the light by place costs (gameplay/feel/room_lights.gd): two worlds of two biomes, one wizard in
## the start room and nothing to fight. The crypt's (lit alike, no map) and the Vaults with the made-up
## moor (tests/support/borrowing_biome.gd, a map): each drawn frame's median time, the moor's with its map
## read and with it switched off by turns of TURN frames, so both see the same picture and machine; and the
## time to lay a world's lights, by its rooms and cells. Not a unit test. It needs a window (or `xvfb-run`,
## where llvmpipe draws), once for each renderer, under the shared lock:
##
##     flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 xvfb-run -a -s "-screen 0 1280x720x24" \
##         godot --path . --rendering-method gl_compatibility --script res://tests/benchmark/room_lights_cost.gd

const WorldWalk := preload("res://tests/support/world_walk.gd")
const BorrowingBiome := preload("res://tests/support/borrowing_biome.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const RoomLightsScript := preload("res://gameplay/feel/room_lights.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")

const SEED: int = 1
const SETTLE: int = 90
const TURN: int = 20
const TURNS: int = 16
const LAYS: int = 20


func _initialize() -> void:
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var registry: Node = root.get_node("Registry")
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	var spectacle := root.get_node("Feel").call(&"spectacle") as SpectacleScript
	var walk := WorldWalk.new(root)
	for run: RunDefinition in [null, BorrowingBiome.add_to(registry)] as Array[RunDefinition]:
		var named: String = "crypt" if run == null else "moor"
		if not walk.begin(SEED, 2, run):
			print("ROOM LIGHTS COST FAILED: no %s world" % named)
			quit(1)
			return
		for i in SETTLE:
			await process_frame
		var grid := root.get_node("Projectiles").call(&"grid") as RoomGrid
		var lays := PackedFloat64Array()
		for i in LAYS:
			var lights := RoomLightsScript.new(RampTableScript.new())
			lights.pieces = spectacle.room_lights.pieces
			var from: int = Time.get_ticks_usec()
			lights.lay(grid)
			lays.append(float(Time.get_ticks_usec() - from) / 1000.0)
		var map: Texture2D = spectacle.room_lights.map
		print("BENCH: room lights, %s: laid in %.2f ms (%d rooms, map %s over %s)" % [named, _median(lays), walk.map.rooms(), map.get_size() if map != null else "none", spectacle.room_lights.map_rect.size])
		var on := PackedFloat64Array()
		var off := PackedFloat64Array()
		for turn in TURNS:
			var is_on: bool = turn % 2 == 1
			spectacle.light.set_dark_map(map if is_on else null, spectacle.room_lights.map_rect)
			for i in TURN:
				var from: int = Time.get_ticks_usec()
				await process_frame
				# The turn's first frames are not counted: the one before it is still being drawn.
				if i >= 2:
					(on if is_on else off).append(float(Time.get_ticks_usec() - from) / 1000.0)
		print("BENCH: room lights, %s: a frame %.2f ms with one ambient, %.2f ms %s" % [named, _median(off), _median(on), "by the map" if map != null else "again (no map: the noise)"])
	print("ROOM LIGHTS COST OK")
	quit(0)


func _median(of: PackedFloat64Array) -> float:
	of.sort()
	return of[of.size() >> 1]
