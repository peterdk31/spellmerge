extends "res://tests/support/suite.gd"
## Gates placed by rule (open-world OW4, docs/milestones/open-world.md, "A. Come back with the right
## build: gates"; `GateRule`, `MapRules.gates`, `BiomeGenerator.place_gates`): over many seeds of the
## crypt, every treasure room behind a key door, a rock (about 2 to 1, the owner's answer of
## 2026-12-10), still water (OW5), a band gate (OW5b: vines, a block, the dark, a hole) or a puzzle
## gate (OW6: rune order, braziers, plates, each with a room beside it holding its puzzle), some
## Spellmergers behind a band or puzzle gate, and every secret room and lair behind a rock, no gate on
## any way to the boss and none cutting off a fight, every gate's need met by the biome's loot
## (`MapRules.gate_needs`); on the made-up cellar, a gate whose need the loot cannot give is never
## placed, a gate by chance and weight; `gate_problems` naming a gate on the way, a fight cut off and a
## need not in the loot; and the table's own problems.

const MadeUpBiome := preload("res://tests/support/made_up_biome.gd")

const SEEDS: int = 60
const CELLAR_SEEDS: int = 80

var _biome: MadeUpBiome = null


func before_each() -> void:
	super.before_each()
	_biome = MadeUpBiome.new()


func test_the_crypt_puts_its_gates_before_its_rewarding_rooms_off_the_way() -> void:
	var registry: Node = root.get_node("Registry")
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.piece_shapes(&"crypt")
	var rules: MapRules = crypt.biomes[0]
	var elements: Array[StringName] = rules.gate_needs(content, shapes, GateRule.GATE_ROCK)
	check(not elements.is_empty(), "the crypt's loot gives elements for its rocks: %s" % [elements])
	for element: StringName in elements:
		check_equal(content.cards.kind_of(element), &"element", "%s is an element card" % element)
	check_equal(rules.gate_needs(content, shapes, GateRule.GATE_KEY), [GateRule.NEED_KEY] as Array[StringName], "a key door needs a key")
	check_equal(rules.gate_needs(content, shapes, GateRule.GATE_WATER), [GateRule.NEED_FROST] as Array[StringName], "water needs frost, which the crypt's loot gives")
	# OW5b: each band gate's one need, which the crypt's loot gives.
	for gate: StringName in GateRule.BAND_GATES:
		check_equal(rules.gate_needs(content, shapes, gate), [GateRule.fixed_need(gate)] as Array[StringName], "%s needs %s, which the crypt's loot gives" % [gate, GateRule.fixed_need(gate)])
	# OW6: a puzzle gate needs nothing.
	for gate: StringName in GateRule.PUZZLE_GATES:
		check_equal(rules.gate_needs(content, shapes, gate), [&""] as Array[StringName], "%s needs nothing" % gate)
	var seen: Dictionary = {}
	var needs_seen: Dictionary = {}
	var mergers_gated: int = 0
	var mergers_puzzled: int = 0
	## Treasure rooms behind each gate, over the seeds.
	var treasure: Dictionary = {GateRule.GATE_KEY: 0, GateRule.GATE_ROCK: 0, GateRule.GATE_WATER: 0, GateRule.GATE_VINES: 0, GateRule.GATE_BLOCK: 0, GateRule.GATE_DARK: 0, GateRule.GATE_HOLE: 0, GateRule.GATE_RUNES: 0, GateRule.GATE_BRAZIERS: 0, GateRule.GATE_PLATES: 0}
	for seed_value in SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value), 1 + seed_value % 4)
		if not map.is_made():
			check(false, "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
			continue
		var problems: PackedStringArray = map.problems(shapes) + BiomeGenerator.rule_problems(map, rules, content, shapes)
		if not problems.is_empty():
			check(false, "seed %d: %s" % [seed_value, "\n".join(problems)])
			continue
		check(map.has_gates(), "seed %d: its gates placed" % seed_value)
		var boss: int = map.room_kinds.find(&"boss")
		var off: PackedInt32Array = map.way_distances(boss)
		var gated := PackedByteArray()
		gated.resize(map.rooms())
		var hosts: PackedInt32Array = GateRule.puzzle_hosts(map, shapes)
		for room in map.rooms():
			var kind: StringName = map.room_kinds[room]
			var gate: StringName = map.gate_of(room)
			var wanted: StringName = GateRule.GATE_KEY if kind == &"treasure" else (GateRule.GATE_ROCK if kind == &"secret" or kind == &"lair" else &"")
			if kind == &"treasure" and treasure.has(gate):
				treasure[gate] += 1
				wanted = gate
			if kind == &"spellmerger" and (GateRule.BAND_GATES.has(gate) or GateRule.is_puzzle(gate)):
				mergers_gated += 1
				mergers_puzzled += 1 if GateRule.is_puzzle(gate) else 0
				wanted = gate
			if gate != wanted:
				check_equal(gate, wanted, "seed %d: room %d (%s)'s gate" % [seed_value, room, kind])
			if gate == &"":
				continue
			gated[room] = 1
			seen[gate] = true
			if off[room] == 0:
				check(false, "seed %d: room %d (%s) behind a gate on the way to the boss" % [seed_value, room, kind])
			if gate == GateRule.GATE_ROCK:
				needs_seen[map.need_of(room)] = true
				if not elements.has(map.need_of(room)):
					check(false, "seed %d: room %d's rock needs %s, not in the loot" % [seed_value, room, map.need_of(room)])
			elif gate == GateRule.GATE_WATER:
				check_equal(map.need_of(room), GateRule.NEED_FROST, "seed %d: water needs frost" % seed_value)
			elif GateRule.BAND_GATES.has(gate):
				check_equal(map.need_of(room), GateRule.fixed_need(gate), "seed %d: %s's need" % [seed_value, gate])
			elif GateRule.is_puzzle(gate):
				check_equal(map.need_of(room), &"", "seed %d: %s needs nothing" % [seed_value, gate])
				var host: int = hosts[room]
				check(host >= 0 and map.gate_of(host) == &"" and map.room_shape(host, shapes).puzzle.has_area(), "seed %d: room %d's %s has a room beside it, ungated, holding its puzzle (%d)" % [seed_value, room, gate, host])
			elif map.need_of(room) != GateRule.NEED_KEY:
				check_equal(map.need_of(room), GateRule.NEED_KEY, "seed %d: a key door needs a key" % seed_value)
		var reached: PackedByteArray = BiomeGenerator.reached_past(map, gated)
		check(reached[boss] != 0, "seed %d: the boss reached through no gate" % seed_value)
		for room in map.rooms():
			if map.room_kinds[room] == &"fight" and reached[room] == 0:
				check(false, "seed %d: fight room %d reached only through a gate" % [seed_value, room])
	for gate: StringName in GateRule.GATES:
		check(seen.has(gate), "%s placed over the seeds: %s" % [gate, seen.keys()])
	check(mergers_gated > 0, "some Spellmergers stand behind a band gate (chance 0.35)")
	check(mergers_puzzled > 0, "and some behind a puzzle gate (OW6)")
	check(needs_seen.size() > 1, "rocks of more than one element: %s" % [needs_seen.keys()])
	var keys: int = treasure[GateRule.GATE_KEY]
	var rocks: int = treasure[GateRule.GATE_ROCK]
	check(rocks > 0, "some treasure rooms stand behind a rock: %s" % [treasure])
	for gate: StringName in [GateRule.GATE_WATER] + GateRule.BAND_GATES + GateRule.PUZZLE_GATES:
		check(treasure[gate] > 0, "and some behind %s (weight 0.5 as the rock's; a puzzle's 0.4): %s" % [gate, treasure])
	# About 2 key doors to 1 rock (crypt.tres's weights 1.2 and 0.5): under a third rocks, give or take.
	var share: float = float(rocks) / float(maxi(keys + rocks, 1))
	check(share > 0.15 and share < 0.45, "about a third of the treasure rooms behind a rock: %d keys, %d rocks" % [keys, rocks])
	# The key door the likeliest (1.2 of 4.2, of 5.4 where a puzzle may stand): about 22 to 29 in a hundred.
	var all: int = 0
	for gate: StringName in treasure:
		all += treasure[gate]
	var key_share: float = float(keys) / float(maxi(all, 1))
	check(key_share > 0.15 and key_share < 0.45, "about 22 to 29 in a hundred treasure rooms behind a key door: %s" % [treasure])


func test_the_same_seed_places_the_same_gates() -> void:
	var registry: Node = root.get_node("Registry")
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.piece_shapes(&"crypt")
	var one: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(7), 2)
	var two: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(7), 2)
	check(one.same_as(two), "the same map, gates and needs too")
	check(one.copy().same_as(one), "a copy keeps its gates")
	var other: BiomeMap = one.copy()
	var room: int = other.room_gates.find(GateRule.GATE_ROCK)
	if room >= 0:
		other.set_gate(room, GateRule.GATE_ROCK, &"not_an_element")
		check(not other.same_as(one), "a need changed is another map")


## The cellar's treasure rooms behind a key door or a rock by weight, sometimes none (by chance); a
## rock only with an element the cellar's loot gives (its treasure rooms' table: fire alone).
func _gated_cellar(rock_weight: float, chance: float, with_fire: bool) -> Array:
	var rules: MapRules = MadeUpBiome.rules()
	rules.gates = [GateRule.make(GateRule.GATE_KEY, [&"treasure"] as Array[StringName], chance, 1.0), GateRule.make(GateRule.GATE_ROCK, [&"treasure"] as Array[StringName], chance, rock_weight)] as Array[GateRule]
	var content: RunContent = _biome.content
	if with_fire:
		var fire := ElementBase.new()
		fire.id = &"fire"
		var bolt := CarrierCard.new()
		bolt.id = &"bolt"
		content.cards = RewardCards.gather([bolt, fire] as Array[Resource])
		var line := RewardEntry.new()
		line.kind = ItemKinds.CARD
		line.id = &"fire"
		var table := RewardTable.new()
		table.id = &"vault"
		table.entries = [line] as Array[RewardEntry]
		content.reward_tables[table.id] = table
		content.kind(&"treasure").rewards = table.id
	return [MadeUpBiome.run(rules), rules, content]


func test_a_gate_whose_need_the_loot_cannot_give_is_never_placed() -> void:
	var made: Array = _gated_cellar(100.0, 1.0, false)
	var rules: MapRules = made[1]
	check(rules.gate_needs(made[2], _biome.shapes, GateRule.GATE_ROCK).is_empty(), "no element in the cellar's loot")
	var treasures: int = 0
	var made_maps: int = 0
	for seed_value in CELLAR_SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(made[0], made[2], _biome.shapes, Sim.seeded(seed_value))
		if not map.is_made():
			continue
		made_maps += 1
		var problems: PackedStringArray = BiomeGenerator.rule_problems(map, rules, made[2], _biome.shapes)
		check(problems.is_empty(), "seed %d: %s" % [seed_value, "\n".join(problems)])
		for room in map.rooms():
			if map.room_kinds[room] == &"treasure":
				treasures += 1
				check_equal(map.gate_of(room), GateRule.GATE_KEY, "seed %d: the rock (weighed 100) never placed with no element to break it" % seed_value)
	check(made_maps > CELLAR_SEEDS / 2 and treasures > 0, "maps made: %d, treasure rooms placed: %d" % [made_maps, treasures])


func test_gates_are_rolled_by_weight_and_chance_with_needs_from_the_loot() -> void:
	var made: Array = _gated_cellar(1.0, 0.7, true)
	var rules: MapRules = made[1]
	check_equal(rules.gate_needs(made[2], _biome.shapes, GateRule.GATE_ROCK), [&"fire"] as Array[StringName], "the cellar's loot gives fire alone")
	var counts: Dictionary = {}
	var made_maps: int = 0
	for seed_value in CELLAR_SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(made[0], made[2], _biome.shapes, Sim.seeded(seed_value))
		if not map.is_made():
			continue
		made_maps += 1
		var problems: PackedStringArray = BiomeGenerator.rule_problems(map, rules, made[2], _biome.shapes)
		check(problems.is_empty(), "seed %d: %s" % [seed_value, "\n".join(problems)])
		for room in map.rooms():
			var gate: StringName = map.gate_of(room)
			if map.room_kinds[room] != &"treasure":
				check_equal(gate, &"", "seed %d: only treasure rooms are gated" % seed_value)
				continue
			counts[gate] = int(counts.get(gate, 0)) + 1
			if gate == GateRule.GATE_ROCK:
				check_equal(map.need_of(room), &"fire", "a rock needs fire, the loot's one element")
	check(made_maps > CELLAR_SEEDS / 2, "maps made: %d" % made_maps)
	check(int(counts.get(GateRule.GATE_KEY, 0)) > 0 and int(counts.get(GateRule.GATE_ROCK, 0)) > 0 and int(counts.get(&"", 0)) > 0, "key doors, rocks and (by chance) none: %s" % [counts])


func test_a_gate_rolled_by_another_seed_purpose_leaves_the_rooms_as_they_were() -> void:
	var plain: MapRules = MadeUpBiome.rules()
	var made: Array = _gated_cellar(1.0, 1.0, true)
	for seed_value in 12:
		var before: BiomeMap = BiomeGenerator.generate(MadeUpBiome.run(plain), made[2], _biome.shapes, Sim.seeded(seed_value))
		var after: BiomeMap = BiomeGenerator.generate(made[0], made[2], _biome.shapes, Sim.seeded(seed_value))
		check(before.room_kinds == after.room_kinds and before.room_places == after.room_places and before.bridge_ends == after.bridge_ends and before.room_enemies == after.room_enemies, "seed %d: gates change no room, bridge or fill" % seed_value)


func test_rule_problems_name_a_gate_on_the_way_and_a_fight_cut_off() -> void:
	var made: Array = _gated_cellar(1.0, 1.0, true)
	var rules: MapRules = made[1]
	var map: BiomeMap = null
	for seed_value in 40:
		map = BiomeGenerator.generate(made[0], made[2], _biome.shapes, Sim.seeded(seed_value))
		if map.is_made() and map.room_kinds.has(&"treasure"):
			break
	check(map != null and map.is_made(), "a cellar map")
	var boss: int = map.room_kinds.find(&"boss")
	var off: PackedInt32Array = map.way_distances(boss)
	var on_way: int = -1
	for room in range(1, map.rooms()):
		if off[room] == 0 and room != boss:
			on_way = room
			break
	check(on_way > 0, "a room on the way")
	map.set_gate(on_way, GateRule.GATE_KEY, GateRule.NEED_KEY)
	var problems: PackedStringArray = BiomeGenerator.gate_problems(map, rules, made[2], _biome.shapes, boss)
	check(problems.size() >= 2, "a gate on the way (and one before a kind the table does not gate) is named: %s" % "\n".join(problems))
	check(Array(problems).any(func(line: String) -> bool: return line.contains("on the way to the boss")), "on the way named")
	check(Array(problems).any(func(line: String) -> bool: return line.contains("reached only through a gate")), "a fight or the boss cut off named: %s" % "\n".join(problems))
	map.set_gate(on_way, &"", &"")
	var room: int = -1
	for each in range(1, map.rooms()):
		if map.room_kinds[each] == &"treasure":
			room = each
	check(room > 0, "a treasure room in the map")
	map.set_gate(room, GateRule.GATE_ROCK, &"frost")
	problems = BiomeGenerator.gate_problems(map, rules, made[2], _biome.shapes, boss)
	check(Array(problems).any(func(line: String) -> bool: return line.contains("does not give")), "a need not in the loot named: %s" % "\n".join(problems))
	var unplaced := BiomeMap.new()
	unplaced.add_room(&"porch", Vector2.ZERO, 0, &"start")
	check(not BiomeGenerator.gate_problems(unplaced, rules, made[2], _biome.shapes, -1).is_empty(), "gates never placed is named")


func test_the_gate_table_s_own_problems() -> void:
	var known: Array[StringName] = [&"treasure", &"secret"]
	check(GateRule.make(GateRule.GATE_KEY, [&"treasure"] as Array[StringName]).problems(known).is_empty(), "a key door before treasure rooms is fine")
	check(not GateRule.make(&"moat", [&"treasure"] as Array[StringName]).problems(known).is_empty(), "an unknown gate")
	check(not GateRule.make(GateRule.GATE_KEY, [] as Array[StringName]).problems(known).is_empty(), "no kind")
	check(not GateRule.make(GateRule.GATE_KEY, [&"nowhere"] as Array[StringName]).problems(known).is_empty(), "an unknown kind")
	check(not GateRule.make(GateRule.GATE_KEY, [&"treasure"] as Array[StringName], 1.5).problems(known).is_empty(), "a chance past 1")
	# A gate before a kind that may stand on the way, and a secret kind with no sure rock.
	var rules: MapRules = MadeUpBiome.rules()
	rules.gates = [GateRule.make(GateRule.GATE_KEY, [&"fight"] as Array[StringName])] as Array[GateRule]
	var found: PackedStringArray = rules.biome_problems(_biome.content, _biome.shapes)
	check(Array(found).any(func(line: String) -> bool: return line.contains("on the way")), "a gate before the fights is named: %s" % "\n".join(found))
	_biome.content.kind(&"secret").door = RoomKind.DOOR_SECRET
	rules.gates = [] as Array[GateRule]
	found = rules.biome_problems(_biome.content, _biome.shapes)
	check(Array(found).any(func(line: String) -> bool: return line.contains("no rock gate")), "a secret kind with no rock is named: %s" % "\n".join(found))
	rules.gates = [GateRule.make(GateRule.GATE_KEY, [&"secret"] as Array[StringName])] as Array[GateRule]
	found = rules.biome_problems(_biome.content, _biome.shapes)
	check(Array(found).any(func(line: String) -> bool: return line.contains("only a sure rock")), "a key door before a secret kind is named: %s" % "\n".join(found))
	var copied: MapRules = rules.copied()
	copied.gates[0].kinds.append(&"treasure")
	check_equal(rules.gates[0].kinds.size(), 1, "a copy's gate table is its own")
