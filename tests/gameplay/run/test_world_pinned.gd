extends "res://tests/support/suite.gd"
## The crypt's worlds of seeds 0 to 19, of one, two and three biomes with their pocket worlds, made
## byte for byte as they were made before the world's making was made faster (2026-12-11, main
## 2d7c6ac): every row of every world (tests/support/world_hashes.gd: the world's own rows, every
## biome's and pocket's map, its rooms, bridges, runes, depths, fill and gates) pinned by its hash.
## Made from the crypt's templates of `WorldHashes.PINNED_ROOMS` alone, so a crypt room added later
## changes none of them (pinned again 2026-12-11: still water's removal changed three of
## those rooms and the gates' rolls); a change to the generators' rolls or rules pins them again
## (`tests/benchmark/world_make.gd --hashes`), as does a member added to `WorldMap` or `BiomeMap` (the
## hash reads every script member). Also: the start room `BiomeGenerator.start_rolled` foretells (what
## `grown_toward` passes tries over by) is the one a growth places.
# unit-test-shards: 4

const RegistryScript := preload("res://core/registry/registry.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")

const ONE_BIOME: PackedStringArray = [
	"598a494887d57e0bc186472ce36b5687",
	"51906f1b8c38c8f27697eaf7d3da9413",
	"faba3dc955955de5331e7aa7b15f56ea",
	"22c1736eb4327130ec3e48bbddc5b16c",
	"37b3b19c116b6614ba58077a0a8a219f",
	"71c8b9e493d7746a4f2b3041b4dc28e9",
	"0ed2431f8c8b02920cba976fcd3ccfd5",
	"930f986597e347ae980302eb390d624d",
	"ec0061f29496d379079362955c5c138e",
	"f9c0a83eeeda63740685f6d63ccd28d8",
	"84a959a05191ee693f74a104e554f377",
	"ed1aac05c71211dc3ba12b8803bdbadd",
	"e82a623034617944ab2ab1fd56815cd2",
	"8d01abaf4966ede0fd52dda4d4bf8eb4",
	"163489be823e760cf7dd8dcc25adf5c0",
	"8702881354eb440b2fe0afcf03a20fdd",
	"2a09baed9b08ef6589f4bcd19aaa0e56",
	"eaf5b4a33001f7ce814b61589b1c0b0a",
	"c689e3e01c50e72c8351a5b72294d0ad",
	"30e43a603e7cbea12ce353a7087be492",
]
const TWO_BIOMES: PackedStringArray = [
	"1aa8d7ab39068e6de8b2a4fd7a696cc0",
	"bec9dc6e77ef6cf3becb7b0394aeb774",
	"543a73bcb1677517ff4e5e2ade561124",
	"698eaf61d6fcc4d1e7c456a6d1ea6106",
	"d73db45bc9dd8e7538df6a49f957f878",
	"c4b377f7a80923dc8c2d09526d9d9d1e",
	"6032e5b06af43e9ce9c7f6750fef3211",
	"73caf354fe8af335e831da1a2bbceb79",
	"4a06a81073fc6c75ee0063b0afe6ec3d",
	"fe9c736277ec4f160d221a94d60cc59e",
	"74d9fcf562bca1a31f25e693da302f6c",
	"b734588b28d36e106ecaf9b6afd1f71e",
	"1154e0e161a282107ab03fe3ffc4d763",
	"6f5aecc7333dbc00054b2439b513e517",
	"8139505a95e7c7dc30c6042a7a25af2d",
	"3b79aa2f4da010508923d9e5fd0293f1",
	"7dd016a154a90f625828423940dea184",
	"61d492d1b0c61988e06aea229248ae95",
	"287a547e7f9526a0e1227bbdcba731bd",
	"ab88aa48f1c3670230a50c59b521d0b8",
]
const THREE_BIOMES: PackedStringArray = [
	"667f0e4cb086197d122da8ab509d30e9",
	"b4f9b12c051336d3ca1c2d49198242d4",
	"7da3e976376fba8e2c3d14b302865831",
	"c218ee69c92c6c8769e0b415713f2f87",
	"e2fe17af9bad015f21f21a3ddb31c79b",
	"36aa8d678cd2bc5e65e93d28c213907d",
	"c02381c503d6424845271e724db524b2",
	"a7cd01847a755ebad312d707fa2cda4a",
	"28a02e48cddae794dacd1a1d9c60a9e6",
	"544007fb75b98224f0885878fffb3130",
	"642a4a615fc5d6bab5b44a88d1a7b864",
	"807962debe99f25211d623567639ec66",
	"3ed1b7d7f3b54782b048fcf387c8bff7",
	"15721e5aa358ef3be7f48bff2bcb8f68",
	"6575d80f0974b308605f0b89983f5ef4",
	"4721ab8bdc321c0d97d7fd3866ab7a03",
	"4418b6148011a91e9c1d08eb2e1bd5c3",
	"210dc43d23fdcce8842ca68705dc79e7",
	"a751243ebf4c8b7da4f92fc220c43445",
	"8475f7a720836d9c33d442b97ec41465",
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
