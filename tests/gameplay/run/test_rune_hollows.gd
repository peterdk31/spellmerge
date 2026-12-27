extends "res://tests/support/suite.gd"
## The Rune Hollows in the crypt's maps (meta progression MP5c, docs/milestones/meta-progression.md,
## "Where it comes from", 1, "How often"): its kind table's line (`least` 1, `chance` 0.5, `max_per_run`
## 3, from the third row, a dead end off the way), so every biome holds one to three, about two, each a
## dead end of one join, off every shortest way to the boss, its foes all elites, in a template tagged
## with the kind; the map stays sound by the generator's own rules.

const RegistryScript := preload("res://core/registry/registry.gd")

const SEEDS: int = 40
const HOLLOW: StringName = &"rune_hollow"


func _sim(seed_value: int) -> Sim:
	return Sim.seeded(seed_value)


func test_the_crypt_s_kind_table_places_its_hollows() -> void:
	var registry: Node = root.get_node("Registry")
	var crypt := registry.get_resource(&"runs", &"crypt") as RunDefinition
	var content: RunContent = registry.run_content()
	var shapes: Dictionary = registry.run_shapes(crypt)
	for rules: MapRules in crypt.biomes:
		# The run ends in its last place, the wizard's castle: it is not a place to look for runes in.
		if rules.level_id() == crypt.world.last_level:
			continue
		var line: KindRule = null
		for rule: KindRule in rules.kinds:
			if rule.kind == HOLLOW:
				line = rule
		check(line != null, "%s's kind table has the Hollow's line" % rules.level)
		if line != null:
			check_equal([line.least, line.chance, line.max_per_run, line.first_row, line.dead_end, line.off_way, line.required], [1, 0.5, 3, 2, true, true, true], "%s: least 1, chance 0.5, at most 3, from the third row, a dead end off the way" % rules.level)
	var tagged: Dictionary = {}
	for template: Resource in registry.get_all(&"rooms"):
		var room := template as RoomBase
		if room != null and room.kinds.has(HOLLOW):
			tagged[room.id] = true
	check(tagged.size() >= 2, "two crypt templates host it at least: %s" % [tagged.keys()])
	var rules: MapRules = crypt.biomes[0]
	var counts: Dictionary = {}
	var total: int = 0
	for seed_value in SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, _sim(seed_value), 1 + seed_value % 4)
		if not map.is_made():
			check(false, "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
			continue
		var problems: PackedStringArray = map.problems(shapes) + BiomeGenerator.rule_problems(map, rules, content, shapes)
		if not problems.is_empty():
			check(false, "seed %d: %s" % [seed_value, "\n".join(problems)])
			continue
		var count: int = map.room_kinds.count(HOLLOW)
		counts[count] = int(counts.get(count, 0)) + 1
		total += count
		check(count >= 1 and count <= 3, "seed %d: one to three Hollows (%d)" % [seed_value, count])
		var boss: int = map.room_kinds.find(&"boss")
		var off: PackedInt32Array = map.way_distances(boss)
		for room in map.rooms():
			if map.room_kinds[room] != HOLLOW:
				continue
			check_equal(map.joins_of(room), 1, "seed %d: Hollow %d is a dead end" % [seed_value, room])
			check(off[room] > 0, "seed %d: Hollow %d is off the way to the boss" % [seed_value, room])
			check(tagged.has(map.room_templates[room]), "seed %d: Hollow %d stands in a tagged template (%s)" % [seed_value, room, map.room_templates[room]])
			check(not map.enemies_of(room).is_empty() and not map.elites_of(room).has(&""), "seed %d: Hollow %d's foes are all elites" % [seed_value, room])
	check(counts.size() >= 2, "the count varies: %s" % [counts])
	var average: float = float(total) / float(SEEDS)
	check(average > 1.2 and average < 2.6, "about two a biome (%.2f)" % average)
