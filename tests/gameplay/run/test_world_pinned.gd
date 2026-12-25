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
## neighbour's doorways, for a hidden join; and 2026-12-25, the scales alone: the crypt's steps are 0.125); a change to the generators' rolls or rules pins them again
## (`tests/benchmark/world_make.gd --hashes`), as does a member added to `WorldMap` or `BiomeMap` (the
## hash reads every script member). Also: the start room `BiomeGenerator.start_rolled` foretells (what
## `BiomeGenerator.start_alone` finds a placement for) is the one a growth places.
# unit-test-heavy

const RegistryScript := preload("res://core/registry/registry.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")

const ONE_BIOME: PackedStringArray = [
	"8d15953e6cd9afc425bbb4ba3cacc850",
	"dcf08a948cdfe8e91af057c57e039a9e",
	"3c09612e835f41f4f59cb115ca22dda4",
	"3675d7c8c9b46aa76b7935f21d503951",
	"af5f9277b2b3ff3d094f55a0d0e55242",
	"c36099cdef3aae850c56e080c64b4833",
	"b71ddc010fdbaea1564b15b9dbf07082",
	"2dd116381c94237b0bad8ef42a21597c",
	"1665b3bdb1243a51a52a63ccc8113827",
	"e24dc943d4b63ce9656f145bb251b440",
	"19b60a36ad7e561fed3aa42bc9a69d12",
	"e72280003f20c4aa85541cca62495ecc",
	"3e9b4cccbddad27be290938a53b0ed4e",
	"4997c3507b4f1efb3b7eae09b60f23ed",
	"f404014b016d83a39a3bc7810a1d075b",
	"508d7f6f6c8099b92e40dfa09ab65ea0",
	"489341b545fc34128dbfeafa18b04a13",
	"ceca026ebb93e55ec081516451093514",
	"8abc349d39b5691852aa49c34b2cbfb4",
	"21c0a8075cddee411e4b6724fb3168cc",
]
const TWO_BIOMES: PackedStringArray = [
	"55b3ec568d267b8312724328bd0954d4",
	"771137a02a2ac0b7e1edb05b7e9eeaf3",
	"b27d7262aabc85d20627ece4001432a3",
	"b99a5cf6f2ef6695d20d2dd4a4df8319",
	"7e4ffd9b4b9229b96fe9ea7d1fd95469",
	"b7b26ec63acc38e4bd8d28891c0c97c2",
	"228fd354b1d55c575cef9837f4b62dd0",
	"33622ecdcaaa2540d8570bc2cf2a917f",
	"b580e61ee71aca522b569113f57c94bf",
	"5884919be427b6393770dd13375b51db",
	"5f573797b49725c61cc916ee477e2953",
	"7db18d7d3e5c3029e77427213da8c531",
	"3d981234416e1760927ac1aeed9c8ad3",
	"6f37ca8952fa48ad6db6b84c79266236",
	"1d65d4a47a8d4883176921045319b707",
	"78b00661d5b64b7a58a0a0a8295bd883",
	"101b03ea1d7c62b1961e72e446001a60",
	"140b1704298e1c901d74873102c97f0a",
	"4e3d9c4ebb37321e6177ebdea34099c5",
	"848f0cec7da04fb22f8ecb626bbe92cc",
]
const THREE_BIOMES: PackedStringArray = [
	"1f01fe894491d425548bf38c115bef84",
	"43ffc6f6fd0b302123beb46dfde9b629",
	"86386fcb2c85b7e94e073065c4177ebf",
	"c5aa76408c1adb9d69d9ffe481ca98f5",
	"f26b5b2d1d7f6abab2ba76d9ee24fa11",
	"216d593de6a97006197e1716fb875c5a",
	"a162619c97a6e486156c86a05210cac7",
	"6fd53817cc3bad5b453dac3d7d5a300d",
	"d0978d2c2cc7a4b795136a3cf675cb45",
	"2f0fffe1129dd3539e69904ffb98acc5",
	"929125e71544492888553e82136b10d2",
	"34c4492e3f258371a66ae81906cc86c3",
	"ad66c434f2e4a831f25516c725c9d305",
	"d8538a39f0dd9d30c72d155f291c7b9f",
	"edc22a7b83a64221d90dc09df89bb310",
	"2b91669220ead721658e047b5c66f740",
	"2fafd16c9489059785f5b1866d77590b",
	"1a7d2eff636e492362aa59465598a0b7",
	"6f9a7a925afae72c7d086c6e94f2dc59",
	"6d1926aab2b541d6c9b123926f9b1e80",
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
