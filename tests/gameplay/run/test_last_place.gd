extends "res://tests/support/suite.gd"
## A world with a last place (the wizard's castle CS8b; `WorldRules.last_level`, `MapRules.way_kinds`,
## `KindRule.foes`), made from the crypt's run: over many seeds every world is made and
## keeps its rules (`WorldGenerator.rule_problems`), the place comes last behind one door, its three
## bosses stand in their order on the one way through it, and the mini boss may be passed; the castle's
## own trial plays the same table; and the rule checks name what a run file gets wrong.
##
## The seeds take seconds: the runner plays the file in processes of their own (tests/support/suite.gd):
# unit-test-shards: 4

const RegistryScript := preload("res://core/registry/registry.gd")
const CRYPT: StringName = &"crypt"
## The castle alone, from the developer menu.
const TRIAL: StringName = &"wizards_castle_trial"
## Seeds each of the tests over many worlds makes.
const SEEDS: int = 4
const PLACE: int = 4
const ROOMS: Array[StringName] = [&"castle_doorstep", &"castle_hall", &"castle_corridor", &"castle_kitchen", &"castle_wax", &"castle_post", &"castle_table", &"castle_library", &"castle_round", &"castle_stairs", &"castle_roof", &"castle_cupboard", &"wizards_room"]
const FOES: Array[StringName] = [&"crutch", &"lightning_rod", &"favourite"]

var _registry: RegistryScript = null
var _run: RunDefinition = null
var _content: RunContent = null
var _shapes: Dictionary = {}


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_run = _registry.get_resource(&"runs", CRYPT) as RunDefinition
	_content = _registry.run_content()
	_shapes = _registry.run_shapes(_run)


func _sound_worlds(from_seed: int) -> void:
	for seed_value in range(from_seed, from_seed + SEEDS):
		var world: WorldMap = WorldGenerator.generate(_run, _content, _shapes, Sim.seeded(seed_value), 1)
		check(world.is_made(), "seed %d: made" % seed_value)
		if not world.is_made():
			continue
		check_equal(WorldGenerator.rule_problems(world, _run, _content, _shapes), PackedStringArray(), "seed %d: keeps its rules" % seed_value)
		_check_place(world.combined(), "seed %d" % seed_value)


func test_worlds_keep_their_rules() -> void:
	_sound_worlds(0)


func test_more_worlds_keep_their_rules() -> void:
	_sound_worlds(100)


func test_still_more_worlds_keep_their_rules() -> void:
	_sound_worlds(200)


## Regression: about one run in 165 had its start biome alone, as a boss room there left no doorway to go on by
## and its map was made afresh three times at most.
func test_a_start_that_leaves_no_way_on_is_made_afresh_until_it_does() -> void:
	for seed_value: int in [1092, 1186]:
		var sim: Sim = Sim.seeded(seed_value)
		var played: RunDefinition = _run.for_sim(_content, sim)
		var world: WorldMap = WorldGenerator.generate(played, _content, _shapes, sim, 1)
		check(world.is_made(), "seed %d: made (%s)" % [seed_value, "; ".join(world.not_made)])
		check_equal(WorldGenerator.rule_problems(world, played, _content, _shapes), PackedStringArray(), "seed %d: keeps its rules" % seed_value)


## The last place of `map`: 13 rooms past the one it is entered by, one join in, its bosses in order.
func _check_place(map: BiomeMap, name_of: String) -> void:
	var first: int = map.first_room(PLACE)
	var end: int = map.first_room(PLACE + 1)
	check_equal(end - first, 14, "%s: 13 rooms past the way in" % name_of)
	var joined: int = 0
	for bridge in map.bridges():
		if map.join_of(bridge) == BiomeMap.JOIN_NONE:
			continue
		var a: int = map.biome_of(map.end_room(bridge, 0))
		var b: int = map.biome_of(map.end_room(bridge, 1))
		if a == PLACE or b == PLACE:
			joined += 1
			check(map.join_of(bridge) == BiomeMap.JOIN_MAIN and mini(a, b) == PLACE - 1, "%s: its door is the main join from the place before" % name_of)
	check_equal(joined, 1, "%s: one way in" % name_of)
	_check_flap(map, name_of)
	var fights: int = 0
	for room in range(first, end):
		fights += 1 if map.room_kinds[room] == &"fight" else 0
	check_equal(fights, 6, "%s: six fight rooms" % name_of)
	_check_rooms(map, name_of)
	var bosses := WorldBosses.new()
	bosses.begin(map, _is_boss.bind(map))
	var here: Array[int] = []
	for at in bosses.rooms.size():
		if bosses.places[at] == PLACE:
			here.append(bosses.rooms[at])
	check_equal(here.size(), 3, "%s: three bosses" % name_of)
	for at in mini(here.size(), 3):
		check(map.enemies_of(here[at]).has(FOES[at]), "%s: boss %d is %s, not %s" % [name_of, at + 1, FOES[at], map.enemies_of(here[at])])


## Each of its rooms is there, the six fights each once, and the Snuffer's is a dead end: it
## may be walked past.
func _check_rooms(map: BiomeMap, name_of: String) -> void:
	var laid: Array[StringName] = []
	for room in range(map.first_room(PLACE), map.first_room(PLACE + 1)):
		laid.append(map.room_templates[room])
		if map.room_templates[room] == &"castle_round":
			check_equal(map.joins_of(room), 1, "%s: %s may be walked past" % [name_of, map.room_templates[room]])
	for own: StringName in ROOMS:
		check_equal(laid.count(own), 1, "%s: one %s" % [name_of, own])


## The place is entered by the castle's doorstep, whose one way on is the flap, into the hall (CS8a); neither is ever laid
## upside down, and the flap's way is laid nowhere else.
func _check_flap(map: BiomeMap, name_of: String) -> void:
	var step: int = map.first_room(PLACE)
	var hall: int = map.room_behind(PLACE, _shapes)
	check_equal([map.room_templates[step], map.room_templates[hall]], [&"castle_doorstep", &"castle_hall"], "%s: the doorstep, then the hall" % name_of)
	check_equal(map.joins_of(step), 2, "%s: the way in and the flap" % name_of)
	check_equal(map.bridge_templates.count(&"castle_flap_way"), 1, "%s: one flap" % name_of)
	for room in map.rooms():
		if (_shapes[map.room_templates[room]] as PieceShape).upright:
			check(map.room_mirrors[room] & PieceShape.MIRROR_Y == 0, "%s: room %d stands upright" % [name_of, room])


func _is_boss(room: int, map: BiomeMap) -> bool:
	var kind: RoomKind = _content.kind(map.room_kinds[room])
	return kind != null and kind.fill == RoomKind.FILL_BOSS


func test_the_trial_is_the_castle_alone_by_the_same_table() -> void:
	var trial := _registry.get_resource(&"runs", TRIAL) as RunDefinition
	check(trial.trial and trial.biomes.size() == 1, "one place, from the developer menu")
	check_equal(_values(trial.biomes[0]), _values(_run.biomes[PLACE]), "its table is the crypt run's")


## `value` as plain data: a resource as its script's members, so two can be compared.
func _values(value: Variant) -> Variant:
	if value is Array:
		return (value as Array).map(_values)
	if not value is Resource:
		return value
	var found: Dictionary = {}
	for property: Dictionary in (value as Resource).get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			found[property.name] = _values((value as Resource).get(property.name))
	return found


func test_the_run_can_be_made() -> void:
	check_equal(_run.last_place(), PLACE, "its last place is the last")
	check_equal(_run.biome_problems(_content, _shapes), PackedStringArray(), "no problems")


func _names(run: RunDefinition, part: String) -> void:
	var problems: PackedStringArray = run.biome_problems(_content, _shapes)
	check(Array(problems).any(func(problem: String) -> bool: return problem.contains(part)), "'%s' is named, of %s" % [part, problems])


func test_a_last_place_that_is_not_the_last_is_named() -> void:
	var run: RunDefinition = _run.copied()
	run.world.last_level = &"gardens"
	_names(run, "last_level")
	run.world.last_level = &"castle"
	run.world.last_ending = &"no_such_ending"
	_names(run, "last_ending")


func test_a_written_way_that_cannot_be_laid_is_named() -> void:
	var run: RunDefinition = _run.copied()
	run.biomes[PLACE].way_kinds.append(&"shop")
	_names(run, "'shop', whose line is")
	run = _run.copied()
	run.biomes[PLACE].way_kinds.append(&"fight")
	_names(run, "'fight' 7 times")
	run = _run.copied()
	run.biomes[PLACE].way_kinds.erase(&"boss_second")
	_names(run, "'boss_second' is a boss's before the way's end")


func test_a_foe_nobody_knows_is_named() -> void:
	var run: RunDefinition = _run.copied()
	run.biomes[PLACE].line_of(&"boss_first").foes = [&"no_such_boss"] as Array[StringName]
	_names(run, "no_such_boss")
	# Nor may a boss's room be filled by one who is no boss.
	run.biomes[PLACE].line_of(&"boss_first").foes = [&"bound_three"] as Array[StringName]
	_names(run, "bound_three")
