extends "res://tests/support/suite.gd"
## A world's pocket worlds as data (open-world OW13, docs/milestones/open-world.md, "D. Pocket
## worlds"; `PocketMaker`, `BiomeGenerator.made_pocket`, `WorldMap.combined`): over seeds of the
## crypt's world, about one secret room in four holds a portal and the start biome keeps its rift
## shards' pockets; each pocket is 2 to 4 rooms by its own rules, ending in its chest room, set past
## every biome and clear of each other; its rolls are keyed apart (the world is the same with pockets
## or without, row for row); and the combined map numbers them after every biome's rooms and joins.
# unit-test-shards: 2

const RegistryScript := preload("res://core/registry/registry.gd")

const SEEDS: int = 12

var _registry: RegistryScript = null
var _crypt: RunDefinition = null
var _content: RunContent = null
var _shapes: Dictionary = {}


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_crypt = _registry.get_resource(&"runs", &"crypt") as RunDefinition
	_content = _registry.run_content()
	_shapes = _registry.run_shapes(_crypt)


func _world(definition: RunDefinition, seed_value: int) -> WorldMap:
	return WorldGenerator.generate(definition, _content, _shapes, Sim.seeded(seed_value), 1)


## The crypt's rules with no pockets at all.
func _without_pockets() -> RunDefinition:
	var made: RunDefinition = _crypt.copied()
	for rules: MapRules in made.biomes:
		rules.pocket_rules = null
		rules.pocket_chance = 0.0
		rules.pocket_shards = 0
	return made


func test_the_crypt_s_rules_hold_pockets() -> void:
	var vaults: MapRules = _crypt.biomes[0]
	check(vaults.pocket_rules != null, "the Vaults have pocket rules")
	check_equal(vaults.pocket_chance, 0.25, "about one secret room in four (the owner's answer J)")
	check_equal(vaults.pocket_steps, 2, "two scaling steps harder")
	check(vaults.pocket_shards > 0, "the start biome keeps pockets for rift shards")
	check_equal(_crypt.biome_problems(_content, _shapes), PackedStringArray(), "the crypt's rules, its pockets' too, are sound")


func test_a_pocket_is_two_to_four_rooms_ending_in_its_chest() -> void:
	for seed_value in SEEDS:
		var world: WorldMap = _world(_crypt, seed_value)
		check(world.is_made(), "seed %d: a world" % seed_value)
		check(world.pockets() >= _crypt.biomes[0].pocket_shards, "seed %d: at least the shards' pockets" % seed_value)
		for pocket in world.pockets():
			var map: BiomeMap = world.pocket_maps[pocket]
			check(map.rooms() >= 2 and map.rooms() <= 4, "seed %d pocket %d: %d rooms; 2 to 4" % [seed_value, pocket, map.rooms()])
			check_equal(map.room_kinds.count(&"pocket_chest"), 1, "seed %d pocket %d: one chest room" % [seed_value, pocket])
			check_equal(map.room_kinds[0], &"fight", "seed %d pocket %d: its portal lands in a fight" % [seed_value, pocket])
			var rules: MapRules = _crypt.biomes[world.pocket_hosts[pocket]].pocket_rules
			check_equal(BiomeGenerator.rule_problems(map, rules, _content, _shapes), PackedStringArray(), "seed %d pocket %d keeps its rules" % [seed_value, pocket])


## A pocket closes for good, so none of its rooms has an island across a gap (`MapRules.with_isles`).
func test_no_room_of_a_pocket_has_an_island() -> void:
	var looked: int = 0
	for seed_value in range(1, 25):
		var world: WorldMap = _world(_crypt, seed_value)
		for pocket: BiomeMap in world.pocket_maps:
			for id: StringName in pocket.room_templates:
				var room := _registry.get_resource(&"rooms", id) as RoomBase
				check(not room.places().zone(IsleKind.ZONE_ISLE).has_area(), "seed %d: a pocket's room %s has an island" % [seed_value, id])
				looked += 1
	check(looked > 40, "pockets' rooms were looked at: %d" % looked)


func test_about_one_secret_room_in_four_holds_a_portal() -> void:
	var secrets: int = 0
	var portals: int = 0
	for seed_value in 40:
		var world: WorldMap = _world(_crypt, seed_value)
		var firsts: PackedInt32Array = world.first_rooms()
		for biome in world.biomes():
			var map: BiomeMap = world.biome_maps[biome]
			for room in map.rooms():
				if map.room_kinds[room] == &"secret":
					secrets += 1
					if world.pocket_sources.has(firsts[biome] + room):
						portals += 1
		for pocket in world.pockets():
			var source: int = world.pocket_sources[pocket]
			if not PocketMaker.is_shard(source):
				var host: int = world.pocket_hosts[pocket]
				check_equal(world.biome_maps[host].room_kinds[source - firsts[host]], &"secret", "seed %d: a portal stands in a secret room" % seed_value)
	check(secrets > 20, "enough secret rooms looked at: %d" % secrets)
	var share: float = float(portals) / float(secrets)
	check(share > 0.1 and share < 0.45, "about one in four: %d of %d" % [portals, secrets])


func test_pockets_lie_past_the_world_and_clear_of_each_other() -> void:
	for seed_value in SEEDS:
		var world: WorldMap = _world(_crypt, seed_value)
		var area: Rect2 = PocketMaker.world_area(world, _shapes)
		var boxes: Array[Rect2] = []
		for pocket in world.pockets():
			var box: Rect2 = PocketMaker.map_area(world.pocket_maps[pocket], world.pocket_offsets[pocket], _shapes)
			check(box.position.y >= area.end.y + PocketMaker.GAP - PocketMaker.GRID, "seed %d pocket %d lies below the world" % [seed_value, pocket])
			check_equal(Vector2(fmod(world.pocket_offsets[pocket].x, 32.0), fmod(world.pocket_offsets[pocket].y, 32.0)), Vector2.ZERO, "on the 32 px grid")
			for other: Rect2 in boxes:
				check(not box.grow(PocketMaker.GAP * 0.5 - 1.0).intersects(other), "seed %d pocket %d clear of the others" % [seed_value, pocket])
			boxes.append(box)


func test_pockets_shift_no_other_roll_of_the_world() -> void:
	var bare: RunDefinition = _without_pockets()
	for seed_value in SEEDS:
		var with_pockets: WorldMap = _world(_crypt, seed_value)
		var without: WorldMap = _world(bare, seed_value)
		check_equal(without.pockets(), 0, "no pocket rules: no pockets")
		check_equal(with_pockets.biomes(), without.biomes(), "seed %d: the same biomes" % seed_value)
		for biome in without.biomes():
			check(with_pockets.biome_maps[biome].same_as(without.biome_maps[biome]), "seed %d biome %d: its map the same, pockets or none" % [seed_value, biome])
		check_equal(with_pockets.join_places, without.join_places, "seed %d: the same joins" % seed_value)
		var combined: BiomeMap = with_pockets.combined()
		var plain: BiomeMap = without.combined()
		var rooms: int = plain.rooms()
		check_equal(combined.room_templates.slice(0, rooms), plain.room_templates, "seed %d: the world's rooms numbered as without pockets" % seed_value)
		check_equal(combined.bridge_places.slice(0, plain.bridges()), plain.bridge_places, "seed %d: the world's bridges and joins numbered as without pockets" % seed_value)
		check_equal(combined.room_enemies.slice(0, plain.room_enemies.size()), plain.room_enemies, "seed %d: the world's fills the same" % seed_value)


func test_the_combined_map_numbers_the_pockets_last() -> void:
	var world: WorldMap = _world(_crypt, 3)
	var map: BiomeMap = world.combined()
	check_equal(map.pocket_first, world.biomes(), "the first pocket is the biome past the world's")
	check_equal(map.pockets(), world.pockets(), "every pocket")
	check_equal(map.world_biomes(), world.biomes(), "the world's own biomes")
	var firsts: PackedInt32Array = world.first_rooms()
	for pocket in world.pockets():
		var first: int = firsts[world.biomes() + pocket]
		check_equal(map.pocket_of(first), pocket, "pocket %d's first room" % pocket)
		check_equal(map.biome_of(first), map.pocket_biome(pocket), "its biome number")
		check_equal(map.room_places[first], world.pocket_offsets[pocket] + world.pocket_maps[pocket].room_places[0], "placed at its offset")
	check_equal(map.pocket_of(0), -1, "the start room is in no pocket")
	check(map.copy().same_as(map), "a copy is the same, its pockets too")
	var other: BiomeMap = map.copy()
	other.pocket_sources[0] += 7
	check(not other.same_as(map), "a pocket's source tells two maps apart")


func test_a_pocket_s_map_is_keyed_by_its_source() -> void:
	var rules: MapRules = _crypt.biomes[0].pocket_rules
	var a: BiomeMap = BiomeGenerator.made_pocket(_crypt, rules, -1, _content, _shapes, Sim.seeded(5))
	var again: BiomeMap = BiomeGenerator.made_pocket(_crypt, rules, -1, _content, _shapes, Sim.seeded(5))
	check(a.same_as(again), "the same source and seed: the same pocket")
	var differ: int = 0
	for source in range(1, 7):
		if not BiomeGenerator.made_pocket(_crypt, rules, source, _content, _shapes, Sim.seeded(5)).same_as(a):
			differ += 1
	check(differ >= 4, "other sources make other pockets (%d of 6 differ)" % differ)
