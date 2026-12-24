extends "res://tests/support/suite.gd"
## Rooms that know how deep they stand (`RoomBase.depth_from`, `depth_to`; docs/milestones/third-place.md, BJ4),
## on the beach and jungle: a level walks from the one into the other in a chamber run and in a biome's
## map alike, over many seeds, every rule kept; a part of the way no room takes is named.

const RegistryScript := preload("res://core/registry/registry.gd")
const PLACE: StringName = &"shore"
const TRIAL: StringName = &"shore_chambers"
const SEEDS: int = 40
const BIOME_SEEDS: int = 12

var _registry: RegistryScript = null
var _content: RunContent = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_content = _registry.run_content()


func _room(id: StringName) -> RoomBase:
	return _registry.get_resource(&"rooms", id) as RoomBase


## The crypt's run with its third level in the beach and jungle, led by the crypt's boss for now (the
## place's own is made in a PR of its own).
func _world_run() -> RunDefinition:
	var run: RunDefinition = (_registry.get_resource(&"runs", &"crypt") as RunDefinition).copied()
	var rules: MapRules = run.biomes[2]
	rules.biome = PLACE
	rules.borrows = [&"crypt"] as Array[StringName]
	run.biomes = [rules] as Array[MapRules]
	run.world = null
	return run


## The place's own boss, stood in for by the crypt's.
func _with_a_boss(content: RunContent) -> void:
	if content.boss_pool(PLACE, 32).is_empty():
		var boss := (content.boss_pool(&"crypt", 32)[0] as EnemyBase).duplicate() as EnemyBase
		boss.biomes = [PLACE] as Array[StringName]
		content.enemies.append(boss)
	if content.mini_boss_pool(PLACE, 32).is_empty():
		var lair := (content.mini_boss_pool(&"crypt", 32)[0] as EnemyBase).duplicate() as EnemyBase
		lair.biomes = [PLACE] as Array[StringName]
		content.enemies.append(lair)


func test_a_room_takes_its_share_of_the_way() -> void:
	var room := RoomBase.new()
	check(room.stands_at(0, 10) and room.stands_at(10, 10) and room.stands_at(0, 0), "a room that says nothing stands anywhere")
	room.depth_from = 0.3
	room.depth_to = 0.7
	check(not room.stands_at(2, 10) and room.stands_at(3, 10) and room.stands_at(7, 10) and not room.stands_at(8, 10), "both ends counted")
	check_equal(RoomBase.standing_at([room] as Array[RoomBase], 1, 10), [] as Array[RoomBase], "none stands there")


func test_a_part_of_the_way_no_room_takes_is_found() -> void:
	var first := RoomBase.new()
	first.depth_to = 0.5
	var last := RoomBase.new()
	last.depth_from = 0.5
	check_equal(RoomBase.depth_gap([last, first] as Array[RoomBase]), -1.0, "together they take all of it")
	last.depth_from = 0.6
	check_equal(RoomBase.depth_gap([last, first] as Array[RoomBase]), 0.5, "a gap in the middle")
	last.depth_from = 0.5
	last.depth_to = 0.75
	check_equal(RoomBase.depth_gap([last, first] as Array[RoomBase]), 0.75, "one at the end")
	first.depth_from = 0.6
	first.depth_from = 0.0
	last.depth_to = 1.0
	check_equal(RoomBase.depth_gap([last, first] as Array[RoomBase], 2), 0.0, "two abreast nowhere")
	first.depth_to = 0.6
	check_equal(RoomBase.depth_gap([last, first, RoomBase.new()] as Array[RoomBase], 2), -1.0, "with one that stands anywhere, two all along")
	first.depth_from = 0.7
	check(first.template_problems([] as Array[StringName]).size() == 1, "a range the wrong way round is named")


func test_a_chamber_run_walks_from_the_beach_into_the_jungle() -> void:
	var run := _registry.get_resource(&"runs", TRIAL) as RunDefinition
	var shapes: Dictionary = _registry.run_shapes(run)
	check_equal(run.biome_problems(_content, shapes), PackedStringArray(), "the trial can be made")
	var seen: Dictionary = {}
	for seed_value in SEEDS:
		var map: ChamberMap = ChamberGenerator.generate(run, _content, shapes, Sim.seeded(seed_value), 1)
		check_equal(ChamberGenerator.rule_problems(map, run, _content, shapes), PackedStringArray(), "seed %d: its rules kept" % seed_value)
		for room in map.rooms():
			var host: RoomBase = _room(map.room_templates[room])
			seen[host.id] = true
			check(host.stands_at(map.depths[room], run.chambers[0].rows - 1), "seed %d: %s in row %d" % [seed_value, host.id, map.depths[room]])
	for room: RoomBase in _content.rooms:
		if room.biome == PLACE and room.hosts(&"fight"):
			check(seen.has(room.id), "%s stood in some run" % room.id)


func test_a_biomes_map_walks_from_the_beach_into_the_jungle() -> void:
	_with_a_boss(_content)
	var run: RunDefinition = _world_run()
	var shapes: Dictionary = _registry.run_shapes(run)
	check_equal(run.biome_problems(_content, shapes), PackedStringArray(), "the level can be made")
	var ranged: int = 0
	for seed_value in BIOME_SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(run, _content, shapes, Sim.seeded(seed_value), 1)
		check(map.is_made(), "seed %d: made: %s" % [seed_value, map.not_made])
		if not map.is_made():
			continue
		check_equal(BiomeGenerator.rule_problems(map, run.biomes[0], _content, shapes), PackedStringArray(), "seed %d: its rules kept" % seed_value)
		for room in map.rooms():
			ranged += 1 if _room(map.room_templates[room]).biome == PLACE else 0
	check(ranged > BIOME_SEEDS * 8, "the place's own rooms fill it (%d)" % ranged)


func test_a_row_no_room_stands_in_is_named() -> void:
	var run: RunDefinition = (_registry.get_resource(&"runs", TRIAL) as RunDefinition).copied()
	var shapes: Dictionary = _registry.run_shapes(run)
	for room: RoomBase in _content.rooms:
		if room.biome == PLACE and room.depth_from > 0.0:
			var cut := room.duplicate() as RoomBase
			cut.depth_to = minf(cut.depth_to, 0.8)
			_content.rooms[_content.rooms.find(room)] = cut
	var found: String = "\n".join(run.biome_problems(_content, shapes))
	check(found.contains("stands in row 9"), "the row is named: %s" % found)
	check_equal(run.biome_problems(_registry.run_content(), shapes), PackedStringArray(), "the content as it is has none")


## `_content` with the rooms `which` picks each changed by `change`, on copies.
func _with(which: Callable, change: Callable) -> RunContent:
	var content: RunContent = _registry.run_content()
	_with_a_boss(content)
	for at in content.rooms.size():
		if which.call(content.rooms[at]):
			content.rooms[at] = content.rooms[at].duplicate() as RoomBase
			change.call(content.rooms[at])
	return content


func test_a_way_with_no_start_no_end_or_one_fight_alone_is_named() -> void:
	var run: RunDefinition = _world_run()
	var shapes: Dictionary = _registry.run_shapes(run)
	var short := func(room: RoomBase) -> void: room.depth_to = 0.9
	var late := func(room: RoomBase) -> void: room.depth_from = 0.1
	var no_end: RunContent = _with(func(room: RoomBase) -> bool: return room.hosts(&"boss"), short)
	check("\n".join(run.biome_problems(no_end, shapes)).contains("the way's end"), "a hall that never stands at the end")
	var no_start: RunContent = _with(func(room: RoomBase) -> bool: return room.hosts(&"rest"), late)
	check("\n".join(run.biome_problems(no_start, shapes)).contains("the way's start"), "a start room that never stands first")
	var alone: RunContent = _with(func(room: RoomBase) -> bool: return room.biome == PLACE and room.depth_from <= 0.0 and room.hosts(&"fight") and room.id != &"shore_long", late)
	check("\n".join(run.biome_problems(alone, shapes)).contains("fewer than 2 rooms"), "one fight room alone where two follow each other")


func test_a_start_room_stands_first() -> void:
	var content: RunContent = _registry.run_content()
	var second := _room(&"shore_rest").duplicate() as RoomBase
	second.id = &"late_rest"
	second.depth_from = 0.5
	content.rooms.append(second)
	var run: RunDefinition = _world_run()
	var shapes: Dictionary = _registry.run_shapes(run)
	shapes[second.id] = shapes[&"shore_rest"]
	var hosts: Array[RoomBase] = BiomeGenerator.start_hosts(MapLookups.new(run.biomes[0], content, shapes), false)
	check(hosts.has(_room(&"shore_rest")) and not hosts.has(second), "a rest that stands late is no start")
