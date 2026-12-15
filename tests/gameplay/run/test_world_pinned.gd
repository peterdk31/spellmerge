extends "res://tests/support/suite.gd"
## The crypt's worlds of seeds 0 to 19, of one, two and three biomes with their pocket worlds, made
## byte for byte as they were made before the world's making was made faster (2026-12-11, main
## 2d7c6ac): every row of every world (tests/support/world_hashes.gd: the world's own rows, every
## biome's and pocket's map, its rooms, bridges, runes, depths, fill and gates) pinned by its hash.
## Made from the crypt's templates of `WorldHashes.PINNED_ROOMS` alone, so a crypt room added later
## changes none of them (pinned again 2026-12-11: still water's removal changed three of
## those rooms and the gates' rolls; and 2026-12-15: the boss's hall's three doorways, every main join
## leaving the near biome's boss room, and `WorldMap.tries`); a change to the generators' rolls or rules pins them again
## (`tests/benchmark/world_make.gd --hashes`), as does a member added to `WorldMap` or `BiomeMap` (the
## hash reads every script member). Also: the start room `BiomeGenerator.start_rolled` foretells (what
## `grown_toward` passes tries over by) is the one a growth places.
# unit-test-shards: 4

const RegistryScript := preload("res://core/registry/registry.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")

const ONE_BIOME: PackedStringArray = [
	"bc17bba10a012b2a3c27df685d6fc1aa",
	"8da23dd02abb225aa3b3f35f8c7b7e3f",
	"1cc3881ac7a2fc12e2fefa84225e6b81",
	"57fb4505ce1f45506a34b3ab24a9a2ce",
	"5a2f6f0f72e69dfec0a37067f2c89835",
	"b17c5d6962588697e8803e2e49db1c17",
	"dbffb2ae02afb78cc97827071f1bb436",
	"f52319b15e92b1184cf5a3f34a6a64f2",
	"3fa244ea44aaa76038401750de794c84",
	"af21ec2ed4153962d8ed882d406232e2",
	"5afbe33411d81a49ce146188943c3755",
	"a48f3d6103d2fb1b97b6b30adbf46b95",
	"2b357acec1554656fa6db10dce7d449e",
	"b515c8f1bdb027da20e1a8fb162813a4",
	"63b8ff8493788de44b95d642c54fff73",
	"39384a53f11a335127ac13b0c1454ddf",
	"2f41f12ad44c2c99a0960e2d3e2b58f2",
	"43f11ace1cba9bf9223911440205e09a",
	"cc53ccf7313103219ef66e072ba85fd3",
	"e7c1661066530c4bf8adf3182a084553",
]
const TWO_BIOMES: PackedStringArray = [
	"42cafb21898d47441461ecb6f4de2cba",
	"461cb7172ef995f23d6594057573c1f4",
	"e88da9dae454cdaa24b8f550900d02f7",
	"ce198a39cc9faca1040324a777284fe4",
	"cf6c4b4c6c81dcdd299644c64dee09be",
	"73888cd685c9a62e817af563c59a735f",
	"c247d20b283d75f14108685c65e55ea1",
	"03adf7321a961e71748c2e127c8dd0d5",
	"8b2112242a85b660c4296d7f8d09970f",
	"79abfd0526fdb10197a9160791c9079d",
	"457bb3a169e5a01fe664b3550856662b",
	"6581d8635ec304d45a5bc9fb75d92b90",
	"d96b42cabc162ba1687681501ac1f86b",
	"a00dfadefd1f64c4565ba3c324cf5758",
	"46af43223139742d6b84ff5a43234ce1",
	"89f0c5b96894918c96e845e23da16a36",
	"72ce8091069e7232541ba7f7c7ee5de9",
	"ec33bf72b988317d6ed5dea56900ea10",
	"60734d6567df372159af1395790f694d",
	"d6442b9eef6896d01beb932524b69eba",
]
const THREE_BIOMES: PackedStringArray = [
	"eb00406faea97539f443d365cf1263f8",
	"ee9218e1b1b6f2c036f7e99e36dd70c4",
	"9d6017c8cb6dfc702f837661e109a6fe",
	"a8d92cc20b38144051f4a00506510696",
	"6cb36652399a692601fb3028b42dfc14",
	"58809eddf8c5160b0a6abe88e4f770e8",
	"383e6061f9357f0174e58b897de348bb",
	"1982217605afc4b3f89daa407b7d265b",
	"2e59110275daf71b5e4b9181280accb1",
	"c4ecb7741b163370e859ae4cdc8d7f97",
	"8df7ce4b89ec16ed1d9d76d4f75b9ac4",
	"1e9434583f19578ddff1cf910fc51b54",
	"30efbc53ff9285f1c42189bd8bea7dd4",
	"c5abbbc612a8062e264c0f3250b3434e",
	"286e9199d6c1d7c6a8beb1cb7758fc97",
	"3f1a8bba9999a9025a0b58ab90b05598",
	"28025fc793c74d116c702af97fc60506",
	"bc04c5ff69d90069336ed80e1d6cebd0",
	"8be3f741eb45a8ef7e8b63a206ec1f34",
	"82e752d02b418854fc6ecff0a2616c40",
]

var _crypt: RunDefinition = null
var _content: RunContent = null
var _shapes: Dictionary = {}


func before_each() -> void:
	super.before_each()
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	_crypt = registry.get_resource(&"runs", &"crypt") as RunDefinition
	_content = WorldHashes.pinned_content(registry.run_content())
	_shapes = WorldHashes.pinned_shapes(registry.run_shapes(_crypt))


## The hashes of the crypt's worlds of `held` biomes, seeds `from` to `to` (inclusive).
func _hashes(held: int, from: int, to: int) -> PackedStringArray:
	var definition: RunDefinition = _crypt.copied()
	definition.world.biomes_held = held
	var out := PackedStringArray()
	for seed_value in range(from, to + 1):
		out.append(WorldHashes.world_hash(WorldGenerator.generate(definition, _content, _shapes, Sim.seeded(seed_value), 1)))
	return out


func test_the_start_room_foretold_is_the_one_placed() -> void:
	var look := MapLookups.new(_crypt.biomes[1], _content, _shapes)
	for entrance: bool in [false, true]:
		for attempt in 40:
			var sim: Sim = Sim.seeded(attempt)
			var foretold: Array = BiomeGenerator.start_rolled(BiomeGenerator.start_hosts(look, entrance), _shapes, MapDice.new(sim, BiomeGenerator.PURPOSE, attempt, BiomeGenerator.Step.size()), entrance)
			var growth := BiomeGenerator.Growth.new(_crypt.biomes[1], _content, _shapes, MapDice.new(sim, BiomeGenerator.PURPOSE, attempt, BiomeGenerator.Step.size()))
			growth.entrance = entrance
			check_equal(growth._place_start(), "", "attempt %d: a start room placed" % attempt)
			check_equal(foretold, [growth.room_templates[0], growth.room_mirrors[0], growth.entrance_socket], "attempt %d (entrance %s): the start room foretold is the one placed" % [attempt, entrance])


func test_worlds_of_one_biome_are_made_as_they_were() -> void:
	check_equal(_hashes(1, 0, 19), ONE_BIOME, "seeds 0 to 19 of one biome make the worlds they made")


func test_worlds_of_two_biomes_are_made_as_they_were() -> void:
	check_equal(_hashes(2, 0, 19), TWO_BIOMES, "seeds 0 to 19 of two biomes make the worlds they made")


func test_worlds_of_three_biomes_are_made_as_they_were_first_half() -> void:
	check_equal(_hashes(3, 0, 9), THREE_BIOMES.slice(0, 10), "seeds 0 to 9 of three biomes make the worlds they made")


func test_worlds_of_three_biomes_are_made_as_they_were_second_half() -> void:
	check_equal(_hashes(3, 10, 19), THREE_BIOMES.slice(10, 20), "seeds 10 to 19 of three biomes make the worlds they made")
