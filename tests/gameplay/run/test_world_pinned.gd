extends "res://tests/support/suite.gd"
## The crypt's worlds of seeds 0 to 19, of one, two and three biomes with their pocket worlds, made
## byte for byte as they were made before the world's making was made faster (2026-12-11, main
## 2d7c6ac): every row of every world (tests/support/world_hashes.gd: the world's own rows, every
## biome's and pocket's map, its rooms, bridges, runes, depths, fill and gates) pinned by its hash.
## Made from the crypt's templates of `WorldHashes.PINNED_ROOMS` and enemies of `PINNED_FOES` alone, so a crypt room or enemy added later
## changes none of them (pinned again 2026-12-11: still water's removal changed three of
## those rooms and the gates' rolls; and 2026-12-15: the boss's hall's three doorways, every main join
## leaving the near biome's boss room, and `WorldMap.tries`; and 2026-12-16: the Rune Hollow's line in the crypt's kind table, meta progression MP5c;
## and 2026-12-23, the worlds of two and three biomes alone: each later biome is grown toward its
## neighbour's doorways, for a hidden join); a change to the generators' rolls or rules pins them again
## (`tests/benchmark/world_make.gd --hashes`), as does a member added to `WorldMap` or `BiomeMap` (the
## hash reads every script member). Also: the start room `BiomeGenerator.start_rolled` foretells (what
## `BiomeGenerator.start_alone` finds a placement for) is the one a growth places.
# unit-test-shards: 4

const RegistryScript := preload("res://core/registry/registry.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")

const ONE_BIOME: PackedStringArray = [
	"c09224bbb8ce9322f3bf5d65cc0d831c",
	"7aaec24bf859a154f00e55ced29e29e8",
	"24a838697481c44f3fb1a9d9be5ea2fa",
	"55b8a6299c3a5ac1a2feccae32d30a90",
	"3e1167b12e62b19d93cac29636f3e248",
	"1c26694f8a63539204b6814f4aa1fc18",
	"9301346a9a7c2bcd4cb270ba1a106f88",
	"e744432a78f667ce42e63e27298a3dcd",
	"e08d2647527bf6e9e2b5cd42561f221e",
	"2bf0bfb3c67002549db9a84ce1e8d4d0",
	"f513431f735ef9f05f1acd69f2f3e6d0",
	"7aede615aeb24ae82e47aa599373db89",
	"2e16e27b714007856eb0acf384196dfb",
	"31f52b3235541d248fe5fe02cb784768",
	"efeb39230ede2d91983430e7ead60ac0",
	"5668f9885e483d6218d1a4c423c5a7ea",
	"ec26daf32beeba2d23dcc2134c008bf1",
	"f3384ed86939b83abe3b785b0b278b36",
	"115c3eb49202da9f5844b3aea4d9c576",
	"644562827741b38dced2cf281807d49c",
]
const TWO_BIOMES: PackedStringArray = [
	"64bbf9c2fd3f45840eac1b76623344dc",
	"e260c8406a8f7d4c17ca2bed04ee3d83",
	"f617eed0af536b25fe618a2fcf315f64",
	"5665f52943f9c01245e72cab61f53948",
	"69f7268c04b7a3b20515ca2fadc79a1d",
	"0c4405ba29106c5e5b621f4841b62d55",
	"ac65dc64b58b41a94440b96bc3090c41",
	"c2b95dc92de9972d405a138bd2c38e46",
	"aaaeb7135573550668e15224a2ebfcd1",
	"d68dae9bf5158d4171ca5f42ac8ec95f",
	"6a82c4137d922e09cafc395fb3dbf40b",
	"986e7c6e3d19e4e333d4f644a393c771",
	"672aa9d71a552786f754067c7460d6b7",
	"a18b455de77caf6078a2700c0140e428",
	"de12cf645dae119f4a4f8d186a6e186a",
	"84d3771f1f00fc81f42bd5f43f2932d5",
	"78949ddc0872d9d935403992150d2495",
	"e771e4ecee31affdafc7660c8a2284ec",
	"060eb15b8df726f98cf11590c11143e3",
	"9f48dc6d48bd6af9200dc567dd1fbb95",
]
const THREE_BIOMES: PackedStringArray = [
	"b2ddb2524fb36657ba7a5cb43348f879",
	"6152cd183bed89de69f5ecd33b937200",
	"8a13d5ae7d44c678fca9aa33b50dba1d",
	"2b2bfa551d95081e14f22d6d309c326f",
	"73329420f38e41998c865b3f1fbce857",
	"9bd4f03df887216593b83a0e1ac91cb3",
	"718e77e459c132929c6bfb935b71d3c4",
	"674ec82f5e5726aeede0205381e4bb7f",
	"6dd84f5fcbdc9e3f26bc0730e3f1a590",
	"e2550e318bfa38fab33dcd2a9e42c1b4",
	"4b47e0a221b6907f397319440b563bf2",
	"13bb00ce2f937207349e1fa0fef966df",
	"81922c255538df7ab9f8440ea0fa0592",
	"1a17ad1bc8d6cf2616ba4bf93dba3c33",
	"6d364af6ad2f249ac3af3abb745eee1f",
	"36b4e197f687035e6050a469af198bd0",
	"13ee445e6c43ed3cfaacab2bec5ac149",
	"9f17e3c81c98141709ac2b1b7088f5d7",
	"78a4df37dbec9927de638505c8bf65c9",
	"e7cebb73387ac9f5954f369bfccbfb05",
]

var _crypt: RunDefinition = null
var _content: RunContent = null
var _shapes: Dictionary = {}


func before_each() -> void:
	super.before_each()
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	_crypt = WorldHashes.pinned_run(registry.get_resource(&"runs", &"crypt") as RunDefinition)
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
