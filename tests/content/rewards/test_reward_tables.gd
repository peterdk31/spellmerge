extends "res://tests/support/suite.gd"
## The reward tables (content/rewards, connected biomes CB10): each one the registry finds has no
## problem (`RewardTable.problems`), every line wraps an item that is there (the owner, 2026-11-19:
## a card it names is a card, a potion a potion, the coin the coin), and the chests (docs/milestones/
## run-loop.md, RL3b): only the treasure, challenge, secret and boss rooms hold one (the reward room
## gone, RL6b), each kind's table is there, a third of each chest's weight is sigils, and each chest
## has a modest line of a card a level up (RL6b), the boss's and the secret room's of level 3 too.
## The mini boss's lair (the owner, 2026-12-08) holds a chest of its own: a rare relic or staff only,
## above the treasure room's.

const RewardsScript := preload("res://gameplay/rewards/rewards.gd")

var _registry: Node = null


func before_each() -> void:
	_registry = own(preload("res://core/registry/registry.gd").new())
	_registry.call(&"scan")


func test_every_reward_table_is_sound() -> void:
	var tables: Array[Resource] = _registry.call(&"get_all", RewardsScript.TABLES)
	check(not tables.is_empty(), "there are reward tables")
	for found: Resource in tables:
		var table := found as RewardTable
		check(table != null, "%s is a RewardTable" % found)
		if table == null:
			continue
		check(table.problems().is_empty(), "%s: %s" % [table.id, table.problems()])
		for entry: RewardEntry in table.entries:
			if entry == null or (entry.kind == ItemKinds.CARD and entry.id == &""):
				continue
			if StaffLines.rules_of(entry.kind, entry.id, _registry) != null:
				# A staff line naming a roll tier (RL5b): a staff rolled by its rules.
				continue
			# Anything else must be there (a staff line's id a tier above, or else a content staff).
			var item: Resource = ItemLooks.content_of(entry.kind, entry.id, _registry)
			check(item != null, "%s names the %s '%s', which is one" % [table.id, entry.kind, entry.id])


## The chest tables (RL3b).
const CHESTS: Array[StringName] = [&"treasure", &"challenge", &"secret", &"boss", &"pocket"]
## The lair's chest (the owner, 2026-12-08: "A rare relic or staff"): relics and staffs alone, so
## neither the sigils' third nor a card a level up.
const LAIR: StringName = &"lair"
## A puzzle room's chest (open-world OW6, the owner, 2026-12-10): a choice of a sigil or a relic.
const PUZZLE: StringName = &"puzzle"
## The Rune Hollow's shrine (meta progression MP5c): two power rewards beside its pile of Runedust.
const HOLLOW: StringName = &"rune_hollow"
## What the Magician gives a player who found the star every time (docs/milestones/magician.md): as good as
## a chest. No kind names it: the trick does (`TrickBase.rewards`).
const MAGICIAN: StringName = &"magician"
## The staff roll tiers from the least to the most rare (content/staff_rolls).
const STAFF_TIERS: Array[StringName] = [&"common", &"uncommon", &"rare", &"very_rare", &"fabled"]


func test_only_the_chest_rooms_hold_a_chest_and_their_tables_are_there() -> void:
	var holding := PackedStringArray()
	for found: Resource in _registry.call(&"get_all", &"room_kinds"):
		var kind := found as RoomKind
		# A chamber run's fights each hold their own chest (test_chamber_rewards.gd).
		if kind == null or kind.rewards == &"" or kind.hosted_as != &"":
			continue
		holding.append(String(kind.id))
		check(_registry.call(&"get_resource", RewardsScript.TABLES, kind.rewards) is RewardTable, "%s's table %s is there" % [kind.id, kind.rewards])
		check(CHESTS.has(kind.rewards) or kind.rewards == LAIR or kind.rewards == PUZZLE or kind.rewards == HOLLOW, "%s rolls from a chest's table, not %s" % [kind.id, kind.rewards])
	holding.sort()
	check_equal(holding, PackedStringArray(["boss", "challenge", "lair", "pocket_chest", "puzzle", "rune_hollow", "secret", "treasure"]), "the chest rooms (a pocket world's chest room too, open-world OW13; the Rune Hollow's shrine, MP5c); an ordinary fight none, the reward room gone (RL6b)")
	for gone: StringName in [&"clear", &"reward"]:
		check(_registry.call(&"get_resource", RewardsScript.TABLES, gone) == null, "the %s table is gone (RL3b)" % gone)


## Every sigil but those a boss leaves on a staff of its own (the owner, 2027-01-01), which are in no chest.
func test_every_sigil_can_be_found_in_every_chest() -> void:
	var on_a_staff: Array[StringName] = []
	for rules: Resource in _registry.call(&"get_all", StaffRoll.FOLDER):
		if rules is StaffRollRules and (rules as StaffRollRules).boss_of != &"":
			on_a_staff.append_array((rules as StaffRollRules).sigils)
	check(not on_a_staff.is_empty(), "some are on a boss's staff")
	var sigils: Array[Resource] = _registry.call(&"get_all", ItemKinds.content_of(ItemKinds.SIGIL)[0])
	check(sigils.size() >= 8, "the eight sigils (%d)" % sigils.size())
	for id: StringName in CHESTS + ([MAGICIAN] as Array[StringName]):
		var table := _registry.call(&"get_resource", RewardsScript.TABLES, id) as RewardTable
		var named: Array[StringName] = []
		for entry: RewardEntry in table.entries:
			if entry.kind == ItemKinds.SIGIL:
				named.append(entry.id)
		for sigil: Resource in sigils:
			check(named.has(StringName(str(sigil.get(&"id")))) != on_a_staff.has(StringName(str(sigil.get(&"id")))), "%s names the sigil %s, or a boss's staff has it" % [id, sigil.get(&"id")])


func test_a_third_of_every_chest_is_sigils() -> void:
	for id: StringName in CHESTS + ([MAGICIAN] as Array[StringName]):
		var table := _registry.call(&"get_resource", RewardsScript.TABLES, id) as RewardTable
		check(table != null, "the %s chest" % id)
		if table == null:
			continue
		var sigils: float = 0.0
		var total: float = 0.0
		for entry: RewardEntry in table.entries:
			total += entry.weight
			if entry.kind == ItemKinds.SIGIL:
				sigils += entry.weight
		check(absf(sigils / total - 1.0 / 3.0) < 0.001, "%s: sigils %s of %s" % [id, sigils, total])


func test_a_chamber_chest_holds_what_its_door_says() -> void:
	var table := _registry.call(&"get_resource", RewardsScript.TABLES, &"chamber_cards") as RewardTable
	for entry: RewardEntry in table.entries:
		check_equal(entry.kind, ItemKinds.CARD, "a fight for cards gives a card")
	check(table.entries.size() >= 3, "a line for each choice")
	check(table.entries.any(func(entry: RewardEntry) -> bool: return entry.max_complexity == 1), "one of common cards alone: no foe drops them there, and any card comes a tier richer")


func test_a_tables_problems_are_named() -> void:
	var table := RewardTable.new()
	check_equal(table.problems().size(), 2, "no id and no lines")
	table.id = &"bad"
	table.entries = [RewardEntry.make(&"gem", &"ruby"), RewardEntry.make(ItemKinds.COIN, &"bolt", 0, 0.0), RewardEntry.make(ItemKinds.POTION), null] as Array[RewardEntry]
	# The gem's kind; the coins' id, count and weight; the potion naming none; the empty line.
	check_equal(table.problems().size(), 6, "every line's problems: %s" % [table.problems()])


func test_every_kind_of_reward_wraps_an_item() -> void:
	var tables: Array[Resource] = _registry.call(&"get_all", RewardsScript.TABLES)
	var kinds: Dictionary = {}
	for found: Resource in tables:
		for entry: RewardEntry in (found as RewardTable).entries:
			kinds[entry.kind] = true
	for kind: StringName in [ItemKinds.CARD, ItemKinds.POTION, ItemKinds.COIN]:
		check(kinds.has(kind), "a table gives a %s, an inventory item" % kind)
	check(ItemLooks.content_of(ItemKinds.POTION, &"healing", _registry) is PotionBase, "the healing potion")
	check(ItemLooks.content_of(ItemKinds.POTION, &"max_health", _registry) is PotionBase, "the max health potion")
	check(ItemLooks.content_of(ItemKinds.COIN, CoinBase.ID, _registry) is CoinBase, "the coin")


## Run loop RL6b: each chest has a card of a higher level, a modest share (a tenth of its weight at
## most), taken from its plain card line so the sigils stay a third; level 3 only in the boss's and the
## secret room's.
func test_every_chest_has_a_modest_line_of_a_card_a_level_up() -> void:
	var tops: Dictionary = {&"treasure": 2, &"challenge": 2, &"boss": 3, &"secret": 3}
	for id: StringName in tops:
		var table := _registry.call(&"get_resource", RewardsScript.TABLES, id) as RewardTable
		var total: float = 0.0
		var higher: float = 0.0
		var top: int = CardLevels.FIRST
		for entry: RewardEntry in table.entries:
			total += entry.weight
			if entry.kind == ItemKinds.CARD and entry.level > CardLevels.FIRST:
				higher += entry.weight
				top = maxi(top, entry.level)
		check(higher > 0.0 and higher <= total * 0.1, "%s: a card of a higher level, modest (%s of %s)" % [id, higher, total])
		check_equal(top, int(tops[id]), "%s: its highest level" % id)


## Whether any reward table names `id`.
func _in_a_table(id: StringName) -> bool:
	for table: RewardTable in _registry.call(&"get_all", RewardsScript.TABLES):
		for entry: RewardEntry in table.entries:
			if entry.id == id:
				return true
	return false


## Run loop RL7b: every relic can be found in every chest and at the staff, sigil and relic altar, at
## its tier's weight (a ward rare, Splitting Seed and Echoing Bell very rare, rarer than the wards),
## each altar line with its price. A relic lies in all of them or in none (one won
## only from a foe that wears it, `EnemyBase.relic_drops`; the owner, 2026-12-22).
func test_every_relic_lies_in_every_chest_and_on_the_altar() -> void:
	var relics: Array[Resource] = _registry.call(&"get_all", ItemKinds.content_of(ItemKinds.RELIC)[0])
	check(relics.size() >= 5, "the five relics (%d)" % relics.size())
	for id: StringName in CHESTS + ([&"shelf"] as Array[StringName]):
		var table := _registry.call(&"get_resource", RewardsScript.TABLES, id) as RewardTable
		var weights: Dictionary = {}
		for entry: RewardEntry in table.entries:
			if entry.kind == ItemKinds.RELIC:
				weights[entry.id] = entry.weight
				if id == &"shelf":
					check(entry.price > 0, "%s prices %s" % [id, entry.id])
		for found: Resource in relics:
			var relic := found as RelicBase
			check(weights.has(relic.id) == _in_a_table(relic.id), "%s names the relic %s, as the others do" % [id, relic.id])
			if relic.ward != &"" and weights.has(relic.id) and weights.has(&"echoing_bell"):
				check(float(weights[relic.id]) > float(weights[&"echoing_bell"]), "%s: a ward (rare) weighs more than a very rare relic" % id)
	var shelf := _registry.call(&"get_resource", RewardsScript.TABLES, &"shelf") as RewardTable
	var sells: bool = false
	for altar: ShelfAltar in shelf.altars:
		if altar.kinds.has(ItemKinds.RELIC):
			sells = true
	check(sells, "an altar sells the relic lines")


## The lair's chest (the owner, 2026-12-08): a choice of a relic or a staff only, every relic in it,
## its staffs rarer than the treasure room's rarest, and its relics leaning rarer than the treasure
## room's (the very rare ones weighing more than a ward).
func test_the_lairs_chest_is_a_rare_relic_or_staff() -> void:
	var lair := _registry.call(&"get_resource", RewardsScript.TABLES, LAIR) as RewardTable
	var treasure := _registry.call(&"get_resource", RewardsScript.TABLES, &"treasure") as RewardTable
	check(lair != null and treasure != null, "the lair's and the treasure room's tables are there")
	if lair == null or treasure == null:
		return
	var relics: Dictionary = {}
	var lowest: int = STAFF_TIERS.size()
	for entry: RewardEntry in lair.entries:
		check(entry.kind == ItemKinds.RELIC or entry.kind == ItemKinds.STAFF, "the lair's %s line is a relic or a staff" % entry.kind)
		if entry.kind == ItemKinds.STAFF:
			lowest = mini(lowest, STAFF_TIERS.find(entry.id))
		elif entry.kind == ItemKinds.RELIC:
			relics[entry.id] = entry.weight
	var treasure_top: int = -1
	for entry: RewardEntry in treasure.entries:
		if entry.kind == ItemKinds.STAFF:
			treasure_top = maxi(treasure_top, STAFF_TIERS.find(entry.id))
	check(lowest < STAFF_TIERS.size() and lowest > treasure_top, "its least staff (%d) rarer than the treasure room's rarest (%d)" % [lowest, treasure_top])
	for found: Resource in _registry.call(&"get_all", ItemKinds.content_of(ItemKinds.RELIC)[0]):
		var relic := found as RelicBase
		check(relics.has(relic.id) == _in_a_table(relic.id), "the lair's chest names the relic %s" % relic.id)
		if relic.ward != &"" and relics.has(relic.id) and relics.has(&"echoing_bell"):
			check(float(relics[&"echoing_bell"]) > float(relics[relic.id]), "a very rare relic weighs more than a ward in the lair's chest")


## A puzzle room's chest (open-world OW6, the owner, 2026-12-10): a choice of a sigil or a relic, every
## sigil and every relic in it, neither half far rarer than the other.
func test_the_puzzle_rooms_chest_is_a_sigil_or_a_relic() -> void:
	var table := _registry.call(&"get_resource", RewardsScript.TABLES, PUZZLE) as RewardTable
	check(table != null, "the puzzle room's table is there")
	if table == null:
		return
	var weights: Dictionary = {ItemKinds.SIGIL: 0.0, ItemKinds.RELIC: 0.0}
	var ids: Dictionary = {}
	for entry: RewardEntry in table.entries:
		check(weights.has(entry.kind), "its %s line is a sigil or a relic" % entry.kind)
		if weights.has(entry.kind):
			weights[entry.kind] = float(weights[entry.kind]) + entry.weight
			ids[entry.id] = true
	for kind: StringName in [ItemKinds.SIGIL, ItemKinds.RELIC]:
		for found: Resource in _registry.call(&"get_all", ItemKinds.content_of(kind)[0]):
			var id: StringName = found.get(&"id")
			check(ids.has(id) == _in_a_table(id), "the puzzle room's chest names the %s %s" % [kind, id])
	var sigils: float = weights[ItemKinds.SIGIL]
	var relics: float = weights[ItemKinds.RELIC]
	check(relics > sigils * 0.5 and sigils > relics * 0.5, "sigils (%s) and relics (%s) about even" % [sigils, relics])


## The Rune Hollow's shrine (meta progression MP5c, docs/milestones/meta-progression.md, "Where it comes
## from", 1): two power rewards (a card a level up, a relic, a rolled staff, a sigil), no plain card, coin
## or potion; every sigil and relic in it, a third of it sigils; and its kind's pile of Runedust.
func test_the_rune_hollows_shrine_offers_two_power_rewards() -> void:
	var table := _registry.call(&"get_resource", RewardsScript.TABLES, HOLLOW) as RewardTable
	check(table != null, "the Rune Hollow's table is there")
	if table == null:
		return
	check_equal(table.choices, 2, "two power rewards beside the pile")
	var ids: Dictionary = {}
	var sigils: float = 0.0
	for entry: RewardEntry in table.entries:
		check([ItemKinds.CARD, ItemKinds.RELIC, ItemKinds.STAFF, ItemKinds.SIGIL].has(entry.kind), "its %s line is power" % entry.kind)
		if entry.kind == ItemKinds.CARD:
			check(entry.level >= 2, "its card line is a level up")
		if entry.kind == ItemKinds.SIGIL:
			sigils += entry.weight
		ids[entry.id] = true
	check(absf(sigils / table.total_weight() - 1.0 / 3.0) < 0.001, "a third of it sigils")
	for kind: StringName in [ItemKinds.SIGIL, ItemKinds.RELIC]:
		for found: Resource in _registry.call(&"get_all", ItemKinds.content_of(kind)[0]):
			check(ids.has(found.get(&"id")) == _in_a_table(found.get(&"id")), "the shrine names the %s %s" % [kind, found.get(&"id")])
	var kind := _registry.call(&"get_resource", &"room_kinds", HOLLOW) as RoomKind
	check(kind != null and kind.dust == 20 and kind.rewards == HOLLOW, "the Rune Hollow's pile is 20, its power from its own table")
	check(kind != null and kind.fill == RoomKind.FILL_ELITES and kind.door == RoomKind.DOOR_GATHER, "a sealed elite trial behind a gather door")
