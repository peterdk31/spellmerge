extends "res://tests/support/suite.gd"
## A chamber run's making (docs/milestones/chamber-runs.md, CH1b; `ChamberGenerator`, `ChamberRules`):
## over many seeds every map keeps its rules (rows that all reach the boss, templates that fit their
## doors, none repeated while one that fits stood in no room, breathers where they are named), the same
## seed makes the same map, one level's rolls never shift another's, the choices behind a room's doors
## differ while the table has more to give, the rooms stand past what a view shows, what means nothing
## in rows is named, and a world run's lookups never see a chamber kind.
##
## The rooms and foes are the content's as they are now, so nothing here is pinned to a seed's rooms.

const RegistryScript := preload("res://core/registry/registry.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const StandInMiniBoss := preload("res://tests/support/stand_in_mini_boss.gd")
const PartyCameraScript := preload("res://gameplay/feel/party_camera.gd")

const SEEDS: int = 40

var _registry: RegistryScript = null
var _run: RunDefinition = null
var _content: RunContent = null
var _shapes: Dictionary = {}


func before_each() -> void:
	super.before_each()
	_registry = own(RegistryScript.new()) as RegistryScript
	_registry.scan()
	_run = ChamberMaps.definition(_registry).copied()
	_content = _registry.run_content()
	_shapes = _registry.run_shapes(_run)


func _map(seed_value: int, players: int = 1) -> ChamberMap:
	return ChamberGenerator.generate(_run, _content, _shapes, Sim.seeded(seed_value), players)


func test_the_run_is_five_levels() -> void:
	check_equal(_run.biome_problems(_content, _shapes), PackedStringArray(), "the chamber run can be made")
	check(_run.is_chambers() and _run.biomes.is_empty(), "it is a chamber run, with no biome maps")
	check_equal(_run.level_rules().map(func(rules: MapRules) -> StringName: return rules.biome), [&"crypt", &"graveyard", &"shore", &"gardens", &"castle"], "the Vaults, the Graveyard, the Lost Shore, the gardens, then the castle")
	check_equal(_run.world_biomes(), 5, "all held")
	var last: int = _rows() - 1
	for rules: MapRules in _run.level_rules():
		check_equal(rules.scale_depth, last, "%s: the scaling goes on to the run's last row" % rules.level_id())


## The run's rows, all its levels'.
func _rows() -> int:
	var rows: int = 0
	for level: ChamberRules in _run.chambers:
		rows += level.rows
	return rows


func test_every_map_keeps_its_rules() -> void:
	for seed_value in SEEDS:
		var map: ChamberMap = _map(seed_value)
		check(map.is_made(), "seed %d: made: %s" % [seed_value, map.not_made])
		check_equal(map.problems(_shapes), PackedStringArray(), "seed %d: a sound map" % seed_value)
		check_equal(ChamberGenerator.rule_problems(map, _run, _content, _shapes), PackedStringArray(), "seed %d: its rules kept" % seed_value)
		for level in _run.chambers.size():
			var boss: int = map.first_room(level + 1) - 1
			check_equal(map.room_kinds[boss], &"boss", "seed %d: level %d ends at its boss" % [seed_value, level])
			var rest: PackedInt32Array = ChamberGenerator.rooms_in(map, level, _run.chambers[level].rows - 2)
			check(rest.size() == 1 and map.room_kinds[rest[0]] == &"rest", "seed %d: a rest room before level %d's boss" % [seed_value, level])
		check_equal(map.leads_to(map.first_room(1) - 1), PackedInt32Array([map.first_room(1)]), "seed %d: the first boss's door leads to the second level" % seed_value)
		check_equal(map.room_kinds[map.first_room(1)], &"rest", "seed %d: into a rest room" % seed_value)
		check(map.is_end(map.rooms() - 1), "seed %d: the last boss's room has no door on" % seed_value)
		for room in map.rooms():
			var foes: bool = _content.kind(map.room_kinds[room]).holds_fight()
			check(map.enemies_of(room).is_empty() != foes, "seed %d: room %d (%s) filled as its kind is" % [seed_value, room, map.room_kinds[room]])


## The owner, 2026-12-24: "there should be a mini boss when halfway through each biome". Both lengths,
## every level: the middle row is the mini boss's one room, every door of the row before leads to it, a
## breather stands just before it, and there is one a level.
func test_every_level_has_its_mini_boss_halfway() -> void:
	for id: StringName in [&"chambers", &"chambers_long"]:
		var run := _registry.get_resource(&"runs", id) as RunDefinition
		var shapes: Dictionary = _registry.run_shapes(run)
		for level: ChamberRules in run.chambers:
			# The castle's comes a row later: the pair and three rows of fights before its shop.
			check_equal(level.mini_boss_row, 6 if level.rules.level_id() == &"castle" else (level.rows - 1) / 2, "%s, %s: its middle row" % [id, level.rules.level_id()])
			check(level.breather_at(level.mini_boss_row - 1) != null, "%s: a breather just before it" % id)
		for seed_value in SEEDS:
			var map: ChamberMap = ChamberGenerator.generate(run, _content, shapes, Sim.seeded(seed_value), 1 + seed_value % 4)
			check_equal(ChamberGenerator.rule_problems(map, run, _content, shapes), PackedStringArray(), "%s, seed %d: its rules kept" % [id, seed_value])
			for level in run.chambers.size():
				var row: int = run.chambers[level].mini_boss_row
				var rooms: PackedInt32Array = ChamberGenerator.rooms_in(map, level, row)
				var before: PackedInt32Array = ChamberGenerator.rooms_in(map, level, row - 1)
				var named: String = "%s, seed %d, level %d" % [id, seed_value, level]
				check(rooms.size() == 1 and map.room_kinds[rooms[0]] == &"chamber_mini_boss", "%s: one room, the mini boss's" % named)
				for room: int in before:
					check_equal(map.leads_to(room), rooms, "%s: room %d's one door leads to it" % [named, room])
				var foes: Array[StringName] = map.enemies_of(rooms[0])
				check(foes.size() == 1 and _content.enemies.any(func(foe: EnemyBase) -> bool: return foe.id == foes[0] and foe.is_mini_boss()), "%s: a mini boss stands in it (%s)" % [named, foes])
			check_equal(map.room_kinds.count(&"chamber_mini_boss"), run.chambers.size(), "%s, seed %d: one a level" % [id, seed_value])


## The wizard's castle, the last level (docs/milestones/wizards-castle.md, "In the chamber runs"): its story in a row
## each, and between them all six of its fight rooms, two doors a row, so a party has a choice and sees no room twice.
func test_the_castle_is_walked_in_its_order_and_no_room_comes_twice() -> void:
	for id: StringName in [&"chambers", &"chambers_long"]:
		var run := _registry.get_resource(&"runs", id) as RunDefinition
		var shapes: Dictionary = _registry.run_shapes(run)
		var castle: int = run.chambers.size() - 1
		for seed_value in SEEDS:
			var map: ChamberMap = ChamberGenerator.generate(run, _content, shapes, Sim.seeded(seed_value))
			var named: String = "%s, seed %d" % [id, seed_value]
			var story: Dictionary[int, Array] = {0: [&"castle_doorstep"], 1: [&"castle_hall", &"crutch"], 6: [&"castle_round", &"snuffer"], 7: [&"castle_stairs"], 8: [&"castle_roof", &"lightning_rod"], 9: [&"castle_cupboard"], 10: [&"wizards_room", &"favourite"]}
			var fights := PackedStringArray()
			for row in run.chambers[castle].rows:
				var rooms: PackedInt32Array = ChamberGenerator.rooms_in(map, castle, row)
				if story.has(row):
					check_equal(rooms.size(), 1, "%s: row %d is one room" % [named, row])
					check_equal([map.room_templates[rooms[0]]] + Array(map.enemies_of(rooms[0])), story[row], "%s: row %d" % [named, row])
					continue
				check_equal(rooms.size(), 2, "%s: two doors to row %d" % [named, row])
				if row == 5:
					# The shop or the Sendoff, each in the castle's own shop (kept staffs KS4): one of them is walked.
					var kinds: Array = Array(rooms).map(func(room: int) -> StringName: return map.room_kinds[room])
					check(kinds.has(&"shop") and kinds.has(&"send_home"), "%s: the shop, and the Sendoff beside it (%s)" % [named, kinds])
					check(Array(rooms).all(func(room: int) -> bool: return map.room_templates[room] == &"castle_shop"), "%s: both in its shop's room" % named)
					continue
				for room: int in rooms:
					fights.append(map.room_templates[room])
			fights.sort()
			check_equal(fights, PackedStringArray(["castle_corridor", "castle_kitchen", "castle_library", "castle_post", "castle_table", "castle_wax"]), "%s: every fight room of it, once" % named)
			for room in range(map.first_room(castle), map.rooms()):
				var shape: PieceShape = map.room_shape(room, shapes)
				if shape.way_on() >= 0:
					check_equal(Array(map.doors_from(room)).map(map.door_socket), [shape.way_on()], "%s: %s is left by its own way on" % [named, map.room_templates[room]])


## The levels before the castle are as hard as they were in the run of four.
func test_the_scaling_goes_on_in_the_castle_as_it_went() -> void:
	for pair: Array in [[&"chambers", 47], [&"chambers_long", 63]]:
		var run := _registry.get_resource(&"runs", pair[0]) as RunDefinition
		var rules: MapRules = run.chambers[0].rules
		check(absf(run.biome_room_scale(rules, pair[1], 1) - 3.55) < 0.0001, "%s: the Shears's room as before" % pair[0])
		check(run.biome_room_scale(rules, int(pair[1]) + 1, 1) > 3.55, "%s: the castle harder" % pair[0])
		check(run.biome_room_scale(rules, rules.scale_depth, 1) > run.biome_room_scale(rules, rules.scale_depth - 1, 1), "%s: to the last boss" % pair[0])


## A kind with a row of its own is never rolled in another, whatever its line says of rows: it says only who stands there.
func test_a_kind_with_a_row_of_its_own_is_no_line_of_the_table() -> void:
	var castle: ChamberRules = _run.chambers[-1]
	var line: KindRule = castle.rules.line_of(&"boss_first")
	check(line.least > 0 and line.takes_row(2, castle.rows), "its line is the world's place's as it is")
	check_equal(castle.problems(_content, _shapes), PackedStringArray(), "which is no problem")
	for row in castle.rows:
		check(not castle.lines_at(row).has(line), "row %d does not roll it" % row)
	var thin: ChamberRules = castle.copied()
	thin.leave_out_thin(_content, ContentPool.empty())
	check(thin.rules.line_of(&"boss_first") != null and thin.rules.line_of(&"chamber_mini_boss") != null, "and stays however little a save has: it says who stands there")
	var own: Array[KindRule] = castle.rules.kinds.duplicate()
	own.append(KindRule.make(&"stairs", 1, -2))
	own[-1].least = 1
	castle.rules.kinds = own
	castle.breather_rows = castle.breather_rows.filter(func(row: BreatherRow) -> bool: return not row.kinds.has(&"stairs"))
	check("\n".join(castle.problems(_content, _shapes)).contains("kind 'stairs' sets least"), "with no row of its own it is a line of the table, and named")


## Only the run's last level may end in a room with no way on.
func test_a_boss_s_room_with_one_doorway_ends_a_run_and_no_level_before() -> void:
	var castle: ChamberRules = _run.chambers[-1]
	check_equal((_shapes[&"wizards_room"] as PieceShape).sockets(), 1, "the wizard's room has one doorway")
	check_equal(castle.problems(_content, _shapes, 0, false), PackedStringArray(), "the last level's")
	check("\n".join(castle.problems(_content, _shapes, 0, true)).contains("2 sockets"), "a level before another needs one more")


## A level's own mini boss stands in it, and another's only while it has none.
func test_a_level_takes_its_own_mini_boss() -> void:
	var own_boss: EnemyBase = StandInMiniBoss.make(_registry, &"graveyard")
	_only_the_stand_in()
	check_equal(_minis(_map(0)), [&"bound_three", &"bound_three", &"fishing_rod", &"rake", &"snuffer"] as Array[StringName], "the Bound Three stands in while the Graveyard has none")
	StandInMiniBoss.added(_content, own_boss)
	for seed_value in 10:
		check_equal(_minis(_map(seed_value)), [&"bound_three", StandInMiniBoss.ID, &"fishing_rod", &"rake", &"snuffer"] as Array[StringName], "seed %d: the Graveyard's own, and the others keep theirs" % seed_value)
	check_equal(_content.mini_boss_pool(&"graveyard", EnemyBase.MOST_MIN_DEPTH).size(), 2, "the world run's lair still takes any that fights there")


## One that fights only deeper than the room stands leaves it to the stand-in; with no mini boss at all a
## level names it.
func test_a_level_with_no_mini_boss_to_fight_there_is_named() -> void:
	_only_the_stand_in()
	StandInMiniBoss.added(_content, StandInMiniBoss.make(_registry, &"graveyard", EnemyBase.MOST_MIN_DEPTH))
	check_equal(_minis(_map(0)), [&"bound_three", &"bound_three", &"fishing_rod", &"rake", &"snuffer"] as Array[StringName], "too deep for the row: the Bound Three stands in")
	_content.enemies = _content.enemies.filter(func(foe: EnemyBase) -> bool: return not foe.is_mini_boss())
	_named("nothing to fill it ('mini_boss')", func(_level: ChamberRules) -> void: pass)


## No mini boss is left but the Bound Three, who fights in the Graveyard too: a guest there, for a level that
## has none of its own; and the beach's, the gardens' and the castle's, the only ones there.
func _only_the_stand_in() -> void:
	var left: Array[EnemyBase] = []
	for foe: EnemyBase in _content.enemies:
		if foe.id == &"bound_three":
			var guest := foe.duplicate() as EnemyBase
			guest.biomes = [foe.biomes[0], &"graveyard"] as Array[StringName]
			left.append(guest)
		elif not foe.is_mini_boss() or foe.id in [&"fishing_rod", &"rake", &"snuffer"]:
			left.append(foe)
	_content.enemies = left


## The mini bosses of `map`, level by level.
func _minis(map: ChamberMap) -> Array[StringName]:
	var found: Array[StringName] = []
	for room in map.rooms():
		if map.room_kinds[room] == &"chamber_mini_boss":
			found.append_array(map.enemies_of(room))
	return found


func test_a_party_always_has_a_choice_of_doors() -> void:
	for seed_value in SEEDS:
		var map: ChamberMap = _map(seed_value)
		for level in _run.chambers.size():
			var rules: ChamberRules = _run.chambers[level]
			for row in rules.rows - 1:
				# The mini boss's row, the rest room's and the boss's are one room: no choice before them.
				if rules.is_one_room(row + 1) or rules.kinds_at(row + 1).size() == 1:
					continue
				for room: int in ChamberGenerator.rooms_in(map, level, row):
					var leads: PackedInt32Array = map.leads_to(room)
					check(leads.size() >= rules.doors_least and leads.size() <= rules.doors_most, "seed %d: room %d has %d doors" % [seed_value, room, leads.size()])


## The Magician's room (docs/milestones/magician.md) is one a run at most, in his kind's share of the runs
## (`RoomKind.run_share`), and never the only way on: a party that wants no trick takes another door.
func test_the_magician_is_met_now_and_then_and_never_the_only_door() -> void:
	var met: int = 0
	for seed_value in SEEDS:
		var sim: Sim = Sim.seeded(seed_value * 7919 + 13)
		var played: RunDefinition = _run.for_sim(_content, sim)
		var map: ChamberMap = ChamberGenerator.generate(played, _content, _shapes, sim)
		check_equal(ChamberGenerator.rule_problems(map, played, _content, _shapes), PackedStringArray(), "seed %d: its rules kept" % seed_value)
		var here: int = map.room_kinds.count(&"magician")
		check(here <= 1, "seed %d: met once at most (%d)" % [seed_value, here])
		met += here
		for room in map.rooms():
			var leads: PackedInt32Array = map.leads_to(room)
			if leads.size() == 1:
				check(map.room_kinds[leads[0]] != &"magician", "seed %d: room %d leads to him alone" % [seed_value, room])
	check(met > SEEDS / 4 and met < SEEDS * 4 / 5, "in some runs and not in others: %d of %d" % [met, SEEDS])


## The Sendoff (kept staffs KS4): never in the first level, now and then past the mini boss in the next three, always beside
## the castle's shop, and never the only way on.
func test_the_sendoff_is_offered_from_the_second_level_on() -> void:
	var met := PackedInt32Array([0, 0, 0, 0, 0])
	for seed_value in SEEDS:
		var map: ChamberMap = _map(seed_value * 31 + 5)
		for level in _run.chambers.size():
			var here: int = 0
			for row in _run.chambers[level].rows:
				for room: int in ChamberGenerator.rooms_in(map, level, row):
					if map.room_kinds[room] == &"send_home":
						here += 1
						check(level == 4 or row > _run.chambers[level].mini_boss_row, "seed %d, level %d: past the mini boss (row %d)" % [seed_value, level, row])
			check(here <= 1, "seed %d, level %d: one at most" % [seed_value, level])
			met[level] += here
		for room in map.rooms():
			var leads: PackedInt32Array = map.leads_to(room)
			check(leads.size() != 1 or map.room_kinds[leads[0]] != &"send_home", "seed %d: room %d leads to it alone" % [seed_value, room])
	check_equal([met[0], met[4]], [0, SEEDS], "none in the first, always in the castle")
	for level in [1, 2, 3]:
		check(met[level] > 0 and met[level] < SEEDS, "level %d: in some runs, %d of %d" % [level, met[level], SEEDS])
	print("Sendoff by level in %d runs: %s" % [SEEDS, met])


## A kind of a `run_share` keeps its line in one level or none, the same for the same seed; the definition
## itself is left as it is, and one with no such kind is played as it is.
func test_a_share_of_the_runs_holds_a_kind_in_one_level() -> void:
	var share: float = _content.kind(&"magician").run_share
	var levels_met: Dictionary = {}
	var runs: int = 400
	var with: int = 0
	for seed_value in runs:
		var lines: Array[int] = _levels_with(_run.for_sim(_content, Sim.seeded(seed_value)), &"magician")
		check_equal(_levels_with(_run.for_sim(_content, Sim.seeded(seed_value)), &"magician"), lines, "the same seed, the same")
		check(lines.size() <= 1, "one level at most")
		with += lines.size()
		for level: int in lines:
			levels_met[level] = true
	check(absf(float(with) / runs - share) < 0.08, "about its share: %d of %d" % [with, runs])
	check_equal(levels_met.size(), 4, "any level")
	check_equal(_levels_with(_run, &"magician"), [0, 1, 2, 3] as Array[int], "the definition is left alone")
	for level: ChamberRules in _run.chambers:
		level.rules.kinds = level.rules.kinds.filter(func(line: KindRule) -> bool: return line.kind != &"magician")
	check(_run.for_sim(_content, Sim.seeded(1)) == _run, "nothing to leave out: itself")
	# An empty entry is left for the definition's own problems to name.
	_run.chambers[0].rules.kinds.append(null)
	_run.chambers[1].rules = null
	check(_run.for_sim(_content, Sim.seeded(1)) == _run, "nor does an empty entry break it")


func _levels_with(run: RunDefinition, kind: StringName) -> Array[int]:
	var found: Array[int] = []
	for level in run.level_rules().size():
		if run.level_rules()[level].kinds.any(func(line: KindRule) -> bool: return line.kind == kind):
			found.append(level)
	return found


func test_the_kinds_behind_a_rooms_doors_differ() -> void:
	# A second kind beside the cards: every room of three doors or two shows both.
	_run.chambers[0].rules.kinds.append(KindRule.make(&"treasure", 1, -2, 0.2))
	check_equal(_run.biome_problems(_content, _shapes), PackedStringArray(), "a table of two kinds")
	for seed_value in SEEDS:
		var map: ChamberMap = _map(seed_value)
		check_equal(ChamberGenerator.rule_problems(map, _run, _content, _shapes), PackedStringArray(), "seed %d: its rules kept" % seed_value)
		for room in map.first_room(1) - 1:
			var shown: Dictionary = {}
			for to: int in map.leads_to(room):
				shown[map.room_kinds[to]] = true
			check(shown.size() > 1 or map.leads_to(room).size() == 1, "seed %d: room %d's doors show %s" % [seed_value, room, shown.keys()])


## An upright room (`RoomBase.upright`) is laid as drawn or mirrored across, never up and down.
func test_upright_rooms_are_never_laid_upside_down() -> void:
	for id: StringName in _shapes:
		(_shapes[id] as PieceShape).upright = not (_shapes[id] as PieceShape).walkway
	for seed_value in 10:
		var map: ChamberMap = _map(seed_value)
		check_equal(map.problems(_shapes) + ChamberGenerator.rule_problems(map, _run, _content, _shapes), PackedStringArray(), "seed %d: sound, its rules kept" % seed_value)
		check(Array(map.room_mirrors).all(func(mirror: int) -> bool: return mirror & PieceShape.MIRROR_Y == 0), "seed %d: every room upright" % seed_value)


func test_a_kind_stands_no_more_than_its_most() -> void:
	var few: KindRule = KindRule.make(&"treasure", 1, -2, 50.0)
	few.max_per_run = 2
	_run.chambers[0].rules.kinds.append(few)
	for seed_value in 10:
		var map: ChamberMap = _map(seed_value)
		check_equal(map.room_kinds.count(&"treasure"), 2, "seed %d: two of the likely kind and no more" % seed_value)


func test_the_same_seed_makes_the_same_map() -> void:
	for seed_value in 6:
		check(_map(seed_value).same_as(_map(seed_value)), "seed %d: twice the same" % seed_value)
	check(not _map(1).same_as(_map(2)), "another seed, another map")
	var two: ChamberMap = _map(3, 2)
	var one: ChamberMap = _map(3)
	check_equal(two.door_ends, one.door_ends, "the players change no door")
	check_equal(two.room_templates, one.room_templates, "nor a room")
	check(two.room_scales[1] > one.room_scales[1], "only how hard it is")


## A level may weigh its boss by the players: its boss's room alone, never the enemies' aim, nor a lone
## player's fight when the curve starts at 1.
func test_a_level_weighs_its_boss_by_the_players() -> void:
	_run.chambers[1].boss_per_player = null
	var plain: Array[ChamberMap] = [_map(3), _map(3, 4)]
	_run.chambers[1].boss_per_player = ScaleCurve.make(1.0, 0.5)
	var weighed: Array[ChamberMap] = [_map(3), _map(3, 4)]
	check(weighed[0].same_as(plain[0]), "one player's run is the same")
	var boss: int = plain[1].first_room(2) - 1
	check_equal(plain[1].room_kinds[boss], &"boss", "the second level's boss")
	check(is_equal_approx(weighed[1].room_scales[boss], plain[1].room_scales[boss] * 0.5), "half as hard with four")
	check_equal(weighed[1].room_levels, plain[1].room_levels, "no aim changes")
	for room in plain[1].rooms():
		if room != boss:
			check_equal(weighed[1].room_scales[room], plain[1].room_scales[room], "room %d as it was" % room)
	_run.chambers[1].boss_per_player = ScaleCurve.make(1.0, -1.0)
	check("\n".join(_run.biome_problems(_content, _shapes)).contains("boss_per_player: end"), "a curve below 0 is named")


func test_one_level_never_shifts_another() -> void:
	var before: ChamberMap = _map(5)
	_run.chambers[1].doors_most = 2
	_run.chambers[1].rows = 10
	var after: ChamberMap = _map(5)
	var first: int = before.first_room(1)
	check_equal(after.first_room(1), first, "as many rooms in the first level")
	check_equal(after.room_templates.slice(0, first), before.room_templates.slice(0, first), "the same rooms")
	var doors: int = _doors_before(before, first)
	check(doors > first, "the first level's doors, its boss's on to the second (%d)" % doors)
	check_equal(_doors_before(after, first), doors, "as many doors in it")
	check_equal(after.door_ends.slice(0, doors * ChamberMap.DOOR_FIELDS), before.door_ends.slice(0, doors * ChamberMap.DOOR_FIELDS), "the same doors")
	for room in first:
		check_equal(after.enemies_of(room), before.enemies_of(room), "room %d's foes" % room)


## How many of `map`'s doors stand in a room before room `first` (they come first, level by level).
func _doors_before(map: ChamberMap, first: int) -> int:
	var count: int = 0
	for door in map.doors():
		if map.door_room(door) < first:
			count += 1
	return count


## A map changed by hand has what it breaks named, so the seeds' silence means something.
func test_a_broken_map_is_named() -> void:
	var map: ChamberMap = _map(0)
	var to: int = map.leads_to(0)[0]
	map.room_entrances[to] = (map.entrance_of(to) + 1) % map.room_shape(to, _shapes).sockets()
	_broken(map, "another doorway than its west one")
	map = _map(0)
	var next: int = map.leads_to(to)[0]
	map.room_templates[next] = map.room_templates[to]
	map.room_mirrors[next] = map.room_mirrors[to]
	_broken(map, "as a room that leads to it is")
	_broken(map, "in a mirroring it had")


func _broken(map: ChamberMap, what: String) -> void:
	check("\n".join(ChamberGenerator.rule_problems(map, _run, _content, _shapes)).contains(what), "named: %s" % what)


func test_no_view_from_a_rooms_lip_reaches_the_next_room() -> void:
	var half: float = PictureGrid.SIZE.x * 0.5 / PartyCameraScript.MIN_ZOOM
	check(ChamberGenerator.ROOM_GAP > half, "a wizard at the lip sees %d px past it, the rooms stand %d apart" % [int(half), int(ChamberGenerator.ROOM_GAP)])
	check_equal(fmod(ChamberGenerator.ROOM_GAP, PieceShape.GRID), 0.0, "on the grid")


func test_depth_is_the_runs_row() -> void:
	var map: ChamberMap = _map(0)
	var first: int = map.first_room(1)
	check_equal(map.depths[first], _run.chambers[0].rows, "the second level's rows go on from the first's")
	check_equal(map.row_of(first), 0, "and are its own from 0")
	check(map.room_scales[first] > map.room_scales[first - 1], "a room is harder than the row before it")
	check_equal(map.depths[map.rooms() - 1], _rows() - 1, "to the last boss's")


func test_what_means_nothing_in_rows_is_named() -> void:
	for harm: Array in [["off_way", true], ["dead_end", true], ["on_top", true], ["before_end", true], ["replaces", &"shop"], ["least", 1], ["chance", 0.5], ["not_after", [&"shop"] as Array[StringName]]]:
		var line: KindRule = KindRule.make(&"treasure", 1, -2)
		line.max_per_run = 1
		line.set(harm[0], harm[1])
		_named("sets %s" % harm[0], func(level: ChamberRules) -> void: level.rules.kinds.append(line))
	_named("one, its boss", func(level: ChamberRules) -> void: level.rules.kinds.erase(level.boss_line()))
	_named("nothing is sure to fill it", func(level: ChamberRules) -> void: _only_cards(level).first_row = 2)
	_named("nothing is sure to fill it", func(level: ChamberRules) -> void: _only_cards(level).max_per_run = 4)
	_named("is not between", func(level: ChamberRules) -> void: level.breather_rows.append(BreatherRow.make(0, [&"shop"] as Array[StringName])))
	_named("a breather row twice", func(level: ChamberRules) -> void: level.breather_rows.append(BreatherRow.make(4, [&"shop"] as Array[StringName])))
	_named("no room kind of that id", func(level: ChamberRules) -> void: level.breather_rows.append(BreatherRow.make(2, [&"nap"] as Array[StringName])))
	_named("cage_kinds names 'nap'", func(level: ChamberRules) -> void: level.cage_kinds.append(&"nap"))
	_named("names no kind", func(level: ChamberRules) -> void: level.breather_rows.append(BreatherRow.make(2, [] as Array[StringName])))
	_named("mini_boss_row 40 is not between", func(level: ChamberRules) -> void: level.mini_boss_row = 40)
	_named("mini_boss_row -1 is not between", func(level: ChamberRules) -> void: level.mini_boss_row = -1)
	_named("is the mini boss's and a breather row", func(level: ChamberRules) -> void: level.mini_boss_row = 4)
	_named("mini_boss_kind names 'nap'", func(level: ChamberRules) -> void: level.mini_boss_kind = &"nap")
	_named("not a mini boss", func(level: ChamberRules) -> void: level.mini_boss_kind = &"rest")
	_named("rows; 3 to", func(level: ChamberRules) -> void: level.rows = 2)
	_named("the least first", func(level: ChamberRules) -> void: level.doors_most = 1)
	_named("has no rules", func(level: ChamberRules) -> void: level.rules = null)
	_named("borrows from 'nowhere'", func(level: ChamberRules) -> void: level.rules.borrows = [&"nowhere"] as Array[StringName])
	_named("is hosted as 'figt'", func(level: ChamberRules) -> void:
		var kind := (_content.kind(&"chamber_cards")).duplicate() as RoomKind
		kind.hosted_as = &"figt"
		_content.kinds[&"chamber_cards"] = kind)
	_content = _registry.run_content()
	_named("elite_cards is empty", func(level: ChamberRules) -> void:
		level.rules.elite_chance = 0.0
		level.rules.elite_cards = [] as Array[StringName]
		level.breather_rows[0] = BreatherRow.make(4, [&"challenge"] as Array[StringName]))
	var flagged: RunDefinition = _run.copied()
	flagged.world = WorldRules.new()
	flagged.world.bosses_unlock = &"bad flag!"
	check("\n".join(flagged.biome_problems(_content, _shapes)).contains("is no save flag"), "a flag that is none is named")
	var both: RunDefinition = _run.copied()
	both.biomes.append(MapRules.new())
	check("\n".join(both.biome_problems(_content, _shapes)).contains("a run is of one kind"), "biomes beside chambers are named")


## `level`'s table cut down to the fight for cards and the boss: the fight's line, the one that is sure.
func _only_cards(level: ChamberRules) -> KindRule:
	var boss: KindRule = level.boss_line()
	var cards: KindRule = KindRule.make(&"chamber_cards", 1, -2)
	level.rules.kinds = [cards, boss] as Array[KindRule]
	return cards


## The run with `harm` done to its first level names a problem holding `words`, and makes no map.
func _named(words: String, harm: Callable) -> void:
	var run: RunDefinition = _run.copied()
	harm.call(run.chambers[0])
	var problems: PackedStringArray = run.biome_problems(_content, _shapes)
	check("\n".join(problems).contains(words), "'%s' is named: %s" % [words, problems])
	check(not ChamberGenerator.generate(run, _content, _shapes, Sim.seeded(0)).is_made(), "'%s': no map is made" % words)


func test_a_level_s_first_fights_leave_a_chest_beside_their_own() -> void:
	var level := ChamberRules.new()
	check_equal(level.chest_beside(1, &"chamber_coins"), &"", "none, unless it says so")
	level.early_rows = 3
	level.early_chest = &"chamber_cards"
	check_equal([0, 1, 3, 4].map(func(row: int) -> StringName: return level.chest_beside(row, &"chamber_coins")), [&"", &"chamber_cards", &"chamber_cards", &""], "in its first three fights")
	check_equal(level.chest_beside(1, &"chamber_cards"), &"", "a room of that chest has it already")
	check_equal(level.chest_beside(1, &""), &"", "a room with no chest of its own gets none")
	_named("early_rows", func(first: ChamberRules) -> void: first.early_rows = first.rows)
	_named("early_chest 'nap'", func(first: ChamberRules) -> void:
		first.early_rows = 2
		first.early_chest = &"nap")


func test_a_copy_changes_nothing_of_the_registrys() -> void:
	var weight: float = _run.chambers[0].rules.kinds[0].weight
	var rows: int = _run.chambers[0].rows
	_run.chambers[0].rows = 5
	_run.chambers[0].rules.kinds[0].weight = 9.0
	var kept: RunDefinition = ChamberMaps.definition(_registry)
	check_equal(kept.chambers[0].rows, rows, "the registry's rows")
	check_equal(kept.chambers[0].rules.kinds[0].weight, weight, "and its table")


func test_a_chamber_kind_stands_only_in_a_chamber_runs_rooms() -> void:
	check_equal(_content.host_kind(&"chamber_cards"), &"fight", "a fight for cards stands in the fights' rooms")
	check_equal(_content.host_kind(&"shop"), &"shop", "any other kind in its own")
	check(not _run.chambers[0].templates(_content, _shapes, &"chamber_cards", 2).is_empty(), "by a level's own lookup")
	for biome: StringName in [&"crypt", &"graveyard"]:
		check_equal(_content.templates_for(biome, &"chamber_cards"), [] as Array[RoomBase], "no %s room lists the kind, so a world run's lookups never find one" % biome)


## The rescue room (docs/milestones/rescue-room.md): one a run, in one of its rows, a door to it from every room of the row
## before beside another that leads elsewhere; none once everybody is home.
func test_the_rescue_room_is_always_offered_and_never_forced() -> void:
	var level: ChamberRules = _run.chambers[0]
	var rows: Dictionary[int, bool] = {}
	for seed_value in SEEDS:
		for players: int in [1, 4]:
			var map: ChamberMap = _map(seed_value, players)
			var told: String = "seed %d, %d players" % [seed_value, players]
			check_equal(map.room_kinds.count(level.rescue_kind), 1, "%s: one rescue room" % told)
			var room: int = map.room_kinds.find(level.rescue_kind)
			var row: int = map.row_of(room)
			rows[row] = true
			check(level.may_rescue_in(row) and row < KindRule.row_at(level.mini_boss_row, level.rows), "%s: before the mini boss" % told)
			for before: int in ChamberGenerator.rooms_in(map, 0, row - 1):
				var to: PackedInt32Array = map.leads_to(before)
				check(to.has(room) and to.size() > 1, "%s: offered from room %d, beside another" % [told, before])
	check_equal(rows.size(), level.rescue_to - level.rescue_from + 1, "any of its rows, by the seed")
	_run = _run.for_rescue(false)
	for seed_value in SEEDS:
		check(not _map(seed_value).room_kinds.has(level.rescue_kind), "seed %d: everybody home, no such room" % seed_value)
