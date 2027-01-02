extends "res://tests/support/suite.gd"
## The build-steering bench (tests/bots/build_odds.gd): its builds are ones the game can make, the same seed gives the same
## runs, a what-if changes only what it says and leaves the game's content as it was, and its sums are right.

const Targets := preload("res://tests/bots/build_targets.gd")
const Variants := preload("res://tests/bots/build_variants.gd")
const Player := preload("res://tests/bots/build_player.gd")
const DoorLean := preload("res://tests/bots/build_door_lean.gd")
const Maps := preload("res://tests/bots/build_maps.gd")
const Bench := preload("res://tests/bots/build_bench.gd")
const Walk := preload("res://tests/bots/build_run.gd")
const Tally := preload("res://tests/bots/build_tally.gd")
const RunScript := preload("res://gameplay/run/run.gd")


func test_every_build_can_be_made() -> void:
	var registry: Node = root.get_node("Registry")
	var builder: StaffBuilder = RunScript.elite_builder(registry, ContentPool.whole(registry).cards())
	var ids: Array[StringName] = []
	for target: Targets.Target in Targets.all():
		check(not ids.has(target.id), "%s is there once" % target.id)
		ids.append(target.id)
		var wrong: PackedStringArray = Targets.problems(target, builder, registry.get_resource(StarterBuild.FOLDER, target.starter) as StarterBuild)
		check(wrong.is_empty(), "%s can be built: %s" % [target.id, "; ".join(wrong)])


func test_a_build_comes_along_by_its_cards() -> void:
	var target: Targets.Target = Targets.of(&"seekers")
	var held := Targets.Held.new()
	held.add(&"bolt", 1, 1)
	held.add(&"plus_two", 1, 1)
	check(Targets.stage_of(target, held) == Targets.Stage.NONE, "with no homing it is no build yet")
	check(Targets.worth(target, held, &"homing") == Targets.CORE, "homing is what it lacks")
	check(Targets.worth(target, held, &"burst") == 0.0, "a second card of a group it has is worth nothing")
	held.add(&"homing", 1, 1)
	check(Targets.stage_of(target, held) == Targets.Stage.ON_ITS_WAY, "with its core it is on its way")
	for card: StringName in [&"faster", &"pierce", &"bigger"]:
		held.add(card, 1, 1)
	check(Targets.stage_of(target, held) == Targets.Stage.GOOD, "three supports make it good")
	held.add(&"homing", 1, 2)
	held.add(&"bolt", 1, 2)
	check(Targets.stage_of(target, held) == Targets.Stage.GREAT, "two keys merged up make it great")


func test_the_same_seed_gives_the_same_run() -> void:
	var first: Array[Walk.Record] = _played(&"today", 1)
	var again: Array[Walk.Record] = _played(&"today", 1)
	check(first.size() == 2 and again.size() == 2, "a run for each player")
	for at in first.size():
		check(_flat(first[at]) == _flat(again[at]), "run %d is the same twice" % at)
	var bench := Bench.new(root, 1)
	var both: Array[Walk.Record] = bench.play(Variants.of(&"today", bench.world.registry), RunMeta.everything(), [Targets.of(&"seekers")] as Array[Targets.Target], 0, 2)
	bench.free_all()
	check(_flat(both[2]) == _flat(first[0]) and _flat(both[3]) == _flat(first[1]), "and the same after another run")
	# One seed in ten never gets there, whatever the content: so either of the two seeds played.
	check(both[0].reached[Targets.Stage.ON_ITS_WAY] != Walk.NEVER or both[2].reached[Targets.Stage.ON_ITS_WAY] != Walk.NEVER, "and the one who steers gets somewhere")
	check(first[0].ends.size() == Tally.PLACES, "through every place")


func test_a_party_of_four_plays() -> void:
	var records: Array[Walk.Record] = _played(&"today", 4)
	check(records.size() == 2 and records[0].ends.size() == Tally.PLACES, "a party of four walks a run")


func test_what_ifs_play() -> void:
	var registry: Node = root.get_node("Registry")
	var kinds: int = (registry.run_content() as RunContent).kinds.size()
	for id: StringName in Variants.TITLES:
		check(Variants.is_known(id) and Variants.of(id, registry) != null, "%s is made" % id)
	var records: Array[Walk.Record] = _played(&"lean+doors+modifiers+families+carriers+works+rerolls+drawn+choices+shelves+simple+wish+named", 1)
	check(records.size() == 2, "all of them together play")
	var shown: int = 0
	for place: Dictionary in records[0].doors:
		shown += int(place.get(Variants.MODIFIERS, 0))
	check(shown > 0, "and the modifiers' door is among the doors")
	check(not Variants.is_known(&"lean+nonsense"), "an unknown part is not known")
	check((registry.run_content() as RunContent).kinds.size() == kinds, "nothing it added stays")


func test_every_modifier_has_one_family() -> void:
	var registry: Node = root.get_node("Registry")
	var cards: RewardCards = ContentPool.whole(registry).cards()
	var families: Variants.Variant = Variants.of(&"families", registry)
	for id: StringName in cards.ids:
		if cards.kind_of(id) == &"modifier" or cards.kind_of(id) == &"multicast":
			var count: int = Variants.FAMILIES.values().filter(func(family: Array) -> bool: return family.has(id)).size()
			check(count == 1, "%s is in one family, not %d" % [id, count])
	for family: StringName in Variants.FAMILIES:
		for id: StringName in Variants.FAMILIES[family]:
			check(cards.ids.has(id), "%s's %s is a card" % [family, id])
	var homing := registry.get_resource(&"spells", &"homing") as SpellComponent
	var before: Array[StringName] = homing.themes.duplicate()
	families.add_content(registry)
	check(homing.themes.has(&"chamber_flight"), "homing is of the flight family while it is measured")
	families.remove_content(registry)
	check(homing.themes == before, "and not after")


func test_each_what_if_changes_the_run() -> void:
	var today: Array[Walk.Record] = _played(&"today", 1)
	for id: StringName in Variants.TITLES:
		if id != &"today":
			var records: Array[Walk.Record] = _played(id, 1)
			check(range(records.size()).any(func(at: int) -> bool: return _flat(records[at]) != _flat(today[at])), "%s plays another run than today's" % id)


func test_a_what_if_changes_only_what_it_says() -> void:
	var registry: Node = root.get_node("Registry")
	var shipped := registry.get_resource(&"runs", Maps.RUN) as RunDefinition
	var before: String = _lines(shipped, [])
	check(Variants.of(&"today", registry).definition_of(shipped) == shipped, "today is the game's own run")
	for id: StringName in [&"lean", &"rerolls", &"choices", &"works", &"shelves", &"simple", &"wish", &"named", &"drawn"]:
		check(Variants.of(id, registry).definition_of(shipped) == shipped, "%s leaves the levels alone" % id)
	var doors: RunDefinition = Variants.of(&"doors", registry).definition_of(shipped)
	check(_lines(doors, []) != before, "more themed doors change the levels")
	check(_lines(doors, Variants.THEMED) == _lines(shipped, Variants.THEMED), "but no other door's line")
	var modifiers: RunDefinition = Variants.of(&"modifiers", registry).definition_of(shipped)
	check(_lines(modifiers, []) != before and _lines(modifiers, [Variants.MODIFIERS]) == before, "the modifiers' door is one line more")
	check(_lines(shipped, []) == before, "and the shipped run is as it was")
	var stats: Array[StatChange] = Variants.of(&"lean", registry).stats
	check(stats.size() == 1 and stats[0].stat == &"loot_lean", "the lean changes the lean alone")
	check(RunStats.value_of(&"loot_lean", stats) == 3.0 * RunStats.value_of(&"loot_lean", []), "three times over")


func test_doors_drawn_toward_the_party() -> void:
	var registry: Node = root.get_node("Registry")
	var variant: Variants.Variant = Variants.of(&"drawn", registry)
	var maps := Maps.new(registry, variant, RunMeta.everything(), 1)
	var plan: Maps.Plan = maps.plan_of(1)
	var cards: RewardCards = maps.content.cards
	var melee: RewardTable = maps.content.reward_table(&"chamber_melee")
	check(DoorLean.fit(melee, cards, [&"katana", &"bolt"] as Array[StringName]) == 0.5, "half the hand is blades")
	check(DoorLean.fit(maps.content.reward_table(&"chamber_coins"), cards, [&"katana"] as Array[StringName]) == 0.0, "coins fit nobody")
	var blades: int = 0
	var bolts: int = 0
	for room in plan.map.room_kinds.size():
		if plan.map.leads_to(room).is_empty() or plan.map.biome_of(plan.map.leads_to(room)[0]) != plan.map.biome_of(room):
			continue
		for card: StringName in [&"katana", &"bolt"]:
			var map := plan.map.copy() as ChamberMap
			DoorLean.draw(map, room, plan.levels[map.biome_of(room)], maps.content, cards, [card] as Array[StringName], 50.0, {} as Dictionary[StringName, int], plan.sim)
			var kinds: Array[StringName] = []
			for to: int in map.leads_to(room):
				check(not kinds.has(map.room_kinds[to]) or map.room_kinds[to] == plan.map.room_kinds[to], "no kind twice before one room")
				kinds.append(map.room_kinds[to])
			var has: int = 1 if kinds.has(&"chamber_melee") else 0
			blades += has if card == &"katana" else 0
			bolts += has if card == &"bolt" else 0
	check(blades > bolts, "a party of blades meets more melee doors (%d to %d)" % [blades, bolts])


func test_the_player_reckons_a_door() -> void:
	var registry: Node = root.get_node("Registry")
	var cards: RewardCards = ContentPool.whole(registry).cards()
	var table := RewardTable.new()
	var line: RewardEntry = RewardEntry.make(ItemKinds.CARD)
	line.card_kinds = [&"element"] as Array[StringName]
	table.entries = [line] as Array[RewardEntry]
	var worth: PackedFloat64Array = Player.worths(Targets.of(&"deep_freeze"), Targets.Held.new(), cards)
	var elements: int = Array(cards.ids).filter(func(id: StringName) -> bool: return cards.kind_of(id) == &"element").size()
	var some: float = float(Array(cards.ids).filter(func(id: StringName) -> bool: return cards.kind_of(id) == &"element" and worth[cards.ids.find(id)] > 0.0).size())
	var one: Player.Outlook = Player.outlook(table, 1, cards, worth)
	check(is_equal_approx(one.useful, some / float(elements)), "one element is useful as often as there are useful ones")
	var three: Player.Outlook = Player.outlook(table, 3, cards, worth)
	check(is_equal_approx(three.useful, 1.0 - pow(1.0 - some / float(elements), 3.0)), "three choices, three chances")
	check(three.best > one.best, "and a better best")
	check(Player.outlook(table, 3, cards, worth, 10.0).best >= 10.0, "a card shown is sure")
	check(Player.best_door(PackedFloat64Array([1.0, 5.0, 2.0]), 0.9) == 1, "the best door is taken")
	check(Player.best_door(PackedFloat64Array([3.0, 3.0]), 0.9) == 1 and Player.best_door(PackedFloat64Array([3.0, 3.0]), 0.1) == 0, "one of two equal ones by the roll")
	check(Player.is_clear(PackedFloat64Array([1.0, 6.0, 3.0])) and not Player.is_clear(PackedFloat64Array([5.0, 6.0])), "clear is half as good again")


func test_the_sums() -> void:
	var records: Array[Walk.Record] = []
	for at in 4:
		var record := Walk.Record.new()
		@warning_ignore("integer_division")
		record.seed_value = at / 2
		record.steers = true
		record.ends = PackedInt32Array([12, 24, 36, 48, 59])
		record.reached = PackedInt32Array([0, [5, 13, 13, Walk.NEVER][at], Walk.NEVER, Walk.NEVER])
		records.append(record)
	check(Tally.reached(records, Targets.Stage.ON_ITS_WAY, 1).x == 0.25, "one of four in the first place")
	check(Tally.reached(records, Targets.Stage.ON_ITS_WAY, 5).x == 0.75, "three of four by the end")
	check(is_equal_approx(Tally.reached(records, Targets.Stage.ON_ITS_WAY, 5).y, 0.25), "the error is over the two seeds")
	check(Tally.median_room(records, Targets.Stage.ON_ITS_WAY) == 13, "half are there by room 13")
	check(Tally.median_room(records, Targets.Stage.GOOD) == Walk.NEVER, "and never good")


## One seed of one build, for both players, in a world of its own.
func _played(id: StringName, players: int) -> Array[Walk.Record]:
	var bench := Bench.new(root, players)
	var records: Array[Walk.Record] = bench.play(Variants.of(id, bench.world.registry), RunMeta.everything(), [Targets.of(&"seekers")] as Array[Targets.Target], 1, 1)
	bench.free_all()
	return records


static func _flat(record: Walk.Record) -> String:
	return str([record.reached, record.chests, record.useful, record.choices, record.clear, record.sources, record.chest_kinds, record.offered, record.holds, record.doors, record.merges, record.coins_left])


## The lines of every level of `definition`, but those of `but`.
static func _lines(definition: RunDefinition, but: Array[StringName]) -> String:
	var out := PackedStringArray()
	for level: ChamberRules in definition.chambers:
		for line: KindRule in level.rules.kinds:
			if not but.has(line.kind):
				out.append("%s %s %s %s %s" % [line.kind, line.first_row, line.last_row, line.weight, line.max_per_run])
	return "\n".join(out)
