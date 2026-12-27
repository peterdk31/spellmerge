extends "res://tests/support/suite.gd"
## The mini boss lair (the owner, 2026-12-08: "Can we have a mini boss secret room?"): its kind
## (content/room_kinds/lair.tres: a secret door, one mini boss, the `lair` chest), the pools (a mini
## boss, `EnemyBase.is_mini_boss`, only in its own), and the crypt's line (`KindRule.replaces`): a
## lair stands in place of a secret room by chance, one a biome at most, only while a mini boss fights
## in the biome; where none can stand at a secret room's depth, the secret room stays. Every map is
## checked by the biome's rules, the secret ways (a hidden bridge, a seam, a rune) among them.
# unit-test-heavy

const RegistryScript := preload("res://core/registry/registry.gd")
const StandInMiniBoss := preload("res://tests/support/stand_in_mini_boss.gd")

## Seeds swept for the lair's share.
const SEEDS: int = 60

var _registry: RegistryScript = null


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func _crypt() -> RunDefinition:
	return _registry.get_resource(&"runs", &"crypt") as RunDefinition


## The registry's content, with the stand-in mini boss among its enemies from `min_depth` on (-1: none)
## as its only mini boss (the game's own, the Bound Three among them, are left out: each test's numbers
## are the stand-in's).
func _content(min_depth: int = 0) -> RunContent:
	var content: RunContent = _registry.run_content()
	var plain: Array[EnemyBase] = []
	for enemy: EnemyBase in content.enemies:
		# The castle's lair names its own, so the run cannot be made without it.
		if not enemy.is_mini_boss() or enemy.id == &"snuffer":
			plain.append(enemy)
	content.enemies = plain
	if min_depth >= 0:
		var heap: EnemyBase = StandInMiniBoss.make(_registry, &"crypt", min_depth)
		# Every biome of the run needs one for its lair.
		heap.biomes = [&"crypt", &"graveyard"] as Array[StringName]
		StandInMiniBoss.added(content, heap)
	return content


func test_the_lair_kind_is_a_secret_room_with_a_mini_boss_and_a_rare_chest() -> void:
	var lair := _registry.get_resource(&"room_kinds", &"lair") as RoomKind
	check(lair != null, "the lair kind is there")
	if lair == null:
		return
	check_equal(lair.problems(), PackedStringArray(), "the lair kind is sound")
	check_equal(lair.fill, RoomKind.FILL_MINI_BOSS, "filled with one mini boss")
	check_equal(lair.door, RoomKind.DOOR_SECRET, "entered by a secret, hidden and found as a secret room is")
	check_equal(lair.ends, RoomKind.END_ENEMIES_DOWN, "ends when its foes are down, adds and pieces too")
	check_equal(lair.rewards, &"lair", "its chest the lair's table")
	check(lair.holds_fight() and not lair.fills_with_enemies(), "a fight, but none of the fights' budget")
	check_equal(lair.symbol_pixels().size(), RoomKind.SYMBOL_SIDE * RoomKind.SYMBOL_SIDE, "a whole 7 x 7 symbol, its warning sign")
	check(lair.light != &"" and not Palette.OWNED.has(lair.light), "its sign in a light of its own the world may use")
	check(not _registry.run_content().templates_for(&"crypt", &"lair").is_empty(), "a crypt room hosts it")


func test_a_mini_boss_s_data_names_its_problems() -> void:
	var data: EnemyBase = StandInMiniBoss.make(_registry)
	check_equal(data.problems(), PackedStringArray(), "the stand-in is a sound mini boss")
	data.boss = false
	check(not data.problems().is_empty(), "a mini boss that is no boss (no bar, not stood at once) is named")
	data.boss = true
	data.biomes = [] as Array[StringName]
	check(not data.problems().is_empty(), "a mini boss of no biome is named")


func test_a_kind_rule_that_replaces_names_its_problems() -> void:
	var known: Array[StringName] = [&"secret", &"lair"]
	var rule := KindRule.make(&"lair", 1, -2)
	rule.max_per_run = 1
	rule.chance = 0.33
	rule.dead_end = true
	rule.replaces = &"secret"
	check_equal(rule.problems(known), PackedStringArray(), "a lair's line is sound")
	rule.replaces = &"lair"
	check(not rule.problems(known).is_empty(), "a line replacing its own kind is named")
	rule.replaces = &"vault"
	check(not rule.problems(known).is_empty(), "a line replacing a kind there is not is named")
	rule.replaces = &"secret"
	rule.least = 1
	check(not rule.problems(known).is_empty(), "a line replacing another with a least of its own is named")
	rule.least = 0
	rule.chance = 0.0
	check(not rule.problems(known).is_empty(), "a line replacing another with no chance is named")


func test_the_crypt_names_a_lair_line_that_does_not_fit_its_table() -> void:
	var crypt := _crypt().duplicate(true) as RunDefinition
	var content: RunContent = _content()
	var shapes: Dictionary = _registry.run_shapes(_crypt())
	check_equal(crypt.biome_problems(content, shapes), PackedStringArray(), "the crypt with a mini boss is sound")
	var line: KindRule = crypt.biomes[0].line_of(&"lair")
	check(line != null and line.replaces == &"secret" and line.max_per_run == 1 and not line.required, "the crypt's lair line replaces a secret room, one a biome, not required")
	check(absf(line.chance - 0.33) < 0.01, "about one secret room in three")
	line.dead_end = false
	check(not crypt.biome_problems(content, shapes).is_empty(), "a lair that is no dead end where the secret room is one is named")
	line.dead_end = true
	line.first_row = 0
	check(not crypt.biome_problems(content, shapes).is_empty(), "a lair standing at rows the secret room does not is named")
	line.first_row = 1
	line.replaces = &"shop_of_bones"
	check(not crypt.biome_problems(content, shapes).is_empty(), "a lair replacing no line is named")


func test_a_mini_boss_fights_only_in_its_own_pool() -> void:
	var content: RunContent = _content()
	var ids := func(pool: Array[EnemyBase]) -> Array[StringName]:
		var out: Array[StringName] = []
		for enemy: EnemyBase in pool:
			out.append(enemy.id)
		return out
	for depth in [0, 3, 8]:
		check(not (ids.call(content.enemy_pool(&"crypt", depth)) as Array).has(StandInMiniBoss.ID), "depth %d: no mini boss in a fight's budget" % depth)
		check(not (ids.call(content.boss_pool(&"crypt", depth)) as Array).has(StandInMiniBoss.ID), "depth %d: no mini boss at the way's end, its boss flag or not" % depth)
		check_equal(ids.call(content.mini_boss_pool(&"crypt", depth)), [StandInMiniBoss.ID] as Array[StringName], "depth %d: the mini boss pool" % depth)
	check(content.mini_boss_pool(&"tundra", 3).is_empty(), "a biome it does not name has none")


## With no mini boss of the crypt, its line is left out and the crypt is as before: no lair.
func test_no_lair_without_a_mini_boss() -> void:
	var crypt: RunDefinition = _crypt()
	var content: RunContent = _content(-1)
	var shapes: Dictionary = _registry.run_shapes(_crypt())
	check(not crypt.biomes[0].biome_lines(content, shapes).has(crypt.biomes[0].line_of(&"lair")), "the lair's line left out")
	check_equal(crypt.biome_problems(content, shapes), PackedStringArray(), "and the crypt sound")
	for seed_value in 12:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value))
		check(map.is_made() and not map.room_kinds.has(&"lair"), "seed %d: no lair" % seed_value)
		check(map.room_kinds.has(&"secret"), "seed %d: its secret room" % seed_value)


## With a mini boss of the crypt: a lair in about the expected share of seeds (each secret room by 0.33,
## one or two secret rooms a biome: about 0.44), never two, only where a secret room would stand
## (the lair and the secret rooms together the secret line's one or two), a dead end entered by a
## secret way, filled with the mini boss; every map sound.
func test_a_lair_stands_in_place_of_a_secret_room_now_and_then() -> void:
	var crypt: RunDefinition = _crypt()
	var content: RunContent = _content()
	var shapes: Dictionary = _registry.run_shapes(_crypt())
	var rules: MapRules = crypt.biomes[0]
	var with_lair: int = 0
	var ways: Dictionary = {}
	for seed_value in SEEDS:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value), 1 + seed_value % 4)
		check(map.is_made(), "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
		if not map.is_made():
			continue
		check_equal(map.problems(shapes) + BiomeGenerator.rule_problems(map, rules, content, shapes), PackedStringArray(), "seed %d: sound" % seed_value)
		var lairs: int = map.room_kinds.count(&"lair")
		var secrets: int = map.room_kinds.count(&"secret")
		check(lairs <= 1, "seed %d: one lair at most (%d)" % [seed_value, lairs])
		check(lairs + secrets >= 1 and lairs + secrets <= 2, "seed %d: the lair only in a secret room's place (%d lairs, %d secret rooms)" % [seed_value, lairs, secrets])
		if lairs == 0:
			continue
		with_lair += 1
		var room: int = map.room_kinds.find(&"lair")
		check_equal(map.joins_of(room), 1, "seed %d: the lair a dead end" % seed_value)
		check_equal(map.enemies_of(room), [StandInMiniBoss.ID] as Array[StringName], "seed %d: the lair holds its mini boss alone" % seed_value)
		ways[_way_into(map, room, shapes)] = true
	var share: float = float(with_lair) / float(SEEDS)
	check(share > 0.25 and share < 0.65, "a lair in about 0.44 of the maps: %d of %d" % [with_lair, SEEDS])
	check(ways.size() >= 2, "the lair reached by more than one of the secret ways: %s" % [ways.keys()])


## A mini boss that fights only deeper than any secret room stands: its lair cannot be placed, so a
## secret room stands there instead and every map keeps its rules.
func test_a_lair_with_no_depth_to_stand_at_is_a_secret_room_after_all() -> void:
	var crypt: RunDefinition = _crypt()
	var content: RunContent = _content(30)
	var shapes: Dictionary = _registry.run_shapes(_crypt())
	check_equal(crypt.biome_problems(content, shapes), PackedStringArray(), "the crypt sound")
	for seed_value in 16:
		var map: BiomeMap = BiomeGenerator.generate(crypt, content, shapes, Sim.seeded(seed_value))
		check(map.is_made(), "seed %d: made (%s)" % [seed_value, "\n".join(map.not_made)])
		if not map.is_made():
			continue
		check(not map.room_kinds.has(&"lair"), "seed %d: no lair" % seed_value)
		check(map.room_kinds.has(&"secret"), "seed %d: the secret room stays" % seed_value)
		check_equal(BiomeGenerator.rule_problems(map, crypt.biomes[0], content, shapes), PackedStringArray(), "seed %d: sound" % seed_value)


## How room `room` is reached: `rune`, `seam` or `bridge`.
static func _way_into(map: BiomeMap, room: int, shapes: Dictionary) -> String:
	for rune in map.runes():
		if map.rune_room(rune, 1) == room:
			return "rune"
	for bridge in map.bridges():
		if map.end_room(bridge, 0) == room or map.end_room(bridge, 1) == room:
			var shape: PieceShape = shapes.get(map.bridge_templates[bridge]) as PieceShape
			return "seam" if shape != null and shape.seam else "bridge"
	return "none"
