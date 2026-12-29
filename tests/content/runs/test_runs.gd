extends "res://tests/support/suite.gd"
## The runs and what they are made of (run generation RG1, docs/milestones/run-generation.md): every
## run definition's rules can make a map from the content there is, every room kind and every room
## template is sound, and the crypt run is found with the crypt's rooms and enemies. Deleting a
## room, an enemy or a boss keeps this passing while the run can still be made, and names what is
## missing when it cannot (`Registry.validate_runs`).
const RegistryScript := preload("res://core/registry/registry.gd")

var _registry: RegistryScript = null


func before_each() -> void:
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()


func test_every_run_can_be_made_from_the_content() -> void:
	check(not _registry.get_all(&"runs").is_empty(), "at least one run is defined")
	check_equal(_registry.validate_runs(), PackedStringArray(), "every run, room kind and template is sound")


## A trial of one room lays the first that hosts its kind: a new room of that place would take its turn (the castle's
## front door opened on the Broom Cupboard, 2026-12-26). So where several do, it names its own (`MapRules.start_room`).
func test_a_trial_of_one_room_of_the_castle_says_which() -> void:
	var content: RunContent = _registry.run_content()
	var seen: int = 0
	for item: Resource in _registry.get_all(&"runs"):
		var run := item as RunDefinition
		if run == null or run.is_chambers() or run.biomes.is_empty() or run.biomes[0].biome != &"castle" or not run.biomes[0].start_only():
			continue
		seen += 1
		var rules: MapRules = run.biomes[0]
		var shapes: Dictionary = _registry.run_shapes(run)
		check(rules.start_room != &"" or rules.biome_templates(content, shapes, rules.start_kind, 0).size() == 1, "%s: which of the rooms of the kind '%s'" % [run.id, rules.start_kind])
	check(seen > 10, "the castle's trials are found: %d" % seen)
	var door := _registry.get_resource(&"runs", &"front_door_trial") as RunDefinition
	check_equal(door.biomes[0].lone_room(content, _registry.run_shapes(door)).id, &"castle_doorstep", "the front door's is the doorstep")


func test_the_crypt_run_has_its_biome_s_rooms() -> void:
	var crypt := _registry.get_resource(&"runs", &"crypt") as RunDefinition
	check(crypt != null and crypt.biomes.size() == 5, "the crypt run, its five levels")
	if crypt == null or crypt.biomes.is_empty():
		return
	var rules: MapRules = crypt.biomes[0]
	var content: RunContent = _registry.run_content()
	var shapes: Dictionary = _registry.run_shapes(crypt)
	check(rules.biome_templates(content, shapes, &"fight", 2).size() >= rules.fights_on_way, "the crypt has a two-socket fight room for every fight on the way")
	check_equal(rules.biome_templates(content, shapes, rules.start_kind, 1).size(), 1, "its start room")
	check_equal(rules.biome_templates(content, shapes, &"boss", 1).size(), 1, "its boss's room, with a socket")
	# The short bridges (the owner, 2026-12-08): a 64 px neck each way, and nothing longer.
	var ids: Array[StringName] = []
	for walkway: RoomBase in rules.biome_walkways(content, shapes):
		ids.append(walkway.id)
		check(MapRules.bridge_walk(shapes[walkway.id]) <= rules.longest_bridge, "%s walks no further than the crypt's longest bridge" % walkway.id)
	check_equal(ids, [&"crypt_bridge_64", &"crypt_bridge_v64"] as Array[StringName], "the crypt's bridges: the short neck west to east and north to south")
	check_equal(rules.room_gap, 0.0, "its rooms almost wall to wall, each template's own dark border between them")


func test_rooms_for_no_run_host_no_kind() -> void:
	for id: StringName in [&"hub"]:
		var room := _registry.get_resource(&"rooms", id) as RoomBase
		check(room != null and room.kinds.is_empty(), "%s is offered for no run" % id)


func test_the_room_kinds_are_not_rooms() -> void:
	# Room kinds have a folder of their own, so a list of rooms never holds one.
	for item: Resource in _registry.get_all(&"rooms"):
		check(item is RoomBase, "%s under rooms is a room" % item.resource_path)
	check(_registry.get_resource(&"room_kinds", &"fight") is RoomKind, "the fight kind is found")
	check(_registry.get_resource(&"room_kinds", &"boss") is RoomKind, "the boss kind is found")


## The beach and jungle is the third place of every kind of run (docs/milestones/third-place.md, BJ4),
## with the Castaway in its hall and the Fishing Rod halfway or in its lair.
func test_every_run_goes_on_to_the_lost_shore() -> void:
	var content: RunContent = _registry.run_content()
	for id: StringName in [&"crypt", &"chambers", &"chambers_long"]:
		var played := _registry.get_resource(&"runs", id) as RunDefinition
		check(played.world_biomes() >= 3, "%s: three places or more" % id)
		var rules: MapRules = played.level_rules()[2]
		check_equal([rules.biome, rules.display_name], [&"shore", "The Lost Shore"], "%s: the third the beach" % id)
		var shapes: Dictionary = _registry.run_shapes(played)
		check(rules.biome_templates(content, shapes, &"boss", 1).any(func(room: RoomBase) -> bool: return room.id == &"boss_castaway"), "%s: its boss's hall" % id)
		if played.is_chambers():
			check(played.chambers[2].mini_boss_row > 0, "%s: a mini boss halfway" % id)
			var rows: int = played.chambers.reduce(func(sum: int, level: ChamberRules) -> int: return sum + level.rows, 0)
			check(played.chambers.all(func(level: ChamberRules) -> bool: return level.rules.scale_depth == rows - 1), "%s: the scaling ends at the last boss, for every level" % id)
	for pair: Array in [[&"castaway", &"boss"], [&"fishing_rod", &"mini boss"]]:
		check((_registry.get_resource(&"bosses", pair[0]) as EnemyBase).biomes.has(&"shore"), "%s is the beach's %s" % pair)


## The Castaway is lighter for a party in the chambers (docs/milestones/third-place.md), and he alone.
func test_the_chambers_weigh_the_castaway_by_the_players() -> void:
	for id: StringName in [&"chambers", &"chambers_long", &"shore_chambers"]:
		var run := _registry.get_resource(&"runs", id) as RunDefinition
		for level: ChamberRules in run.chambers:
			var weighed: bool = level.rules.level_id() == &"shore"
			check_equal(level.row_scale(level.rows - 1, 1), 1.0, "%s, %s: one player's boss as it is" % [id, level.rules.level_id()])
			for players in range(2, RunScaling.MOST_PLAYERS + 1):
				check_equal(level.row_scale(level.rows - 1, players) < 1.0, weighed, "%s, %s: its boss with %d" % [id, level.rules.level_id(), players])


## The castle gardens are the fourth place of every run (docs/milestones/castle-gardens.md), before the wizard's castle:
## in the chamber runs with the Rake halfway and the Shears in its hall, in the world run with the Rake in its lair; every kind of room of their own but what they borrow.
func test_every_run_has_the_castle_gardens_fourth() -> void:
	var content: RunContent = _registry.run_content()
	for id: StringName in [&"crypt", &"chambers", &"chambers_long"]:
		var played := _registry.get_resource(&"runs", id) as RunDefinition
		check_equal(played.world_biomes(), 5, "%s: its levels" % id)
		var rules: MapRules = played.level_rules()[3]
		check_equal([rules.biome, rules.display_name], [&"gardens", "The Castle Gardens"], "%s: the fourth the gardens" % id)
		if played.is_chambers():
			check(played.chambers[3].mini_boss_row > 0, "%s: a mini boss halfway" % id)
		else:
			check_equal(played.last_place(), 4, "%s: the last place never moves" % id)
		check_equal(played.level_rules()[-1].biome, &"castle", "%s: the last the wizard's castle" % id)
		var shapes: Dictionary = _registry.run_shapes(played)
		for pair: Array in [[&"boss", &"boss_shears"], [&"lair", &"rake_lawn"], [&"rest", &"gardens_rest"], [&"shop", &"gardens_shop"]]:
			var stands: Array[RoomBase] = rules.biome_templates(content, shapes, pair[0], 1)
			check(stands.size() > 0 and stands.all(func(room: RoomBase) -> bool: return room.biome == &"gardens"), "%s: its own %s" % [id, pair[0]])
			check(stands.any(func(room: RoomBase) -> bool: return room.id == pair[1]), "%s: %s" % [id, pair[1]])
	for boss: StringName in [&"rake", &"shears"]:
		check((_registry.get_resource(&"bosses", boss) as EnemyBase).biomes == ([&"gardens"] as Array[StringName]), "%s is the gardens' alone" % boss)


## How hard the bosses hit, place by place (the owner, 2026-12-29: "bosses should hit harder"): never less from a place
## to the next, the first as their data says, and the same in every run of all five. The elites and the others too, less
## than the bosses ("a bit more for each place, up to about 1.4 times in the last").
func test_the_foes_hit_harder_from_place_to_place() -> void:
	var tables: Array[PackedFloat32Array] = []
	for id: StringName in [&"chambers", &"chambers_long", &"crypt"]:
		var run := _registry.get_resource(&"runs", id) as RunDefinition
		check_equal(run.scaling.per_place.size(), run.chambers.size() if run.is_chambers() else run.biomes.size(), "%s: a row a place" % id)
		tables.append(run.scaling.harm_table())
		var before: float = 1.0
		var least: float = 1.0
		var at: int = 0
		for place: PlaceHarm in run.scaling.per_place:
			check(place.bosses >= before and place.bosses <= 2.0, "%s: x%s after x%s" % [id, place.bosses, before])
			check(place.elites <= place.bosses and place.others <= place.bosses, "%s: nobody more than the bosses" % id)
			at += 1
			check(place.others >= least and place.others <= 1.4, "%s: the others x%s" % [id, place.others])
			# An elite's rolled staffs grow by themselves: with that, as much harder as the others.
			var whole: float = place.elites * _staffs_grown(at)
			check(absf(whole - place.others) <= 0.05, "%s, place %d: the elites x%.2f in all, the others x%s" % [id, at, whole, place.others])
			least = place.others
			before = place.bosses
		check_equal(run.scaling.per_place[0].bosses, 1.0, "%s: the first place's as their data says" % id)
	check(tables[0] == tables[1] and tables[0] == tables[2], "one table for them all")
	for trial: Array in [[&"shore_chambers", 2], [&"gardens_chambers", 3], [&"wizards_castle_trial", 4]]:
		var alone := (_registry.get_resource(&"runs", trial[0]) as RunDefinition).scaling.harm_table()
		var row: PackedFloat32Array = tables[0].slice(trial[1] * 3, trial[1] * 3 + 3)
		# A run of one place rolls its elites' staffs as the first place's, so its factor alone makes them harder.
		row[1] = row[2]
		check_equal(alone, row, "%s: its place's row" % trial[0])


## How much harder the staffs elites are given hit in the `place`th place than the same rolls in the first.
func _staffs_grown(place: int) -> float:
	var whole: float = 0.0
	var count: int = 0
	for tier: StringName in EliteStaffs.TIER_RULES:
		var rules := _registry.get_resource(StaffRoll.FOLDER, tier) as StaffRollRules
		for roll in 60:
			var dice: PackedFloat64Array = StaffRoll.dice_of(Sim.seeded(17), &"grown", 0, roll)
			whole += StaffRoll.roll(rules, dice, null, place).rolled.damage_mult / StaffRoll.roll(rules, dice).rolled.damage_mult
			count += 1
	return whole / count


## Those measured as hard enough already keep their own numbers: the Wizard and the Favourite whole, and the Lightning
## Rod's Call, and the Blowpipe (its power is for its one dart, and an elite's rolled staffs would pass 35 with more).
func test_who_hits_as_hard_wherever_they_stand() -> void:
	var own_bodies: Array[StringName] = []
	var own_staffs: Array[String] = []
	for item: Resource in _registry.get_all(&"bosses") + _registry.get_all(&"enemies"):
		var boss := item as EnemyBase
		if boss.own_harm:
			own_bodies.append(boss.id)
		var lists: Array = [boss.staffs]
		for phase: EnemyPhase in boss.phases:
			lists.append(phase.staffs)
		for list: Array in lists:
			for entry: StaffCards in list:
				if entry.staff.own_harm and not own_staffs.has(entry.staff.display_name):
					own_staffs.append(entry.staff.display_name)
	own_bodies.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	check_equal(own_bodies, [&"blowpipe", &"favourite", &"wizard"] as Array[StringName], "the bodies")
	check_equal(own_staffs, ["The Call"] as Array[String], "the staffs")
