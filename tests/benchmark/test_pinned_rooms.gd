extends "res://tests/support/suite.gd"
## A run of rooms named by hand (bench/pinned_run.gd, `pin_rooms`), and the web budget's four players in one:
## the map has those rooms alone past the start, by any seed and whatever rooms the biome gains.

const PinnedRun := preload("res://bench/pinned_run.gd")
const PlayRunner := preload("res://bench/play_frames_runner.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const BiomeGeneratorScript := preload("res://gameplay/run/biome_generator.gd")
const SEEDS: int = 12


func test_the_map_has_the_named_rooms_alone_whatever_the_crypt_gains() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var rooms: Array[RoomBase] = []
	var wanted: Array[StringName] = []
	for id: StringName in PlayRunner.FOUR_ROOMS:
		rooms.append(registry.call(&"get_resource", &"rooms", id) as RoomBase)
		wanted.append(PinnedRun.room_id(rooms[-1]))
	wanted.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var gained := (registry.call(&"get_resource", &"rooms", PlayRunner.FOUR_ROOMS[0]) as RoomBase).duplicate() as RoomBase
	gained.id = &"arena_gained"
	registry.call(&"add", &"rooms", gained)
	var run: RunDefinition = registry.call(&"get_resource", &"runs", PinnedRun.pin_rooms(registry, &"four", rooms)) as RunDefinition
	var content: RunContent = registry.call(&"run_content") as RunContent
	var shapes: Dictionary = registry.call(&"run_shapes", run)
	for run_seed in range(1, SEEDS + 1):
		var sim := Sim.new()
		sim.run_seed = run_seed
		var map: BiomeMap = BiomeGeneratorScript.generate(run, content, shapes, sim)
		check(map.is_made(), "seed %d: a map is made (%s)" % [run_seed, map.not_made])
		var found: Array[StringName] = map.room_templates.slice(1)
		found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		check_equal(found, wanted, "seed %d: the named rooms past the start, each once" % run_seed)


func test_the_web_s_four_apart_play_on_the_pinned_map() -> void:
	for row: Dictionary in PlayRunner.play_rows():
		check_equal(row.has("pinned"), row["label"] == "4p apart equal web", "%s: pinned or not" % row["label"])
		if row.has("pinned"):
			check((row["pinned"] as Array).size() > int(row["players"]), "a room a wizard, and neighbours")


func test_the_web_s_gardens_row_plays_a_room_of_the_gardens() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var rows: Array[Dictionary] = PlayRunner.play_rows().filter(func(row: Dictionary) -> bool: return row.has("alone"))
	check_equal(rows.map(func(row: Dictionary) -> String: return row["label"]), ["4p gardens web", "4p chains web"], "the rows of a room alone, the same one")
	var room := registry.call(&"get_resource", &"rooms", PlayRunner.GARDENS) as RoomBase
	check(room != null and room.biome == &"gardens", "it is there, and the gardens'")
	var run := registry.call(&"get_resource", &"runs", PlayRunner.alone_run(registry, PlayRunner.GARDENS)) as RunDefinition
	var sim := Sim.new()
	sim.run_seed = 1
	var map: BiomeMap = BiomeGeneratorScript.generate(run, registry.call(&"run_content") as RunContent, registry.call(&"run_shapes", run) as Dictionary, sim)
	check_equal(map.room_templates, [PinnedRun.room_id(room)] as Array[StringName], "its map is that room alone")
