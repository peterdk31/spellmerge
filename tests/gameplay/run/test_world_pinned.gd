extends "res://tests/support/suite.gd"
## The crypt's worlds of seeds 0 to 19, of one, two and three biomes with their pocket worlds, made
## byte for byte as they were made before the world's making was made faster (2026-12-11, main
## 2d7c6ac): every row of every world (tests/support/world_hashes.gd: the world's own rows, every
## biome's and pocket's map, its rooms, bridges, runes, depths, fill and gates) pinned by its hash.
## Made from the crypt's templates of `WorldHashes.PINNED_ROOMS` alone, so a crypt room added later
## changes none of them; a change to the generators' rolls or rules pins them again
## (`tests/benchmark/world_make.gd --hashes`), as does a member added to `WorldMap` or `BiomeMap` (the
## hash reads every script member). Also: the start room `BiomeGenerator.start_rolled` foretells (what
## `grown_toward` passes tries over by) is the one a growth places.
# unit-test-shards: 4

const RegistryScript := preload("res://core/registry/registry.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")

const ONE_BIOME: PackedStringArray = [
	"598a494887d57e0bc186472ce36b5687",
	"ef8d77d1fde6069f32392e4bdcce0793",
	"faba3dc955955de5331e7aa7b15f56ea",
	"d69721c7568e0a8f0666b5c69cbb2945",
	"37b3b19c116b6614ba58077a0a8a219f",
	"4d67766f0aecb13d82169d8007dedc93",
	"ff058a0ad8dcf3e7ccbedc9f8c91baea",
	"930f986597e347ae980302eb390d624d",
	"4e5e7e5525f3db0409b20f78b43a9317",
	"f9c0a83eeeda63740685f6d63ccd28d8",
	"f08d83b8595d962af47d31c31eb0da6a",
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
	"00a804a9537fb4e5ab89ff19ff510696",
	"7e03f3d88fb94eafce2fb26d85ebc2c7",
	"73d7bd7f0dda4936a2b07df5b12c0bc5",
	"d73db45bc9dd8e7538df6a49f957f878",
	"c779bc79af9ad27a6431afef08acd3d4",
	"05a458a93aeb3683dd3102a637869ef7",
	"b29b7adae8ca04f111fc48c38773cc04",
	"4101fe1fc5c326745db89c2d5b224f0e",
	"fe9c736277ec4f160d221a94d60cc59e",
	"7f6428f3d7f34c6b6025271dba280e11",
	"08c24ea53230ab627659f03e0c9d00e3",
	"1154e0e161a282107ab03fe3ffc4d763",
	"6f5aecc7333dbc00054b2439b513e517",
	"8139505a95e7c7dc30c6042a7a25af2d",
	"2554c2ca30515793510c4f25a2f282c9",
	"0cc851c2a9eadc234fab0e080c90bc0e",
	"fbbf2b1a7d924945902e04dc9aa4b3a0",
	"38e829394d26ad2fa8699768357034ab",
	"b49d1012ae7f5c8fb6aa040dc367bdfe",
]
const THREE_BIOMES: PackedStringArray = [
	"667f0e4cb086197d122da8ab509d30e9",
	"64f2b37cfc2b421e70ac7b34574a7c50",
	"18c5b7971cd3ff2e9df91b917d185b2c",
	"cf01ea6d8389e86b8f6e30fd607d4644",
	"e2fe17af9bad015f21f21a3ddb31c79b",
	"564d9516489f48e6b4feef37fe8d0323",
	"e125d1de8f59d0ad32bb01bf91e1aada",
	"1067d595875e1df30496a9f93c879aa8",
	"4002015d2217b25a68493ce6c8b723a0",
	"544007fb75b98224f0885878fffb3130",
	"acc82a153ab805ceddadf5c6c79c8a40",
	"e6aa95f648c12cb40fad2d7584d6979b",
	"2121cf031df79ded262e563e5e59d348",
	"14843f3ac9ef6f09f8b1d612089882f6",
	"6575d80f0974b308605f0b89983f5ef4",
	"11d6ef1c6d2e108c0e66d4bb2889b9d4",
	"40f90156a9b990545be1c5f7d2c6f476",
	"1cae71f15a79f81961264b6a0b325c63",
	"835649b60323f52403b074461ba1e266",
	"f7ec5489bedc0ea391d710c00c97c5e4",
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
