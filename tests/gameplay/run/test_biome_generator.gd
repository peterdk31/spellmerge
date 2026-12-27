extends "res://tests/support/suite.gd"
## A biome's map generator (connected biomes CB5, `BiomeGenerator`, docs/milestones/
## connected-biomes.md, step CB5), on made-up content (tests/support/made_up_biome.gd: every kind of
## decision 1, until the crypt has their templates): every style makes valid maps over many seeds
## (the map's own rules, `BiomeMap.problems`, and the biome's, `rule_problems`): the boss deepest, at
## least 4 fights on every way to it, the fixed kinds always there and the chance kinds now and then,
## every template once before a repeat, every mirroring; a biome of few templates repeats them in
## mirrorings not yet had, never two neighbours alike, and is always made (decision 11, open-world
## OW1), while a biome whose templates suffice rolls the maps it did before (pinned crypt and cellar
## seeds); the styles differ as their weights say; the same seed is
## the same map; the rooms filled and scaled by depth and players; the rule changes on the new
## numbers; the validator names a run whose content makes no map, the crypt's of today among them; and
## a map generated from the crypt's own rooms is laid and walked.
##
## The seeds take seconds: the runner plays the file in processes of their own (tests/support/suite.gd):
# unit-test-shards: 4

const MadeUpBiome := preload("res://tests/support/made_up_biome.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const WorldHashes := preload("res://tests/support/world_hashes.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Seeds each style is generated from.
const SEEDS: int = 150
## The crypt's seeds swept for dead ends (the owner, 2026-11-20).
const DEAD_END_SEEDS: int = 120

var _biome: MadeUpBiome = null


func before_each() -> void:
	super.before_each()
	_biome = MadeUpBiome.new()


func _sim(seed_value: int) -> Sim:
	return Sim.seeded(seed_value)


func _map(definition: RunDefinition, seed_value: int, players: int = 1) -> BiomeMap:
	return BiomeGenerator.generate(definition, _biome.content, _biome.shapes, _sim(seed_value), players)


## The maps of `style` alone over SEEDS seeds, each checked against every rule; returns them.
func _maps_of(style: MapStyle) -> Array[BiomeMap]:
	var rules: MapRules = MadeUpBiome.rules([style] as Array[MapStyle])
	var definition: RunDefinition = MadeUpBiome.run(rules)
	var maps: Array[BiomeMap] = []
	var failed: int = 0
	for seed_value in SEEDS:
		var map: BiomeMap = _map(definition, seed_value)
		if not map.is_made():
			failed += 1
			check(false, "%s, seed %d: no map: %s" % [style.id, seed_value, "\n".join(map.not_made)])
			continue
		var problems: PackedStringArray = map.problems(_biome.shapes) + BiomeGenerator.rule_problems(map, rules, _biome.content, _biome.shapes)
		var left: int = BiomeGenerator.joins_left(map, rules, _biome.content, _biome.shapes)
		if left > 0:
			problems.append("%d pairs of doorways a walkway could join left unjoined" % left)
		if not problems.is_empty():
			failed += 1
			check(false, "%s, seed %d: %s" % [style.id, seed_value, "\n".join(problems)])
		maps.append(map)
	check_equal(failed, 0, "every seed of %s makes a sound map" % style.id)
	return maps


func _deepest(map: BiomeMap) -> int:
	return map.room_kinds.find(&"boss")


func _bridges_of(map: BiomeMap, room: int) -> int:
	var count: int = 0
	for bridge in map.bridges():
		if map.end_room(bridge, 0) == room or map.end_room(bridge, 1) == room:
			count += 1
	return count


# --- Every style, many seeds -------------------------------------------------------------------

func test_the_long_style_makes_sound_maps() -> void:
	_sound_maps(MadeUpBiome.four_styles()[0])


func test_the_branching_style_makes_sound_maps() -> void:
	_sound_maps(MadeUpBiome.four_styles()[1])


func test_the_loop_style_makes_sound_maps() -> void:
	_sound_maps(MadeUpBiome.four_styles()[2])


func test_the_hub_style_makes_sound_maps() -> void:
	_sound_maps(MadeUpBiome.four_styles()[3])


## Every seed of `style` a sound map with the boss deepest and 4 fights on every way to it.
func _sound_maps(style: MapStyle) -> void:
	for map: BiomeMap in _maps_of(style):
		var boss: int = _deepest(map)
		check(boss > 0, "%s: a boss" % style.id)
		for room in map.rooms():
			if room != boss and map.depths[room] >= map.depths[boss]:
				check(false, "%s: room %d as deep as the boss" % [style.id, room])
		check(BiomeGenerator.fights_on_way(map, _biome.content, boss) >= 4, "%s: 4 fights on every way to the boss" % style.id)
		check_equal(map.style, style.id, "the map says its style")
		check_equal(map.room_kinds[0], &"start", "room 0 is the start room")
		var past_start: int = map.rooms() - 1
		check(past_start >= 8 and past_start <= 12, "%s: 8 to 12 rooms past the start room (%d)" % [style.id, past_start])


func test_the_fixed_kinds_are_always_there_and_the_chance_kinds_now_and_then() -> void:
	var definition: RunDefinition = MadeUpBiome.run()
	var with_fountain: int = 0
	var with_treasure: int = 0
	var two_secrets: int = 0
	for seed_value in SEEDS:
		var map: BiomeMap = _map(definition, seed_value)
		var count: Dictionary = {}
		for kind: StringName in map.room_kinds:
			count[kind] = int(count.get(kind, 0)) + 1
		check_equal(int(count.get(&"boss", 0)), 1, "one boss")
		check_equal(int(count.get(&"reward", 0)), 1, "a reward room")
		check_equal(int(count.get(&"shop", 0)), 1, "a shop")
		check(int(count.get(&"secret", 0)) in [1, 2], "one or two secret rooms")
		check(int(count.get(&"fight", 0)) + int(count.get(&"challenge", 0)) >= 4, "four fights at least")
		with_fountain += int(count.get(&"fountain", 0))
		with_treasure += int(count.get(&"treasure", 0))
		two_secrets += 1 if int(count.get(&"secret", 0)) == 2 else 0
		for room in map.rooms():
			if map.room_kinds[room] in [&"secret", &"treasure", &"boss"]:
				check_equal(_bridges_of(map, room), 1, "a dead end has one bridge")
	for counted: Array in [["a fountain", with_fountain], ["a treasure room", with_treasure], ["a second secret", two_secrets]]:
		check(counted[1] > SEEDS / 5 and counted[1] < SEEDS * 4 / 5, "%s by chance: %d of %d maps" % [counted[0], counted[1], SEEDS])


## The cellar's templates nearly always suffice for its rooms: a template repeats seldom (where a
## kind's few templates all stand as another kind's rooms: the challenge room's two are fights too),
## and then only as decision 11 lets it (`rule_problems`).
func test_a_template_stands_once_and_every_mirroring_is_placed() -> void:
	var mirrors: Dictionary = {}
	var rules: MapRules = MadeUpBiome.rules()
	var with_repeats: int = 0
	for seed_value in SEEDS:
		var map: BiomeMap = _map(MadeUpBiome.run(rules), seed_value)
		var seen: Dictionary = {}
		var repeats: bool = false
		for room in range(1, map.rooms()):
			repeats = repeats or seen.has(map.room_templates[room])
			seen[map.room_templates[room]] = true
		if repeats:
			with_repeats += 1
			check_equal(BiomeGenerator.rule_problems(map, rules, _biome.content, _biome.shapes), PackedStringArray(), "seed %d: its repeat keeps decision 11" % seed_value)
		for mirror: int in map.room_mirrors:
			mirrors[mirror] = true
		for mirror: int in map.bridge_mirrors:
			mirrors[mirror] = true
	check_equal(mirrors.size(), 4, "rooms are placed in all four mirrorings")
	check(with_repeats * 20 < SEEDS, "a repeat is rare where the templates nearly suffice: %d of %d maps" % [with_repeats, SEEDS])


# --- Layouts that repeat (decision 11, open-world OW1) ------------------------------------------

## Seeds of each biome whose map is pinned (`_map_hash`): made before layouts could repeat.
const PINNED_SEEDS: Array[int] = [0, 1, 2, 3, 5, 8, 13, 21, 34, 55]
## The crypt's templates CRYPT_HASHES were made from: every crypt room before open-world OW3 added
## more (the orchestrator, 2026-12-10), so a new room never pins the maps again.
const PINNED_CRYPT: Array[StringName] = [
	&"arena_01", &"arena_02", &"arena_03", &"arena_04", &"arena_05", &"arena_06", &"arena_07",
	&"arena_08", &"arena_09", &"arena_10", &"arena_11", &"arena_12", &"arena_13", &"arena_14",
	&"arena_15", &"arena_16", &"boss_broom", &"crypt_bridge", &"crypt_bridge_192", &"crypt_bridge_64",
	&"crypt_bridge_96", &"crypt_bridge_v128", &"crypt_bridge_v192", &"crypt_bridge_v64",
	&"crypt_bridge_v96", &"crypt_challenge", &"crypt_corner_256x384", &"crypt_corner_320",
	&"crypt_corner_384x256", &"crypt_fountain", &"crypt_lair", &"crypt_seam", &"crypt_seam_v",
	&"crypt_secret_a", &"crypt_secret_b", &"crypt_shop", &"crypt_spellmerger", &"crypt_start",
	&"crypt_treasure", &"crypt_treasure_b", &"crypt_treasure_c",
]
## The crypt's maps of PINNED_SEEDS (one player), so pinned runs (bench/pinned_run.gd) and replays
## keep their maps. Made from the crypt's templates of PINNED_CRYPT alone (`_pinned_crypt`), so a crypt
## room or enemy added later changes none of them. Pinned again by open-world OW2 (decision 10: 20 to 28 rooms,
## 5 fights on the way, the off-way kinds, the styles' shorter ways), whose rules make new maps of
## every seed; again 2026-12-15 (the boss's hall's three doorways, the world's main joins leaving it);
## again 2026-12-16 (meta progression MP5c: the Rune Hollow's line in the kind table, one to three a
## biome in arena 10's and 15's templates).
const CRYPT_HASHES: PackedStringArray = [
	"954e37d69f78edbe115d3381cb03f426",
	"6fec7b75dafa48f94ee0f2720bcf1bb2",
	"83053e8f8c6e8dce27a477a9b2b3133a",
	"132995bf110e75cd16ace3487bf11085",
	"b6879eee2b32638fff2ddc288eee9b53",
	"a2e4c6cf7363148b5a04f5beade66c93",
	"7589be8b1d6cad2960efb536fb8888e3",
	"0468330b98d205f81a11ee0fdf90c8ca",
	"360bd44dd37cfbc6f7768d27da8a987a",
	"953078ba205f6589596bbc8159e42708",
]
## The cellar's (MadeUpBiome.run()), likewise.
const CELLAR_HASHES: PackedStringArray = [
	"24d7133ebc35d3bd4302a49d8186b7d7",
	"f1ea10e265d82399c4ffb5a0fb352502",
	"c966b9f9cbe5521cc335a46f9a3f4d33",
	"e01e1a12b686e400121817482b09d4df",
	"a3f09bb4c541975531cef2210d96bc81",
	"81e3af212723bd74bf8f3f714d30f428",
	"bc871f41d8ee3d52130a938041099acc",
	"42674d8b6fbc9f261baec823e8e8ddc1",
	"cc2c71b8487e6bc626399bcad437334c",
	"9ecf2d53af31bfae5446e2ac1638f55f",
]


## Everything a map holds, rooms, bridges, runes, depths and fill, as one hash.
static func _map_hash(map: BiomeMap) -> String:
	var parts: Array = [map.biome, map.style, map.room_templates, map.room_places, map.room_mirrors, map.room_kinds, map.bridge_templates, map.bridge_places, map.bridge_mirrors, map.bridge_ends, map.rune_ends, map.depths, map.room_scales, map.room_levels, map.room_enemy_ends, map.room_enemies, map.room_elites]
	return var_to_str(parts).md5_text()


func test_a_biome_whose_templates_suffice_makes_the_maps_it_made() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt: RunDefinition = WorldHashes.pinned_run(registry.get_resource(&"runs", &"crypt") as RunDefinition)
	var content: RunContent = _pinned_crypt(registry.run_content())
	var shapes: Dictionary = _pinned_shapes(registry.run_shapes(crypt))
	var crypt_hashes := PackedStringArray()
	var cellar_hashes := PackedStringArray()
	for seed_value: int in PINNED_SEEDS:
		crypt_hashes.append(_map_hash(BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))))
		cellar_hashes.append(_map_hash(_map(MadeUpBiome.run(), seed_value)))
	check_equal(crypt_hashes, CRYPT_HASHES, "the crypt's pinned seeds make the maps they made")
	check_equal(cellar_hashes, CELLAR_HASHES, "the cellar's pinned seeds make the maps they made")


## `content` with only the crypt's templates of PINNED_CRYPT (every other biome's rooms kept) and the
## enemies pinned with the worlds (`WorldHashes.pin_foes`).
static func _pinned_crypt(content: RunContent) -> RunContent:
	var kept: Array[RoomBase] = []
	for room: RoomBase in content.rooms:
		if room.biome != &"crypt" or PINNED_CRYPT.has(room.id):
			kept.append(room)
	content.rooms = kept
	return WorldHashes.pin_foes(content)


## The crypt's shapes of PINNED_CRYPT alone, in their order.
static func _pinned_shapes(shapes: Dictionary) -> Dictionary:
	var kept: Dictionary = {}
	for id: StringName in shapes:
		if PINNED_CRYPT.has(id):
			kept[id] = shapes[id]
	return kept


## Seeds the biome of few templates is generated from.
const FEW_SEEDS: int = 120

## The cellar with few templates: five fights (one also the challenge room's; the way needs four),
## one secret room for up to two, and one of every other kind, for 8 to 12 rooms, so most maps need repeats.
static func _few_templates() -> MadeUpBiome:
	var keep: Array[StringName] = [&"porch", &"hall_a", &"hall_b", &"hall_d", &"hall_e", &"throne_a", &"altar_a", &"stall_a", &"nook_c", &"well", &"vault", &"hall_m"]
	var rows: Array = []
	for row: Array in MadeUpBiome.ROOMS:
		if keep.has(row[0]):
			rows.append(row)
	return MadeUpBiome.new(rows)


## Over many seeds of every style, a biome of few templates is always made, sound by every rule, and
## keeps decision 11 as checked here on its own: a template repeats only once every template hosting
## the room's kind (with the sockets its joins need) stands in a room before it, only in a mirroring
## it has not had, and never joined to a room of its own template.
func test_a_biome_of_few_templates_repeats_them_mirrored_never_side_by_side() -> void:
	var few: MadeUpBiome = _few_templates()
	var rules: MapRules = MadeUpBiome.rules()
	var definition: RunDefinition = MadeUpBiome.run(rules)
	check_equal(definition.biome_problems(few.content, few.shapes), PackedStringArray(), "the validator takes the biome of few templates")
	var repeats: int = 0
	var maps_with_repeats: int = 0
	var not_made: int = 0
	for seed_value in FEW_SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(definition, few.content, few.shapes, _sim(seed_value))
		if not map.is_made():
			not_made += 1
			check(false, "seed %d: no map: %s" % [seed_value, "\n".join(map.not_made)])
			continue
		check_equal(map.problems(few.shapes) + BiomeGenerator.rule_problems(map, rules, few.content, few.shapes), PackedStringArray(), "seed %d: sound" % seed_value)
		var had: Dictionary = {}  # template -> the mirrorings it has had
		var repeated: int = 0
		for room in range(1, map.rooms()):
			var template: StringName = map.room_templates[room]
			if had.has(template):
				repeated += 1
				check(not (had[template] as Array).has(map.room_mirrors[room]), "seed %d: room %d repeats %s in a mirroring it has not had" % [seed_value, room, template])
				for host: RoomBase in rules.biome_templates(few.content, few.shapes, map.room_kinds[room], mini(2, map.joins_of(room))):
					check(had.has(host.id), "seed %d: room %d repeats %s only once %s stands too" % [seed_value, room, template, host.id])
			(had.get_or_add(template, []) as Array).append(map.room_mirrors[room])
			for other: int in map.neighbours(room):
				check(map.room_templates[other] != template, "seed %d: rooms %d and %d joined, both %s" % [seed_value, room, other, template])
		repeats += repeated
		maps_with_repeats += 1 if repeated > 0 else 0
	check_equal(not_made, 0, "never a map not made for want of templates")
	check(maps_with_repeats > FEW_SEEDS / 2, "most maps of few templates repeat one: %d of %d (%d repeats)" % [maps_with_repeats, FEW_SEEDS, repeats])


## Upright rooms (`RoomBase.upright`) are laid as drawn or mirrored across alone, so they stand twice in a biome at most;
## a biome whose rooms all are is made all the same, and the validator counts them so.
func test_upright_rooms_are_never_laid_upside_down() -> void:
	var few: MadeUpBiome = _few_templates()
	var rules: MapRules = MadeUpBiome.rules()
	var definition: RunDefinition = MadeUpBiome.run(rules)
	var across: int = 0
	for id: StringName in few.shapes:
		(few.shapes[id] as PieceShape).upright = not (few.shapes[id] as PieceShape).walkway
	check_equal(definition.biome_problems(few.content, few.shapes), PackedStringArray(), "enough of them")
	for seed_value in FEW_SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(definition, few.content, few.shapes, _sim(seed_value))
		check(map.is_made(), "seed %d: no map: %s" % [seed_value, "\n".join(map.not_made)])
		check_equal(map.problems(few.shapes) + BiomeGenerator.rule_problems(map, rules, few.content, few.shapes), PackedStringArray(), "seed %d: sound" % seed_value)
		for room in map.rooms():
			check(map.room_mirrors[room] & PieceShape.MIRROR_Y == 0, "seed %d: room %d stands upright" % [seed_value, room])
			across += map.room_mirrors[room]
		if seed_value == 0:
			map.room_mirrors[1] = PieceShape.MIRROR_Y
			check("\n".join(map.problems(few.shapes)).contains("upright and laid mirrored up and down"), "one laid upside down is named")
	check(across > 0, "some mirrored across")
	var hosts: Array[RoomBase] = rules.biome_templates(few.content, few.shapes, &"fight", 1)
	check_equal(MapRules.most_laid(hosts, few.shapes), hosts.size() * 2, "each stands twice at most")
	rules.rooms_min = few.content.rooms.filter(func(room: RoomBase) -> bool: return not room.walkway).size() * 2 + 1
	rules.rooms_max = rules.rooms_min
	var found: String = "\n".join(definition.biome_problems(few.content, few.shapes))
	check(found.contains("too few for rooms_min"), "too few to fill a biome of more: %s" % found)


## The rule check names each break of decision 11: a repeat while a template was free, a repeat in a
## mirroring had, and two neighbours alike.
func test_the_rule_check_names_a_repeat_out_of_turn() -> void:
	var rules: MapRules = MadeUpBiome.rules()
	var made: BiomeMap = _map(MadeUpBiome.run(rules), 5)
	# The cellar's maps hold no repeat: its fight templates outnumber its fights.
	var fights: Array[int] = []
	for room in made.rooms():
		if made.room_kinds[room] == &"fight":
			fights.append(room)
	var a: int = fights[0]
	var apart: int = -1
	var beside: int = -1
	for room: int in fights:
		if room == a:
			continue
		if made.neighbours(a).has(room):
			beside = room
		elif apart < 0:
			apart = room
	check(apart > 0 and beside > 0, "two fights, one joined to the first and one not")
	var mirror: int = (made.room_mirrors[a] + 1) % 4
	_breaks(made, rules, func(map: BiomeMap) -> void:
		map.room_templates[apart] = map.room_templates[a]
		map.room_mirrors[apart] = mirror, "every template once before a repeat")
	_breaks(made, rules, func(map: BiomeMap) -> void:
		map.room_templates[apart] = map.room_templates[a]
		map.room_mirrors[apart] = map.room_mirrors[a], "a template repeats only in a mirroring it has not had")
	_breaks(made, rules, func(map: BiomeMap) -> void:
		map.room_templates[beside] = map.room_templates[a]
		map.room_mirrors[beside] = mirror, "never two neighbours alike")
	# A repeat by the rules (every fight template held, a new mirroring, apart) is named by none.
	var few: MadeUpBiome = _few_templates()
	for seed_value in FEW_SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(MadeUpBiome.run(rules), few.content, few.shapes, _sim(seed_value))
		var seen: Dictionary = {}
		for room in range(1, map.rooms()):
			if seen.has(map.room_templates[room]):
				check_equal(BiomeGenerator.rule_problems(map, rules, few.content, few.shapes), PackedStringArray(), "seed %d: a repeat by the rules names nothing" % seed_value)
				return
			seen[map.room_templates[room]] = true
	check(false, "a map of few templates with a repeat")


func test_the_styles_differ_as_their_weights_say() -> void:
	var boss_depth: Dictionary = {}
	var loops: Dictionary = {}
	var hub: Dictionary = {}
	for style: MapStyle in MadeUpBiome.four_styles():
		var definition: RunDefinition = MadeUpBiome.run(MadeUpBiome.rules([style] as Array[MapStyle]))
		var depth: int = 0
		var looped: int = 0
		var widest: int = 0
		for seed_value in 60:
			var map: BiomeMap = _map(definition, seed_value)
			depth += map.depths[_deepest(map)]
			looped += 1 if map.bridges() >= map.rooms() else 0
			var most: int = 0
			for room in map.rooms():
				most = maxi(most, _bridges_of(map, room))
			widest += most
		boss_depth[style.id] = depth
		loops[style.id] = looped
		hub[style.id] = widest
	# A way of at least fights_on_way + 1 rooms: the branching and hub maps' ways are both near it.
	check(boss_depth[&"long"] > boss_depth[&"branching"] and boss_depth[&"long"] > boss_depth[&"hub"] and boss_depth[&"branching"] >= boss_depth[&"hub"], "the long map's boss stands deepest: %s" % boss_depth)
	# The others close no loop of their own, only the extra entrances where two doorways line up a
	# walkway apart (step 5b, the owner, 2026-11-20): now and then.
	check(loops[&"loop"] > 20 and loops[&"long"] * 4 < loops[&"loop"] and loops[&"branching"] * 4 < loops[&"loop"] and loops[&"hub"] * 4 < loops[&"loop"], "the loop style closes loops where the shapes leave room for one (%d of 60 maps), the others only where doorways line up: %s" % [loops[&"loop"], loops])
	check(hub[&"hub"] > hub[&"long"] and hub[&"hub"] > hub[&"branching"], "the hub's busiest room has the most bridges: %s" % hub)


func test_the_same_seed_is_the_same_map() -> void:
	var definition: RunDefinition = MadeUpBiome.run()
	var first: BiomeMap = _map(definition, 7)
	check(first.same_as(_map(definition, 7)), "seed 7 twice")
	check(first.same_as(BiomeGenerator.generate(definition, MadeUpBiome.new().content, MadeUpBiome.new().shapes, _sim(7))), "and with the content gathered again")
	var differ: int = 0
	for seed_value in range(8, 28):
		differ += 0 if _map(definition, seed_value).same_as(first) else 1
	check_equal(differ, 20, "other seeds, other maps")


# --- The fill ----------------------------------------------------------------------------------

func test_each_room_is_filled_by_its_kind_and_scaled_by_its_depth_and_players() -> void:
	var definition: RunDefinition = MadeUpBiome.run()
	var rules: MapRules = definition.biomes[0]
	for seed_value in 40:
		var map: BiomeMap = _map(definition, seed_value, 1 + seed_value % 4)
		check_equal(map.problems(_biome.shapes), PackedStringArray(), "a sound map, its fill too")
		for room in map.rooms():
			var scale: float = definition.biome_room_scale(rules, map.depths[room], 1 + seed_value % 4)
			check(absf(map.room_scales[room] - scale) < 0.0001, "room %d scaled by its depth and the players (%s, %s)" % [room, map.room_scales[room], scale])
			var enemies: Array[StringName] = map.enemies_of(room)
			match map.room_kinds[room]:
				&"fight", &"challenge":
					check(not enemies.is_empty(), "a fight has enemies")
					var cost: int = 0
					for id: StringName in enemies:
						var enemy: EnemyBase = _enemy(id)
						check(enemy != null and not enemy.boss and enemy.min_depth <= map.depths[room], "%s fights at depth %d" % [id, map.depths[room]])
						cost += enemy.cost if enemy != null else 0
					check(cost <= RunScaling.scaled_budget(rules.room_budget, scale) + 10, "within its budget (the first may cost more)")
				&"boss":
					check_equal(enemies, [&"king"] as Array[StringName], "the boss's room its boss")
				_:
					check(enemies.is_empty(), "a %s has no enemies" % map.room_kinds[room])
	check(definition.biome_room_scale(rules, 8, 1) == 2.0 and definition.biome_room_scale(rules, 11, 1) == 2.0, "the scaling reaches its end at scale_depth and keeps it")
	check(definition.biome_room_scale(rules, 0, 4) == 1.5, "four players at the start")
	var map_one: BiomeMap = _map(definition, 3, 1)
	var map_four: BiomeMap = _map(definition, 3, 4)
	check_equal(map_four.room_templates, map_one.room_templates, "the same rooms for any number of players")


## An enemy's aim sharpens by depth only (the owner, 2026-11-19): each room's depth level is its
## scale with one player, the same for one player as for four, while the scale itself grows.
func test_the_depth_level_is_the_same_for_any_number_of_players() -> void:
	var definition: RunDefinition = MadeUpBiome.run()
	var rules: MapRules = definition.biomes[0]
	var map_one: BiomeMap = _map(definition, 3, 1)
	var map_four: BiomeMap = _map(definition, 3, 4)
	check_equal(map_one.room_levels.size(), map_one.rooms(), "every room has its depth level")
	check_equal(map_four.room_levels, map_one.room_levels, "one player or four: the same depth levels")
	check(map_four.room_scales != map_one.room_scales, "while four players scale the rooms more")
	var deeper: bool = false
	for room in map_one.rooms():
		check(absf(map_one.level_of(room) - definition.biome_room_scale(rules, map_one.depths[room], 1)) < 0.0001, "room %d: its scale with one player" % room)
		deeper = deeper or map_one.level_of(room) > map_one.level_of(0)
	check(deeper, "a deeper room has a higher level")
	check(map_one.copy().same_as(map_one), "a copy keeps the levels")
	var other: BiomeMap = map_one.copy()
	other.room_levels[0] += 1.0
	check(not other.same_as(map_one), "and they are compared")


func _enemy(id: StringName) -> EnemyBase:
	for enemy: EnemyBase in _biome.content.enemies:
		if enemy.id == id:
			return enemy
	return null


# --- The rules' numbers and their changes ------------------------------------------------------

func test_the_counts_follow_the_rules_and_their_changes() -> void:
	var definition: RunDefinition = MadeUpBiome.run()
	definition.changes = [
		RunRuleChange.make(&"more_rooms", RunRuleChange.Target.ROOMS_MIN, 11.0, RunRuleChange.How.SET, MadeUpBiome.BIOME),
		RunRuleChange.make(&"more_rooms", RunRuleChange.Target.ROOMS_MAX, 12.0, RunRuleChange.How.SET, MadeUpBiome.BIOME),
		RunRuleChange.make(&"fountains", RunRuleChange.Target.KIND_LEAST, 1.0, RunRuleChange.How.SET, MadeUpBiome.BIOME, &"fountain"),
		RunRuleChange.make(&"only_long", RunRuleChange.Target.STYLE_WEIGHT, 0.01, RunRuleChange.How.SET, MadeUpBiome.BIOME, &"", &"hub"),
		RunRuleChange.make(&"more_fights", RunRuleChange.Target.FIGHTS_ON_WAY, 1.0, RunRuleChange.How.ADD, MadeUpBiome.BIOME),
		RunRuleChange.make(&"more_fights", RunRuleChange.Target.KIND_LEAST, 1.0, RunRuleChange.How.ADD, MadeUpBiome.BIOME, &"fight"),
		RunRuleChange.make(&"steep", RunRuleChange.Target.SCALE_DEPTH, 4.0, RunRuleChange.How.SET, MadeUpBiome.BIOME),
		RunRuleChange.make(&"more_secrets", RunRuleChange.Target.KIND_CHANCE, 1.0, RunRuleChange.How.SET, MadeUpBiome.BIOME, &"secret"),
	] as Array[RunRuleChange]
	check_equal(definition.biome_problems(_biome.content, _biome.shapes), PackedStringArray(), "the changes keep a map makeable")
	var changed: RunDefinition = definition.changed_by(RunUnlocks.of([&"more_rooms", &"fountains", &"more_fights", &"steep", &"more_secrets"] as Array[StringName]))
	var rules: MapRules = changed.biomes[0]
	check(rules.rooms_min == 11 and rules.fights_on_way == 5 and rules.scale_depth == 4, "the numbers changed")
	check(definition.biomes[0].rooms_min == 8, "never the definition's own")
	for seed_value in 40:
		var map: BiomeMap = _map(changed, seed_value)
		check_equal(BiomeGenerator.rule_problems(map, rules, _biome.content, _biome.shapes), PackedStringArray(), "seed %d keeps the changed rules" % seed_value)
		check(map.rooms() - 1 >= 11, "11 rooms at least")
		check(map.room_kinds.has(&"fountain"), "a fountain in every map")
		check_equal(map.room_kinds.count(&"secret"), 2, "two secret rooms")
		check(BiomeGenerator.fights_on_way(map, _biome.content, _deepest(map)) >= 5, "five fights on the way")
	var styled: RunDefinition = definition.changed_by(RunUnlocks.of([&"only_long"] as Array[StringName]))
	check_equal(styled.biomes[0].styles[3].weight, 0.01, "a style's weight changed")
	check_equal(definition.biomes[0].styles[3].weight, 1.0, "never the definition's own style")
	var bad: RunRuleChange = RunRuleChange.make(&"nothing", RunRuleChange.Target.STYLE_WEIGHT, 2.0, RunRuleChange.How.SET, MadeUpBiome.BIOME, &"", &"spiral")
	check("no map style 'spiral'" in "\n".join(bad.problems(definition.biomes, "cellar_run")), "a style the biome has not is named")
	var lost: RunRuleChange = RunRuleChange.make(&"nothing", RunRuleChange.Target.STYLE_WEIGHT, 2.0)
	check("names no style" in "\n".join(lost.problems(definition.biomes, "cellar_run")), "a style target naming none is named")


# --- The validator -----------------------------------------------------------------------------

func _named(definition: RunDefinition, content: RunContent, shapes: Dictionary, says: String) -> void:
	var map: BiomeMap = BiomeGenerator.generate(definition, content, shapes, _sim(1))
	var why: String = "\n".join(map.not_made)
	check(not map.is_made() and says in why, "named: %s (got: %s)" % [says, why])


func test_the_validator_names_a_run_whose_content_makes_no_map() -> void:
	var no_throne: Array = []
	for row: Array in MadeUpBiome.ROOMS:
		if not (&"boss" in row[1]):
			no_throne.append(row)
	var without := MadeUpBiome.new(no_throne)
	_named(MadeUpBiome.run(), without.content, without.shapes, "kinds stand deepest")
	var rules: MapRules = MadeUpBiome.rules()
	rules.kinds[0].least = 2
	_named(MadeUpBiome.run(rules), _biome.content, _biome.shapes, "fewer than the 4 on the way")
	# Open-world OW1's repeats (decision 11): more rooms than templates is no problem, only fewer than
	# a template once in each of its four mirrorings: seven templates hold 28 rooms at most.
	rules = MadeUpBiome.rules()
	rules.rooms_min = 30
	rules.rooms_max = 30
	check(not " ".join(MadeUpBiome.run(rules).biome_problems(_biome.content, _biome.shapes)).contains("rooms_min"), "30 rooms of fewer templates: repeats fill them")
	var seven: Array = []
	for row: Array in MadeUpBiome.ROOMS:
		if row[0] in [&"porch", &"hall_a", &"hall_b", &"throne_a", &"altar_a", &"stall_a", &"nook_a"]:
			seven.append(row)
	var few := MadeUpBiome.new(seven)
	_named(MadeUpBiome.run(rules), few.content, few.shapes, "too few for rooms_min 30")
	rules = MadeUpBiome.rules()
	rules.styles = [] as Array[MapStyle]
	_named(MadeUpBiome.run(rules), _biome.content, _biome.shapes, "no map styles")
	var no_bridges: Dictionary = {}
	for id: StringName in _biome.shapes:
		if not (_biome.shapes[id] as PieceShape).walkway:
			no_bridges[id] = _biome.shapes[id]
	_named(MadeUpBiome.run(), _biome.content, no_bridges, "nothing bridges its rooms")
	# Every room's sockets face north and south, and only the bridges across are left: no bridge meets
	# a socket in any mirroring, which only placing finds.
	var upright: Array = []
	for row: Array in MadeUpBiome.ROOMS:
		upright.append([row[0], row[1], row[2], MadeUpBiome.N | MadeUpBiome.S])
	var up := MadeUpBiome.new(upright)
	var across: Dictionary = {}
	for id: StringName in up.shapes:
		if not String(id).begins_with("plank_down"):
			across[id] = up.shapes[id]
	check_equal(MadeUpBiome.run().biome_problems(up.content, across), PackedStringArray(), "nothing the rules can tell")
	_named(MadeUpBiome.run(), up.content, across, "no map after %d tries" % BiomeGenerator.ATTEMPTS)
	# One fight template with two sockets: the way's 4 fights need two at least (never two neighbours
	# alike; open-world OW1's repeats, so not one for each).
	var one_hall: Array = []
	for row: Array in MadeUpBiome.ROOMS:
		var sockets: int = row[3]
		if &"fight" in row[1] and row[0] != &"hall_a":
			sockets = MadeUpBiome.N
		one_hall.append([row[0], row[1], row[2], sockets])
	var single := MadeUpBiome.new(one_hall)
	_named(MadeUpBiome.run(), single.content, single.shapes, "too few for the 4 fights on the way")
	# A boss that fights only deeper than the way's shallowest end.
	var deep := MadeUpBiome.new()
	for enemy: EnemyBase in deep.content.enemies:
		if enemy.boss:
			enemy.min_depth = 11
	_named(MadeUpBiome.run(), deep.content, deep.shapes, "no boss fights in cellar by depth 5")
	var chance_line: MapRules = MadeUpBiome.rules()
	chance_line.kinds[0].chance = 0.5
	_named(MadeUpBiome.run(chance_line), _biome.content, _biome.shapes, "its chance does nothing")
	var map: BiomeMap = BiomeGenerator.generate(null, _biome.content, _biome.shapes, _sim(1))
	check(not map.is_made() and "No run definition" in "\n".join(map.not_made), "no definition")


## The crypt's own run is makeable since CB8 (its rooms given sockets, a start room and walkways of
## several lengths): the validator names nothing, and every seed makes a sound map by its rules, of
## the crypt's own templates, each once, the boss's deepest at the way's end.
func test_the_crypt_is_made() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	check_equal(crypt.biome_problems(content, shapes), PackedStringArray(), "the validator names the crypt makeable")
	var rules: MapRules = crypt.biomes[0]
	check(rules.fights_on_way == 5 and rules.styles.size() == 4, "the crypt's fights on the way (open-world OW2: 5) and styles are decisions 4's and 5's")
	# Connected biomes CB11: decision 1's fixed kinds are back; the owner, 2026-11-19: more rooms,
	# 12 to 16 (a scale depth of 8); 2026-12-08, with the short bridges: "we can just have more
	# rooms", 14 to 18; open-world OW2 (decision 10): 20 to 28, a direct way or many side rooms.
	check(rules.rooms_min == 20 and rules.rooms_max == 28 and rules.scale_depth == 8, "20 to 28 rooms and a scale depth of 8")
	var least: Dictionary = {}
	for rule: KindRule in rules.kinds:
		least[rule.kind] = rule.least
	check(least.get(&"spellmerger", 0) == 1 and least.get(&"shop", 0) == 1 and least.get(&"secret", 0) == 1 and least.get(&"fight", 0) == 5 and least.get(&"boss", 0) == 1, "decision 1's fixed kinds, the reward room's place the Spellmerger's (RL6b): a Spellmerger, a shop, a secret room, 5 fights (OW2) and the boss: %s" % [least])
	check(not least.has(&"reward"), "the reward room is out of the kind table (RL6b)")
	var styles: Dictionary = {}
	var chance_kinds: Dictionary = {}
	var elites: int = 0
	var treasures: int = 0
	for seed_value in 24:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		check(map.is_made(), "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
		if not map.is_made():
			continue
		check_equal(map.problems(shapes) + BiomeGenerator.rule_problems(map, rules, content, shapes), PackedStringArray(), "seed %d: sound" % seed_value)
		check_equal(map.room_kinds[0], &"start", "seed %d: the start room first" % seed_value)
		check(map.room_kinds.has(&"boss"), "seed %d: the boss stands" % seed_value)
		# Its puzzle rooms and the Magician's come on top of the count (`KindRule.on_top`).
		var counted: int = map.rooms() - _on_top(map, rules)
		check(counted >= rules.rooms_min + 1 and counted <= rules.rooms_max + 1, "seed %d: %d rooms and the start room, past those on top" % [seed_value, counted - 1])
		for kind: StringName in [&"spellmerger", &"shop"]:
			check(map.room_kinds.has(kind), "seed %d: a %s room (a fixed kind)" % [seed_value, kind])
		# A mini boss's lair may stand in a secret room's place (the owner, 2026-12-08; test_lair.gd).
		check(map.room_kinds.has(&"secret") or map.room_kinds.has(&"lair"), "seed %d: a secret room or the lair in its place (a fixed kind)" % seed_value)
		check_equal(map.room_kinds.count(&"shop"), 1, "seed %d: exactly one shop" % seed_value)
		check(map.room_kinds.count(&"fight") >= 5, "seed %d: five fights at least" % seed_value)
		for kind: StringName in [&"fountain", &"treasure", &"challenge"]:
			if map.room_kinds.has(kind):
				chance_kinds[kind] = true
		if map.room_kinds.count(&"secret") == 2:
			chance_kinds[&"second secret"] = true
		if map.room_kinds.has(&"treasure"):
			treasures += 1
		for room in map.rooms():
			for card: StringName in map.elites_of(room):
				if card != &"":
					check(rules.elite_cards.has(card), "seed %d: an elite's card is of the biome's list" % seed_value)
					elites += 1
			if map.room_kinds[room] == &"challenge":
				check(not map.enemies_of(room).is_empty() and not map.elites_of(room).has(&""), "seed %d: a challenge room's enemies are all elites" % seed_value)
		styles[map.style] = true
	check(styles.size() > 1, "more than one style rolled: %s" % [styles.keys()])
	check(chance_kinds.size() == 4, "every chance kind stands now and then (a fountain, a treasure room, a challenge room, a second secret): %s" % [chance_kinds.keys()])
	check(elites > 0, "fight rooms past the elites' depth hold elites now and then")
	# The owner, 2026-11-19: a treasure room (and its key) in about 9 biomes in 10.
	check(treasures >= 18, "a treasure room in most of the crypt's maps (chance 0.9): %d of 24" % treasures)


## How many of `map`'s rooms are of a line of `rules` on top of the room count.
func _on_top(map: BiomeMap, rules: MapRules) -> int:
	var count: int = 0
	for rule: KindRule in rules.kinds:
		if rule.on_top:
			count += map.room_kinds.count(rule.kind)
	return count


## The owner, 2026-11-19: a challenge room rolled always gets its slot within `rooms_max`, the
## treasure rooms filling what is left. With every chance room won and too few slots for all, every
## seed's crypt map holds its challenge room (rolled after the treasure rooms, it was crowded out).
func test_a_challenge_room_takes_its_slot_before_the_treasure_rooms() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := (registry.get_resource(&"runs", &"crypt") as RunDefinition).duplicate(true) as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var rules: MapRules = crypt.biomes[0]
	# Slots short, as the crypt's were at 8 to 12 rooms (20 to 28 now, open-world OW2), one more for
	# its fifth fight on the way.
	rules.rooms_min = 9
	rules.rooms_max = 13
	# The rooms on top of the count (puzzles, the Magician) and the Rune Hollows (meta progression MP5c)
	# came after those short slots: left out here.
	var kinds: Array[KindRule] = []
	for rule: KindRule in rules.kinds:
		if not rule.on_top and rule.kind != &"rune_hollow":
			kinds.append(rule)
	rules.kinds = kinds
	var chance_rooms: int = 0
	var fixed: int = 0
	for rule: KindRule in rules.kinds:
		fixed += rule.least
		if rule.chance > 0.0:
			rule.chance = 1.0
			chance_rooms += rule.max_per_run - rule.least
	check(fixed + chance_rooms > rules.rooms_max, "too few slots for every chance room (%d fixed, %d by chance, %d at most)" % [fixed, chance_rooms, rules.rooms_max])
	var treasures: int = 0
	for seed_value in 12:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		check(map.is_made(), "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
		if not map.is_made():
			continue
		check(map.room_kinds.has(&"challenge"), "seed %d: the challenge room stands" % seed_value)
		check(map.rooms() - 1 <= rules.rooms_max, "seed %d: within rooms_max" % seed_value)
		treasures += map.room_kinds.count(&"treasure")
	check(treasures > 0, "the treasure rooms fill what is left")


## A map generated from the crypt's own rooms (the antechamber as the start, the nave a fight, the
## ossuary court the way's end), laid by the biome world: every seed's shapes keep the rules mirrored,
## and a wizard can cross from the start room's socket onto the first bridge.
func test_a_map_of_the_crypt_s_rooms_is_laid() -> void:
	var world := Fixture.new(root)
	var into := Node2D.new()
	root.add_child(into)
	var registry: Object = world.registry
	var kinds: Array[Resource] = []
	for id: StringName in [&"start", &"fight", &"goal"]:
		var kind := RoomKind.new()
		kind.id = id
		kind.fill = RoomKind.FILL_ENEMIES if id == &"fight" else RoomKind.FILL_NONE
		kinds.append(kind)
	var rooms: Array[Resource] = []
	for pair: Array in [[&"arena_01", &"start"], [&"arena_02", &"fight"], [&"arena_03", &"goal"], [&"crypt_bridge_64", &""]]:
		var room: RoomBase = (registry.call(&"get_resource", &"rooms", pair[0]) as RoomBase).duplicate() as RoomBase
		var hosted: Array[StringName] = []
		if pair[1] != &"":
			hosted.append(pair[1])
		room.kinds = hosted
		rooms.append(room)
	var enemies: Array[Resource] = []
	enemies.assign((registry.call(&"run_content") as RunContent).enemies)
	var content := RunContent.gather(kinds, rooms, enemies)
	var shapes: Dictionary = registry.call(&"piece_shapes", &"crypt")
	var rules := MapRules.new()
	rules.biome = &"crypt"
	rules.rooms_min = 2
	rules.rooms_max = 2
	rules.fights_on_way = 1
	# As the crypt's: wall to wall but for the short bridge (the owner, 2026-12-08).
	rules.room_gap = 0.0
	rules.longest_bridge = 64.0
	rules.styles = [MapStyle.make(&"long", 1.0)] as Array[MapStyle]
	var fight := KindRule.make(&"fight", 0, -2)
	fight.least = 1
	var goal := KindRule.make(&"goal", -1, -1)
	goal.least = 1
	goal.max_per_run = 1
	rules.kinds = [fight, goal] as Array[KindRule]
	var definition := RunDefinition.new()
	definition.id = &"crypt_walk"
	definition.biomes = [rules] as Array[MapRules]
	var mirrors: Dictionary = {}
	for seed_value in 8:
		var map: BiomeMap = BiomeGenerator.generate(definition, content, shapes, _sim(seed_value))
		check(map.is_made(), "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
		check_equal(map.problems(shapes), PackedStringArray(), "seed %d: sound" % seed_value)
		check_equal(map.room_templates, [&"arena_01", &"arena_02", &"arena_03"] as Array[StringName], "the three rooms in a row")
		mirrors[map.room_mirrors[0]] = true
	check(mirrors.size() > 1, "the row placed mirrored")
	var laid: BiomeMap = BiomeGenerator.generate(definition, content, shapes, _sim(3))
	var biome := BiomeWorld.new()
	biome.registry = world.registry
	biome.projectiles = world.projectiles
	check_equal(biome.lay(into, laid), PackedStringArray(), "the generated map is laid")
	check_equal(into.get_child_count(), 5, "three rooms and two bridges")
	var grid: RoomGrid = world.projectiles.grid()
	var start_shape: PieceShape = laid.room_shape(0, shapes)
	# The start room's socket the first bridge meets (the antechamber has two since CB8).
	var socket: int = laid.bridge_ends[1] if laid.bridge_ends[0] == 0 else laid.bridge_ends[3]
	var joint: Vector2 = laid.room_places[0] + start_shape.socket_at[socket]
	check(grid.is_mouth(joint + start_shape.way_of(socket) * 4.0), "a mouth just out from the start room's socket")
	check_equal(biome.room_layout(0).get_meta(PieceShape.GROUND_MIRROR_META), Vector2i(laid.room_mirrors[0] & 1, (laid.room_mirrors[0] >> 1) & 1), "the start room's layout says its mirroring, for the ground")
	world.free_all()
	into.free()


## The rules' check names each rule a made map breaks.
func test_the_rule_check_names_what_a_map_breaks() -> void:
	var rules: MapRules = MadeUpBiome.rules()
	var definition: RunDefinition = MadeUpBiome.run(rules)
	var made: BiomeMap = _map(definition, 5)
	check_equal(BiomeGenerator.rule_problems(made, rules, _biome.content, _biome.shapes), PackedStringArray(), "the map as made is sound")
	var fight: int = made.room_kinds.find(&"fight")
	var boss: int = _deepest(made)
	_breaks(made, rules, func(map: BiomeMap) -> void: map.room_kinds[fight] = &"shop", "does not host its kind")
	_breaks(made, rules, func(map: BiomeMap) -> void: map.room_kinds[0] = &"fight", "not the start room")
	_breaks(made, rules, func(map: BiomeMap) -> void: map.room_templates[boss] = map.room_templates[fight], "every template once before a repeat")
	_breaks(made, rules, func(map: BiomeMap) -> void: map.room_places[fight] = map.room_places[boss] + Vector2(16, 0), "px apart")
	# The boss joined straight to the start room: no longer deepest, and no fights on that way.
	_breaks(made, rules, func(map: BiomeMap) -> void:
		map.add_bridge(MadeUpBiome.BRIDGE_ACROSS, Vector2.ZERO, 0, 0, 0, boss, 0)
		map.work_out_depths(), "the boss stands deepest")
	_breaks(made, rules, func(map: BiomeMap) -> void:
		map.add_bridge(MadeUpBiome.BRIDGE_ACROSS, Vector2.ZERO, 0, 0, 0, boss, 0)
		map.work_out_depths(), "a way to the boss passes 0 fights")
	_breaks(made, rules, func(map: BiomeMap) -> void:
		map.add_bridge(MadeUpBiome.BRIDGE_ACROSS, Vector2.ZERO, 0, boss - 1, 0, boss, 0)
		map.work_out_depths(), "is a dead end, but 2 joins reach it")
	var secret: int = made.room_kinds.find(&"secret")
	# The owner's secret ways (2026-11-20): a rune is a join as a bridge is, and only into a secret room.
	_breaks(made, rules, func(map: BiomeMap) -> void:
		map.add_rune(0, secret)
		map.work_out_depths(), "'secret' is a dead end, but 2 joins reach it")
	_breaks(made, rules, func(map: BiomeMap) -> void:
		map.add_rune(0, fight)
		map.work_out_depths(), "a rune leads only into a secret room")
	_breaks(made, rules, func(map: BiomeMap) -> void: map.room_kinds[secret] = &"boss", "rooms of 'boss'")
	_breaks(made, rules, func(map: BiomeMap) -> void: map.room_kinds[fight] = &"reward", "rooms of 'reward'")
	# A reward room led to from the shop (`not_after`): the first bridge from the way's first room on.
	_breaks(made, rules, func(map: BiomeMap) -> void:
		map.room_kinds[map.room_kinds.find(&"shop")] = &"fight"
		map.room_kinds[map.room_kinds.find(&"reward")] = &"fight"
		map.room_kinds[1] = &"shop"
		map.room_kinds[2] = &"reward", "leads from a 'shop' to a 'reward'")
	var shallow: RunDefinition = MadeUpBiome.run(MadeUpBiome.rules())
	shallow.biomes[0].kinds[4].first_row = 20
	check("a depth its line does not take" in "\n".join(BiomeGenerator.rule_problems(made, shallow.biomes[0], _biome.content, _biome.shapes)), "a room at a depth its line does not take is named")


func _breaks(made: BiomeMap, rules: MapRules, change: Callable, says: String) -> void:
	var map: BiomeMap = made.copy()
	change.call(map)
	var problems: String = "\n".join(BiomeGenerator.rule_problems(map, rules, _biome.content, _biome.shapes))
	check(says in problems, "named: %s (got: %s)" % [says, problems])


## A walkway whose sockets do not face each other (a corner, the owner's answer of 2026-11-19) bridges
## rooms as a straight one does: with corners and only the shortest straight bridges, every seed
## makes a sound map, and the corners are placed in every mirroring.
func test_corner_walkways_bridge_rooms_too() -> void:
	var shapes: Dictionary = {}
	for id: StringName in _biome.shapes:
		var shape: PieceShape = _biome.shapes[id]
		if not shape.walkway or String(id).begins_with("plank_corner") or id == MadeUpBiome.BRIDGE_ACROSS or id == MadeUpBiome.BRIDGE_DOWN:
			shapes[id] = shape
	var rules: MapRules = MadeUpBiome.rules()
	var definition: RunDefinition = MadeUpBiome.run(rules)
	var corners: Dictionary = {}
	for seed_value in 60:
		var map: BiomeMap = BiomeGenerator.generate(definition, _biome.content, shapes, _sim(seed_value))
		check(map.is_made(), "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
		check_equal(map.problems(shapes) + BiomeGenerator.rule_problems(map, rules, _biome.content, shapes), PackedStringArray(), "seed %d: sound" % seed_value)
		for bridge in map.bridges():
			if String(map.bridge_templates[bridge]).begins_with("plank_corner"):
				corners[map.bridge_mirrors[bridge]] = true
	check_equal(corners.size(), 4, "corners placed turning every way: %s" % [corners.keys()])


## The start room alone (`MapRules.start_only`, rooms 0 to 0: a test's pinned room,
## bench/pinned_run.gd; connected biomes CB8): one room, the first template hosting the start
## room's kind, unmirrored at the origin, filled as its kind fills; the same for every seed.
func test_the_start_room_alone_is_one_room_at_the_origin() -> void:
	var rules := MapRules.new()
	rules.biome = MadeUpBiome.BIOME
	rules.rooms_min = 0
	rules.rooms_max = 0
	rules.start_kind = &"fight"
	var definition := RunDefinition.new()
	definition.id = &"cellar_alone"
	definition.biomes = [rules] as Array[MapRules]
	check_equal(definition.biome_problems(_biome.content, _biome.shapes), PackedStringArray(), "sound")
	var first: BiomeMap = BiomeGenerator.generate(definition, _biome.content, _biome.shapes, _sim(1))
	check(first.is_made() and first.rooms() == 1 and first.bridges() == 0, "one room, no bridge")
	if not first.is_made():
		return
	check_equal(first.room_templates[0], rules.biome_templates(_biome.content, _biome.shapes, &"fight", 0)[0].id, "the first template hosting its kind")
	check(first.room_places[0] == Vector2.ZERO and first.room_mirrors[0] == 0, "unmirrored at the origin")
	check(not first.enemies_of(0).is_empty(), "filled with its fight")
	check_equal(first.problems(_biome.shapes), PackedStringArray(), "a sound map")
	check_equal(BiomeGenerator.generate(definition, _biome.content, _biome.shapes, _sim(2)).room_templates, first.room_templates, "the same room for any seed")


## Exactly one shop in every crypt biome (the owner, 2026-11-19), over a sweep of 30 seeds and player
## counts, with its 20 to 28 rooms and the generator's rules kept (the boss deepest, at least 5 fights
## on every way to it, open-world OW2).
func test_every_crypt_biome_has_exactly_one_shop() -> void:
	var registry: Node = root.get_node("Registry")
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var rules: MapRules = crypt.biomes[0]
	var counts: Dictionary = {}
	for seed_value in range(100, 130):
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value), 1 + seed_value % 4)
		check(map.is_made(), "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
		if not map.is_made():
			continue
		check_equal(map.room_kinds.count(&"shop"), 1, "seed %d: exactly one shop" % seed_value)
		# Its puzzle rooms and the Magician's come on top of the count (`KindRule.on_top`).
		var past_start: int = map.rooms() - 1 - _on_top(map, rules)
		check(past_start >= rules.rooms_min and past_start <= rules.rooms_max, "seed %d: %d rooms past the start room and those on top, 20 to 28" % [seed_value, past_start])
		counts[past_start] = true
		var boss: int = map.room_kinds.find(&"boss")
		check(BiomeGenerator.fights_on_way(map, content, boss) >= rules.fights_on_way, "seed %d: 5 fights on every way to the boss" % seed_value)
		check_equal(BiomeGenerator.rule_problems(map, rules, content, shapes), PackedStringArray(), "seed %d: every rule kept" % seed_value)
	check(counts.size() >= 3, "the room count varies over the sweep: %s" % [counts.keys()])


## The crypt's fight rooms with three or four sockets (a way uses two of a room's sockets, so a loop
## needs a third) and, since the short bridges (2026-12-08: one 64 px neck each way, no corner), the
## compact pull's pockets let its loop style close loops: at least two maps in five do, and both
## kinds of walkway (west-east, north-south) carry a way somewhere.
func test_the_crypt_s_loop_style_closes_loops() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var rules := (crypt.biomes[0] as MapRules).duplicate() as MapRules
	var loop: MapStyle = null
	for style: MapStyle in rules.styles:
		if style.id == &"loop":
			loop = style
	check(loop != null, "the crypt has a loop style")
	if loop == null:
		return
	rules.styles = [loop] as Array[MapStyle]
	var definition := crypt.duplicate() as RunDefinition
	definition.biomes = [rules] as Array[MapRules]
	definition.world = null
	var looped: int = 0
	var made: int = 0
	var used: Dictionary = {}
	for seed_value: int in 60:
		var map: BiomeMap = BiomeGenerator.generate(definition, content, shapes, _sim(seed_value))
		if not map.is_made():
			continue
		made += 1
		looped += 1 if map.bridges() >= map.rooms() else 0
		for bridge: int in map.bridges():
			var id := String(map.bridge_templates[bridge])
			used["corner" if id.begins_with("crypt_corner") else ("north-south" if id.begins_with("crypt_bridge_v") else "west-east")] = true
	check_equal(made, 60, "every loop map is made")
	check(looped >= 24, "the loop style closes a loop in two maps of five at least: %d of 60" % looped)
	# The short bridges (2026-12-08): the 64 px necks each way, no corner.
	check_equal(used.size(), 2, "both kinds of walkway carry a way: %s" % [used.keys()])
	check(not used.has("corner"), "no corner walkway is laid")


## Every crypt template is played (connected biomes, "Steps": each template "played once in a
## generated biome"): over 60 crypt maps in the styles its rules roll, every fight room and every
## walkway its rules lay stands somewhere, so a template no placement can ever fit is named.
func test_every_crypt_fight_room_and_walkway_is_played() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var placed: Dictionary = {}
	for seed_value: int in 60:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		for template: StringName in map.room_templates + map.bridge_templates:
			placed[template] = int(placed.get(template, 0)) + 1
	var unplayed := PackedStringArray()
	for item: Resource in registry.get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.biome == &"crypt" and room.kinds.has(&"fight") and not placed.has(room.id):
			unplayed.append(String(room.id))
	# The walkways its rules lay (`MapRules.longest_bridge`: the short bridges, the owner,
	# 2026-12-08); the longer ones the tests' hand-made maps keep are never laid.
	for walkway: RoomBase in (crypt.biomes[0] as MapRules).biome_walkways(content, shapes):
		if not placed.has(walkway.id):
			unplayed.append(String(walkway.id))
	check_equal(unplayed, PackedStringArray(), "every crypt fight room and walkway its rules lay is played in some map")


## The owner, 2026-11-20: "There should be no dead ends!" Over a sweep of the crypt's seeds every
## bridge's two ends meet two rooms' sockets (at one point, facing each other), every socket is
## joined once at most, and no two free doorways of two rooms a walkway could join (clear, keeping
## the rules) are left unjoined (the extra entrances, step 5b). Laid, a joined socket's doorway is
## open onto its bridge and every other socket stays lip: no doorway opens onto the void.
func test_every_bridge_meets_two_rooms_and_every_doorway_has_a_bridge() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var rules: MapRules = crypt.biomes[0]
	var extra: int = 0
	var off_centre: Dictionary = {}
	var unsound := PackedStringArray()
	for seed_value in range(1, DEAD_END_SEEDS + 1):
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		if not map.is_made():
			unsound.append("seed %d: no map: %s" % [seed_value, "; ".join(map.not_made)])
			continue
		for line: String in _dead_ends(map, shapes):
			unsound.append("seed %d: %s" % [seed_value, line])
		var left: int = BiomeGenerator.joins_left(map, rules, content, shapes)
		if left > 0:
			unsound.append("seed %d: %d pairs of doorways a walkway could join left unjoined" % [seed_value, left])
		if map.style != &"loop" and map.bridges() + map.runes() >= map.rooms():
			extra += 1
		for bridge in map.bridges():
			for end in 2:
				var room: int = map.end_room(bridge, end)
				var shape: PieceShape = map.room_shape(room, shapes)
				var socket: int = map.end_socket(bridge, end)
				var across: Vector2 = shape.socket_at[socket] - shape.size * 0.5
				if absf(across.x if shape.socket_facing[socket] % 2 == 0 else across.y) >= 32.0:
					off_centre[map.room_mirrors[room]] = int(off_centre.get(map.room_mirrors[room], 0)) + 1
	check_equal(unsound, PackedStringArray(), "every bridge meets two rooms, every doorway a bridge")
	# The owner, 2026-11-20: a doorway may stand anywhere along an edge; the bridges meet those off
	# its middle in every mirroring of their rooms.
	check_equal(off_centre.size(), 4, "bridges meet doorways off an edge's middle in all four mirrorings: %s" % [off_centre])
	check(extra > 0, "rooms with more than one way in where the doorways line up, in styles that close no loop: %d maps of %d" % [extra, DEAD_END_SEEDS])
	# Laid: open where joined, lip elsewhere.
	var world := Fixture.new(root)
	var into := Node2D.new()
	root.add_child(into)
	for seed_value: int in [1, 2, 3]:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		var biome := BiomeWorld.new()
		biome.registry = world.registry
		biome.projectiles = world.projectiles
		check_equal(biome.lay(into, map), PackedStringArray(), "seed %d: laid" % seed_value)
		var grid: RoomGrid = world.projectiles.grid()
		var joined: Dictionary = {}
		for bridge in map.bridges():
			for end in 2:
				joined[Vector2i(map.end_room(bridge, end), map.end_socket(bridge, end))] = true
		var wrong := PackedStringArray()
		for room in map.rooms():
			var shape: PieceShape = map.room_shape(room, shapes)
			for socket in shape.sockets():
				var at: Vector2 = map.room_places[room] + shape.socket_at[socket]
				var way: Vector2 = shape.way_of(socket)
				var open: bool = grid.walk_way_clear(at - way * 12.0, at + way * 40.0)
				if open != joined.has(Vector2i(room, socket)):
					wrong.append("room %d (%s) socket %d %s" % [room, map.room_templates[room], socket, "opens onto the void" if open else "is joined but walled"])
		check_equal(wrong, PackedStringArray(), "seed %d: a doorway open where a bridge meets it, lip elsewhere" % seed_value)
		biome.clear()
		for child in into.get_children():
			child.free()
	world.free_all()
	into.free()


## The owner, 2026-11-20: a secret room is reached only through its secret, so no loop or extra
## entrance ever joins it: its line must be a dead end (the validator names one that is not).
func test_no_loop_or_extra_entrance_joins_a_secret_room() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var secrets: int = 0
	for seed_value in 30:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		for room in map.rooms():
			if map.room_kinds[room] == &"secret":
				secrets += 1
				check_equal(map.joins_of(room), 1, "seed %d: secret room %d has its one join (a bridge, a seam or a rune)" % [seed_value, room])
	check(secrets > 0, "secret rooms were placed: %d" % secrets)
	# A secret line that is no dead end is named by the validator, never made.
	var rules := (crypt.biomes[0] as MapRules).duplicate(true) as MapRules
	for rule: KindRule in rules.kinds:
		if rule.kind == &"secret":
			rule.dead_end = false
	var named: bool = false
	for line: String in rules.biome_problems(content, shapes):
		named = named or line.contains("'secret' enters by a secret")
	check(named, "the validator names a secret line that is no dead end")


## What makes a dead end of `map`'s bridges: an end that names no room's socket, meets it off its
## point or not facing it, or a socket joined twice.
func _dead_ends(map: BiomeMap, shapes: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	var joined: Dictionary = {}
	for bridge in map.bridges():
		var shape: PieceShape = map.bridge_shape(bridge, shapes)
		for end in 2:
			var room: int = map.end_room(bridge, end)
			var socket: int = map.end_socket(bridge, end)
			var room_shape: PieceShape = map.room_shape(room, shapes) if room >= 0 and room < map.rooms() else null
			if room_shape == null or socket < 0 or socket >= room_shape.sockets():
				found.append("bridge %d's end %d meets no room's socket" % [bridge, end])
				continue
			var key := Vector2i(room, socket)
			if joined.has(key):
				found.append("room %d's socket %d joined twice" % [room, socket])
			joined[key] = true
			var room_at: Vector2 = map.room_places[room] + room_shape.socket_at[socket]
			var bridge_at: Vector2 = map.bridge_places[bridge] + shape.socket_at[end]
			if room_at != bridge_at or shape.socket_facing[end] != RoomSocket.opposite(room_shape.socket_facing[socket]):
				found.append("bridge %d's end %d (%s at %s) misses room %d's socket %d (%s)" % [bridge, end, map.bridge_templates[bridge], bridge_at, room, socket, room_at])
	return found


## Run loop RL6b: the Spellmerger takes the reward room's place in the crypt's kind table, exactly one a
## biome at a middle depth (from 2 bridges deep to 3 short of the deepest), over many seeds; no room of
## the reward kind is left.
func test_the_crypt_has_one_spellmerger_a_biome_at_a_middle_depth() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	check(registry.get_resource(&"room_kinds", &"reward") == null, "the reward room kind is gone")
	var kind := registry.get_resource(&"room_kinds", &"spellmerger") as RoomKind
	check(kind != null and kind.fill == RoomKind.FILL_MERGER, "the Spellmerger's kind, filled by its stone")
	check(kind != null and kind.symbol_pixels().size() == RoomKind.SYMBOL_SIDE * RoomKind.SYMBOL_SIDE, "its symbol, for the mouths and the Y map")
	var depths: Dictionary = {}
	var made: int = 0
	for seed_value in 64:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		check(map.is_made(), "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
		if not map.is_made():
			continue
		made += 1
		check_equal(map.room_kinds.count(&"spellmerger"), 1, "seed %d: exactly one Spellmerger" % seed_value)
		check(not map.room_kinds.has(&"reward"), "seed %d: no reward room" % seed_value)
		var deepest: int = 0
		for room in map.rooms():
			deepest = maxi(deepest, map.depths[room])
		var at: int = map.room_kinds.find(&"spellmerger")
		if at >= 0:
			var depth: int = map.depths[at]
			check(depth >= 2 and depth <= deepest - 2, "seed %d: the Spellmerger at a middle depth (%d of %d)" % [seed_value, depth, deepest])
			depths[depth] = true
			check(map.enemies_of(at).is_empty(), "seed %d: no foes in it" % seed_value)
	check_equal(made, 64, "every seed made")
	check(depths.size() >= 2, "the seeds put it at more than one depth: %s" % [depths.keys()])


## The owner, 2026-11-20: a secret room is reached by a hidden bridge, wall to wall or by a secret
## rune, the three mixed in a biome, each room's way rolled as the biome is made (the crypt's weights
## even). Over a sweep of the crypt's seeds every map is sound (every rule, no doorway left unjoined),
## each way is played, a wall-to-wall secret room's rectangle touches the room it hangs off and is
## joined by a seam alone, a rune's has no bridge at all, every secret room has its one join; the same
## seed gives the same ways; and rules weighing only the bridge give the hidden bridge every time.
func test_the_crypt_s_secret_rooms_take_every_way() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var rules: MapRules = crypt.biomes[0]
	check_equal(rules.secret_way_weights(), PackedFloat32Array([1.0, 1.0, 1.0]), "the crypt weighs the three ways evenly")
	check(not rules.biome_seams(content, shapes).is_empty(), "the crypt has seams")
	for walkway: RoomBase in rules.biome_walkways(content, shapes):
		check(not walkway.seam, "a seam is never a bridge across the void: %s" % walkway.id)
	var ways := PackedInt32Array([0, 0, 0])
	var unsound := PackedStringArray()
	for seed_value in range(1, 61):
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		if not map.is_made():
			unsound.append("seed %d: no map: %s" % [seed_value, "; ".join(map.not_made)])
			continue
		for line: String in map.problems(shapes) + BiomeGenerator.rule_problems(map, rules, content, shapes):
			unsound.append("seed %d: %s" % [seed_value, line])
		if BiomeGenerator.joins_left(map, rules, content, shapes) > 0:
			unsound.append("seed %d: doorways a walkway could join left unjoined" % seed_value)
		for room in map.rooms():
			if map.room_kinds[room] != &"secret":
				continue
			if map.joins_of(room) != 1:
				unsound.append("seed %d: secret room %d has %d joins" % [seed_value, room, map.joins_of(room)])
				continue
			var way: int = _secret_way(map, room, shapes)
			ways[way] += 1
			if way == MapRules.SECRET_WALL:
				var bridge: int = _bridge_to(map, room)
				var other: int = map.end_room(bridge, 0) if map.end_room(bridge, 1) == room else map.end_room(bridge, 1)
				var a: Rect2 = map.room_shape(room, shapes).rect_at(map.room_places[room])
				var b: Rect2 = map.room_shape(other, shapes).rect_at(map.room_places[other])
				if a.intersects(b) or not a.grow(1.0).intersects(b):
					unsound.append("seed %d: wall-to-wall secret room %d does not touch room %d (%s, %s)" % [seed_value, room, other, a, b])
			elif way == MapRules.SECRET_RUNE and _bridge_to(map, room) >= 0:
				unsound.append("seed %d: a rune's secret room %d has a bridge" % [seed_value, room])
		var again: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		if not again.same_as(map):
			unsound.append("seed %d: made twice, two maps" % seed_value)
	print("secret ways over crypt seeds 1 to 60 (a hidden bridge, wall to wall, a rune): %s" % ways)
	check_equal(unsound, PackedStringArray(), "every map sound, every secret room reached its one way")
	for way in MapRules.SECRET_WAYS:
		check(ways[way] >= 5, "way %d (a hidden bridge, wall to wall, a rune) played in the sweep: %s" % [way, ways])
	# The hidden bridge alone: no seam, no rune.
	var only_bridges := crypt.copied()
	only_bridges.biomes[0].secret_ways = PackedFloat32Array([1.0, 0.0, 0.0])
	for seed_value in range(1, 13):
		var map: BiomeMap = BiomeGenerator.generate(only_bridges, content, shapes, _sim(seed_value))
		check_equal(map.runes(), 0, "seed %d: the bridge alone: no rune" % seed_value)
		for room in map.rooms():
			if map.room_kinds[room] == &"secret":
				check_equal(_secret_way(map, room, shapes), MapRules.SECRET_BRIDGE, "seed %d: the bridge alone: secret room %d by a bridge" % [seed_value, room])
	# A way weighed 0 is never taken, not even to fall back on (the review's): wall to wall alone
	# never gives a bridge or a rune, however often the wall finds no place (then another attempt).
	var only_walls := crypt.copied()
	only_walls.biomes[0].secret_ways = PackedFloat32Array([0.0, 1.0, 0.0])
	var walls: int = 0
	for seed_value in range(1, 25):
		var map: BiomeMap = BiomeGenerator.generate(only_walls, content, shapes, _sim(seed_value))
		if not map.is_made():
			continue
		for room in map.rooms():
			if map.room_kinds[room] == &"secret":
				check_equal(_secret_way(map, room, shapes), MapRules.SECRET_WALL, "seed %d: wall to wall alone: secret room %d against a wall" % [seed_value, room])
				walls += 1
	check(walls > 0, "wall-to-wall rooms placed: %d" % walls)


## How secret room `room` of `map` is reached (`MapRules.SECRET_*`).
func _secret_way(map: BiomeMap, room: int, shapes: Dictionary) -> int:
	if map.rune_to(room) >= 0:
		return MapRules.SECRET_RUNE
	var bridge: int = _bridge_to(map, room)
	return MapRules.SECRET_WALL if bridge >= 0 and (shapes[map.bridge_templates[bridge]] as PieceShape).seam else MapRules.SECRET_BRIDGE


func _bridge_to(map: BiomeMap, room: int) -> int:
	for bridge in map.bridges():
		if map.end_room(bridge, 0) == room or map.end_room(bridge, 1) == room:
			return bridge
	return -1


## The owner, 2026-11-20 (on #895): more rooms with more than one way in. The crypt's styles with no
## loop pull lean toward placements that leave doorways for the extra entrances (`MapStyle.
## entrance_pull`); over crypt seeds 1 to 200 the maps with an extra entrance and the bridges past a
## tree are more than with no lean, every map still keeping every rule (the sweep's own checks).
func test_the_styles_lean_toward_extra_entrances() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var leans: int = 0
	for style: MapStyle in crypt.biomes[0].styles:
		if style.loop_pull <= 0.0:
			check(style.entrance_pull > 0.0, "the crypt's %s style leans toward extra entrances" % style.id)
			leans += 1
	check(leans >= 3, "the crypt's styles that close no loop lean")
	var flat := crypt.copied()
	for style: MapStyle in flat.biomes[0].styles:
		style.entrance_pull = 0.0
	var counts: Array = []
	for definition: RunDefinition in [flat, crypt]:
		var maps: int = 0
		var extra: int = 0
		var unsound: int = 0
		for seed_value in range(1, 201):
			var map: BiomeMap = BiomeGenerator.generate(definition, content, shapes, _sim(seed_value))
			if not map.is_made() or not BiomeGenerator.rule_problems(map, definition.biomes[0], content, shapes).is_empty():
				unsound += 1
				continue
			var past_tree: int = map.bridges() + map.runes() - (map.rooms() - 1)
			extra += past_tree
			maps += 1 if past_tree > 0 else 0
		check_equal(unsound, 0, "every map made and sound")
		counts.append([extra, maps])
	print("bridges past a tree over crypt seeds 1 to 200 (bridges, maps): no lean %s, the crypt's lean %s" % [counts[0], counts[1]])
	check(counts[1][0] > counts[0][0] and counts[1][1] > counts[0][1], "more extra bridges, in more maps, with the lean: %s against %s" % [counts[1], counts[0]])


## The short bridges (the owner, 2026-12-08: rooms almost wall to wall, "have the rooms be laid out
## more together"): every crypt bridge walks 64 px from doorway to doorway, the slabs touching but
## never overlapping; the compact pull's pockets give the maps loops and extra entrances again (0.01 a
## map with the short bridges alone; about 0.5 now), and the styles still differ: the loop style
## closes the most, the long style the fewest, its boss the deepest.
func test_the_crypt_s_short_bridges_make_compact_maps() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var rules: MapRules = crypt.biomes[0]
	var flat := crypt.copied()
	for style: MapStyle in flat.biomes[0].styles:
		style.compact_pull = 0.0
		style.near_pull = 0.0
	var extra: Array[Dictionary] = [{}, {}]
	var maps: Array[Dictionary] = [{}, {}]
	var depth: Dictionary = {}
	var longest: float = 0.0
	var unsound := PackedStringArray()
	for pass_at in 2:
		var definition: RunDefinition = crypt if pass_at == 0 else flat
		for seed_value in range(1, 81):
			var map: BiomeMap = BiomeGenerator.generate(definition, content, shapes, _sim(seed_value))
			var problems: PackedStringArray = BiomeGenerator.rule_problems(map, rules, content, shapes) + (map.problems(shapes) if map.is_made() else PackedStringArray())
			if not problems.is_empty():
				unsound.append("seed %d: %s" % [seed_value, problems[0]])
				continue
			extra[pass_at][map.style] = int(extra[pass_at].get(map.style, 0)) + map.bridges() + map.runes() - (map.rooms() - 1)
			maps[pass_at][map.style] = int(maps[pass_at].get(map.style, 0)) + 1
			if pass_at == 1:
				continue
			depth[map.style] = int(depth.get(map.style, 0)) + map.depths[_deepest(map)]
			for bridge in map.bridges():
				longest = maxf(longest, MapRules.bridge_walk(shapes[map.bridge_templates[bridge]]))
	check_equal(unsound, PackedStringArray(), "every map made and sound")
	check(longest <= 64.0, "no bridge walks further than 64 px: %d" % int(longest))
	var per_map: Array[float] = []
	for pass_at in 2:
		var joins: int = 0
		var made: int = 0
		for style: StringName in maps[pass_at]:
			joins += extra[pass_at][style]
			made += maps[pass_at][style]
		per_map.append(float(joins) / maxf(1.0, made))
	print("extra joins a crypt map over seeds 1 to 80: %.2f with the compact pull, %.2f without; by style %s of %s" % [per_map[0], per_map[1], extra[0], maps[0]])
	check(per_map[0] >= 0.4 and per_map[0] > per_map[1] * 4.0, "the compact pull gives the maps loops and extra entrances: %.2f a map, %.2f without" % per_map)
	var rate: Dictionary = {}
	for style: StringName in maps[0]:
		rate[style] = float(extra[0][style]) / float(maps[0][style])
	check(rate.get(&"loop", 0.0) > rate.get(&"long", 0.0) and rate.get(&"hub", 0.0) > rate.get(&"long", 0.0) and rate.get(&"branching", 0.0) > rate.get(&"long", 0.0), "the loop style closes more than the long one, the others too: %s" % rate)
	var deepest: Dictionary = {}
	for style: StringName in depth:
		deepest[style] = float(depth[style]) / float(maps[0][style])
	check(deepest.get(&"long", 0.0) > deepest.get(&"hub", 0.0) and deepest.get(&"long", 0.0) > deepest.get(&"branching", 0.0), "the long map's boss stands deepest: %s" % deepest)


## The owner, 2026-12-08: "The fountain room should be placed right before the boss." The crypt's
## fountain line stands just before the way's end (`KindRule.before_end`): over the seeds, every map
## that holds a fountain (about half: its chance) has it as the one room the boss's room is joined to,
## a bridge shallower than the boss; the rule check names a fountain elsewhere; and a line that says
## so must be at most one room, never a dead end.
func test_the_crypt_s_fountain_stands_right_before_the_boss() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var rules: MapRules = crypt.biomes[0]
	var fountain_line: KindRule = null
	for rule: KindRule in rules.kinds:
		if rule.kind == &"fountain":
			fountain_line = rule
	check(fountain_line != null and fountain_line.before_end, "the crypt's fountain stands just before the boss")
	var with_fountain: int = 0
	var wrong := PackedStringArray()
	var moved: BiomeMap = null
	for seed_value in range(1, 101):
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value))
		if not map.is_made():
			wrong.append("seed %d: no map" % seed_value)
			continue
		var fountain: int = map.room_kinds.find(&"fountain")
		if fountain < 0:
			continue
		with_fountain += 1
		var boss: int = _deepest(map)
		if map.neighbours(boss) != PackedInt32Array([fountain]) or map.depths[fountain] != map.depths[boss] - 1:
			wrong.append("seed %d: the boss's room %d joined to %s, the fountain room %d" % [seed_value, boss, map.neighbours(boss), fountain])
		check_equal(BiomeGenerator.rule_problems(map, rules, content, shapes), PackedStringArray(), "seed %d: sound" % seed_value)
		if moved == null:
			moved = map
	check_equal(wrong, PackedStringArray(), "every fountain is the room right before the boss")
	check(with_fountain >= 30 and with_fountain <= 70, "a fountain in about half the maps (its chance 0.5): %d of 100" % with_fountain)
	# The same map with the fountain's kind swapped onto another room: named.
	if moved != null:
		var fountain: int = moved.room_kinds.find(&"fountain")
		var other: int = -1
		for room in range(1, moved.rooms()):
			if moved.room_kinds[room] == &"fight" and not moved.neighbours(_deepest(moved)).has(room):
				other = room
				break
		if other >= 0:
			moved.room_kinds[fountain] = &"fight"
			moved.room_kinds[other] = &"fountain"
			var named: bool = false
			for line: String in BiomeGenerator.rule_problems(moved, rules, content, shapes):
				named = named or line.contains("stands just before the boss")
			check(named, "a fountain not right before the boss is named")
	var bad := KindRule.make(&"fountain", 1, -2)
	bad.before_end = true
	check(not bad.problems([&"fountain"] as Array[StringName]).is_empty(), "a line before the way's end with no max_per_run of 1 is named")
	bad.max_per_run = 1
	check(bad.problems([&"fountain"] as Array[StringName]).is_empty(), "with max_per_run 1 it is sound")


# --- Bigger biomes (open-world OW2, decision 10) ---------------------------------------------

## Seeds the crypt's big maps are swept over.
const BIG_SEEDS: int = 100


## Over many seeds of the crypt (decision 10): 20 to 28 rooms past the start room, 5 fights on every
## way to the boss, every room of an off-way kind (treasure, Spellmerger, shop, challenge, puzzle, Magician) off every
## shortest way to the boss, and each fight's loot scale 1.5 off the way, 1 on it; side fights and
## off-way rooms are common, and the room count varies.
func test_the_crypt_s_big_maps_keep_their_kinds_off_the_way() -> void:
	var registry: Node = root.get_node("Registry")
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var rules: MapRules = crypt.biomes[0]
	var off_way: Dictionary = {}
	for rule: KindRule in rules.kinds:
		if rule.off_way:
			off_way[rule.kind] = rule.off_way_least
	check_equal(off_way.keys().size(), 7, "the crypt's off-way kinds: %s" % [off_way.keys()])
	for kind: StringName in [&"treasure", &"spellmerger", &"shop", &"challenge", &"puzzle", &"rune_hollow", &"magician"]:
		check(off_way.has(kind), "%s stands off the way (the owner's answer 10; a puzzle room, the owner, 2026-12-10)" % kind)
	check_equal(rules.off_way_loot, 1.5, "a side fight's loot: 1.5x the cards (the owner's answer 10)")
	var counts: Dictionary = {}
	var side_fights: int = 0
	var placed: Dictionary = {}
	for seed_value in BIG_SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value), 1 + seed_value % 4)
		if not map.is_made():
			check(false, "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
			continue
		var problems: PackedStringArray = map.problems(shapes) + BiomeGenerator.rule_problems(map, rules, content, shapes)
		if not problems.is_empty():
			check(false, "seed %d: %s" % [seed_value, "\n".join(problems)])
			continue
		# Its puzzle rooms and the Magician's come on top of the count (`KindRule.on_top`).
		var past_start: int = map.rooms() - 1 - _on_top(map, rules)
		counts[past_start] = true
		check(past_start >= 20 and past_start <= 28, "seed %d: %d rooms past the start room, 20 to 28" % [seed_value, past_start])
		var boss: int = map.room_kinds.find(&"boss")
		check(BiomeGenerator.fights_on_way(map, content, boss) >= 5, "seed %d: 5 fights on every way to the boss" % seed_value)
		var off: PackedInt32Array = map.way_distances(boss)
		var scales: PackedFloat32Array = BiomeGenerator.loot_scales(map, rules, content)
		for room in map.rooms():
			var kind: StringName = map.room_kinds[room]
			if off_way.has(kind):
				placed[kind] = int(placed.get(kind, 0)) + 1
				if off[room] < int(off_way[kind]):
					check(false, "seed %d: room %d, a %s, %d joins from the way" % [seed_value, room, kind, off[room]])
			var wanted: float = 1.5 if kind == &"fight" and off[room] > 0 else 1.0
			if scales[room] != wanted:
				check_equal(scales[room], wanted, "seed %d: room %d's (%s, %d off the way) loot scale" % [seed_value, room, kind, off[room]])
			if kind == &"fight" and off[room] > 0:
				side_fights += 1
	check(counts.size() >= 6, "the room count varies over 20 to 28: %s" % [counts.keys()])
	check(side_fights > BIG_SEEDS * 3, "side fights are common in a big biome: %d over %d maps" % [side_fights, BIG_SEEDS])
	check(int(placed.get(&"shop", 0)) == BIG_SEEDS and int(placed.get(&"spellmerger", 0)) == BIG_SEEDS, "a shop and a Spellmerger in every map, off the way: %s" % [placed])
	check(int(placed.get(&"treasure", 0)) > 0 and int(placed.get(&"challenge", 0)) > 0, "treasure and challenge rooms stand now and then, off the way: %s" % [placed])


## The rule check names a room of an off-way line on the way, or nearer it than its `off_way_least`;
## `way_distances` counts joins from a shortest way to the boss; a line both off the way and the way's
## end (or the room before it) is a problem of the table.
func test_the_rule_check_names_an_off_way_room_on_the_way() -> void:
	var registry: Node = root.get_node("Registry")
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(3))
	check(map.is_made(), "made")
	var boss: int = map.room_kinds.find(&"boss")
	var off: PackedInt32Array = map.way_distances(boss)
	check_equal(off[0], 0, "the start room is on the way")
	check_equal(off[boss], 0, "the boss's room is on the way")
	for room in map.rooms():
		if map.depths[room] == 1 and off[room] == 0:
			check(map.neighbours(room).has(0), "a room on the way at depth 1 is joined to the start room")
	# Fights off the way, as a table would say: every fight on the way is named.
	var rules: MapRules = (crypt.biomes[0] as MapRules).copied()
	rules.line_of(&"fight").off_way = true
	var on_way: int = 0
	for room in map.rooms():
		if map.room_kinds[room] == &"fight" and off[room] == 0:
			on_way += 1
	check(on_way >= 5, "five fights at least on the way (%d)" % on_way)
	var named: int = 0
	for line: String in BiomeGenerator.rule_problems(map, rules, content, shapes):
		if line.contains("stands off the way"):
			named += 1
	check_equal(named, on_way, "each fight on the way named as an off-way room on it")
	# A shop two joins off the way at least: a shop hung off a way room is named.
	var shop: int = map.room_kinds.find(&"shop")
	rules = (crypt.biomes[0] as MapRules).copied()
	rules.line_of(&"shop").off_way_least = off[shop] + 1
	check(" ".join(BiomeGenerator.rule_problems(map, rules, content, shapes)).contains("room %d's kind 'shop' stands off the way" % shop), "a shop nearer the way than its least is named")
	var both := KindRule.make(&"boss", -1, -1)
	both.off_way = true
	check(" ".join(both.problems([&"boss"] as Array[StringName])).contains("off_way"), "the way's end off the way is a problem of the line")


## The template counts the validator asks for are only what open-world OW1's repeats need: a template
## stands once in each of its four mirrorings, never two neighbours alike, so a biome needs two
## templates at least and a quarter of `rooms_min`, not one for every room: the crypt with five of its
## fight rooms makes maps of 28 rooms, its fights repeating.
func test_the_validator_asks_only_what_repeats_need() -> void:
	check_equal(MapRules.MOST_REPEATS, PieceShape.MIRRORINGS.size(), "a template repeats once in each mirroring")
	var registry: Node = root.get_node("Registry")
	var crypt := (registry.get_resource(&"runs", &"crypt") as RunDefinition).copied()
	var all: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	# Arena 10 hosts the Rune Hollow too (meta progression MP5c), a required kind.
	var kept: Array[StringName] = [&"arena_01", &"arena_02", &"arena_03", &"arena_04", &"arena_05", &"arena_10"]
	var rooms: Array[Resource] = []
	var hosts: int = 0
	for room: RoomBase in all.rooms:
		if room.biome == &"crypt" and String(room.id).begins_with("arena_") and not kept.has(room.id):
			continue
		rooms.append(room)
		if room.biome == &"crypt" and not room.walkway and shapes.has(room.id):
			hosts += 1
	var kinds: Array[Resource] = []
	kinds.assign(all.kinds.values())
	var enemies: Array[Resource] = []
	enemies.assign(all.enemies)
	var content := RunContent.gather(kinds, rooms, enemies)
	content.cards = all.cards
	# The reward tables too: a rock's element is one the biome's loot gives (open-world OW4).
	content.reward_tables = all.reward_tables
	var rules: MapRules = crypt.biomes[0]
	rules.rooms_min = 28
	rules.rooms_max = 28
	check(hosts < rules.rooms_min, "fewer crypt templates (%d) than rooms_min %d" % [hosts, rules.rooms_min])
	check_equal(crypt.biome_problems(content, shapes), PackedStringArray(), "more rooms than templates is no problem: repeats fill them")
	var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(1))
	check(map.is_made(), "a map of %d rooms of %d templates is made (%s)" % [rules.rooms_min, hosts, "\n".join(map.not_made)])
	if map.is_made():
		check_equal(BiomeGenerator.rule_problems(map, rules, content, shapes), PackedStringArray(), "every rule kept, the repeats' too")
		check(map.room_kinds.count(&"fight") > kept.size(), "more fights (%d) than fight templates: they repeat" % map.room_kinds.count(&"fight"))


## Open-world OW6 (the owner, 2026-12-10): every crypt map holds one or two puzzle rooms, each a dead end
## off every shortest way to the boss, on a template that hosts a puzzle.
func test_the_crypt_holds_one_or_two_puzzle_rooms_off_the_way() -> void:
	var registry: Node = root.get_node("Registry")
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	var rules: MapRules = crypt.biomes[0]
	var seen: Dictionary = {}
	for seed_value in 12:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value), 1 + seed_value % 4)
		check(map.is_made(), "seed %d: made" % seed_value)
		if not map.is_made():
			continue
		var count: int = map.room_kinds.count(&"puzzle")
		check(count >= 1 and count <= 2, "seed %d: %d puzzle rooms" % [seed_value, count])
		# On top of the room count: the fights keep their slots (open-world OW6).
		var counted: int = map.rooms() - 1 - _on_top(map, rules)
		check(counted >= rules.rooms_min and counted <= rules.rooms_max, "seed %d: %d rooms past those on top, within %d to %d" % [seed_value, counted, rules.rooms_min, rules.rooms_max])
		var way: PackedInt32Array = map.way_distances(map.room_kinds.find(&"boss"))
		for room in map.rooms():
			if map.room_kinds[room] != &"puzzle":
				continue
			seen[map.room_templates[room]] = true
			check(way[room] >= 1, "seed %d: puzzle room %d off the way" % [seed_value, room])
	check(seen.has(&"crypt_puzzle_beam") and seen.has(&"crypt_puzzle_runes"), "both puzzle rooms are placed: %s" % [seen.keys()])
