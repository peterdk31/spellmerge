extends "res://tests/support/suite.gd"
## The crypt's worlds of seeds 0 to 19, of one, two and three biomes with their pocket worlds, made
## byte for byte as they were made before the world's making was made faster (2026-12-11, main
## 2d7c6ac): every row of every world (tests/support/world_hashes.gd: the world's own rows, every
## biome's and pocket's map, its rooms, bridges, runes, depths, fill and gates) pinned by its hash.
## Made from the crypt's templates of `WorldHashes.PINNED_ROOMS` and enemies of `PINNED_FOES` alone, so a crypt room or enemy added later
## changes none of them (pinned again 2026-12-11: still water's removal changed three of
## those rooms and the gates' rolls; and 2026-12-15: the boss's hall's three doorways, every main join
## leaving the near biome's boss room, and `WorldMap.tries`; and 2026-12-16: the Rune Hollow's line in the crypt's kind table, meta progression MP5c); a change to the generators' rolls or rules pins them again
## (`tests/benchmark/world_make.gd --hashes`), as does a member added to `WorldMap` or `BiomeMap` (the
## hash reads every script member). Also: the start room `BiomeGenerator.start_rolled` foretells (what
## `grown_toward` passes tries over by) is the one a growth places.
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
	"1ff6fb7dc7d858e16232431bc2811c9a",
	"3994d820b38816c768b3edb4a49541aa",
	"288c14e246f9d8204426450b224af378",
	"81edb517a23578843e8d2252e849bd28",
	"3baf1a48350d38814c1c8f8a9561f1b2",
	"b6b48171291741dda1658db35392e75d",
	"0feb75b953c37c45a6f4e2c90022cfc1",
	"7a61360c359e32739c482a642f35821a",
	"ea0f81e0bf3a87dbb96f35139349a5e0",
	"8303a36123fb6097a6d9efaba886a5e4",
	"3a298b51bf0bd849e1f2631bc273ddad",
	"0ab387f72c5c46501231b36ca495c3f5",
	"6da9742918b04b2386bc691aee3cd6df",
	"2bd5905bd11f61ff4afea906ce8e9540",
	"f5222e99da048788fbcc94eb7344a2b4",
	"103a744eb92903cea2897e41369686b5",
	"a03b930e932e8aae035d730f6dd5aa08",
	"6d9976c296672747a601c57440b1b434",
	"38bcd48da106a1430e0c17b09a43cb76",
	"e4204ec239c4ac07e49e243450036dd9",
]
const THREE_BIOMES: PackedStringArray = [
	"65dc3bed17eddeec3d3c3e8c58a282b4",
	"6c30289990322d525004980bd1cdd4bb",
	"42b30ef67ff8496d17c00a9cd9c08e92",
	"e03631ffabe93a4aefe8468b8d20e93c",
	"d978eb0e071c45e7c265d9635ff680eb",
	"9f04a7775f11bac95810638d5817a80e",
	"4451c536ec334839196356c41ba3edc3",
	"1639dfc46240348cd417a56d2254410a",
	"bdf49fd413c0e6b26ab3ec0a6454e2c0",
	"75ca45b57d05ad92371ffb0a677f40db",
	"33cd897f912a9788809960ad5e4aa402",
	"77450c52ddb8d9efc70955cab1f87dd1",
	"09c7a7c1ec3c7e59565d9c63f63236a3",
	"8a423e7b8bffc27aa5cd9b988bb914a8",
	"33b5d7d02894c447edd022bfaf0842a8",
	"34c441dc8fc4daa477bac9f6d7db7959",
	"c4fcd951b6b719a7fa1cfa850b20faa1",
	"bb4f8827be5da8573c6a8f1ea671261e",
	"05655b50e118ca8e1d2526e86a196db0",
	"1c993603356783ad76832fb4736140a6",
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
