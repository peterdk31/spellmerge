extends "res://tests/support/suite.gd"
## The reward tables (content/rewards, connected biomes CB10): each one the registry finds has no
## problem (`RewardTable.problems`), every line wraps an item that is there (the owner, 2026-11-19:
## a card it names is a card, a potion a potion, the coin the coin), and the chests (docs/milestones/
## run-loop.md, RL3b): only the treasure, challenge, secret and boss rooms hold one (the reward room
## gone, RL6b), each kind's table is there, a third of each chest's weight is sigils, and each chest
## has a modest line of a card a level up (RL6b), the boss's and the secret room's of level 3 too.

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
const CHESTS: Array[StringName] = [&"treasure", &"challenge", &"secret", &"boss"]


func test_only_the_chest_rooms_hold_a_chest_and_their_tables_are_there() -> void:
	var holding := PackedStringArray()
	for found: Resource in _registry.call(&"get_all", &"room_kinds"):
		var kind := found as RoomKind
		if kind == null or kind.rewards == &"":
			continue
		holding.append(String(kind.id))
		check(_registry.call(&"get_resource", RewardsScript.TABLES, kind.rewards) is RewardTable, "%s's table %s is there" % [kind.id, kind.rewards])
		check(CHESTS.has(kind.rewards), "%s rolls from a chest's table, not %s" % [kind.id, kind.rewards])
	holding.sort()
	check_equal(holding, PackedStringArray(["boss", "challenge", "secret", "treasure"]), "the chest rooms; an ordinary fight none, the reward room gone (RL6b)")
	for gone: StringName in [&"clear", &"reward"]:
		check(_registry.call(&"get_resource", RewardsScript.TABLES, gone) == null, "the %s table is gone (RL3b)" % gone)


func test_every_sigil_can_be_found_in_every_chest() -> void:
	var sigils: Array[Resource] = _registry.call(&"get_all", ItemKinds.content_of(ItemKinds.SIGIL)[0])
	check(sigils.size() >= 8, "the eight sigils (%d)" % sigils.size())
	for id: StringName in CHESTS:
		var table := _registry.call(&"get_resource", RewardsScript.TABLES, id) as RewardTable
		var named: Array[StringName] = []
		for entry: RewardEntry in table.entries:
			if entry.kind == ItemKinds.SIGIL:
				named.append(entry.id)
		for sigil: Resource in sigils:
			check(named.has(StringName(str(sigil.get(&"id")))), "%s names the sigil %s" % [id, sigil.get(&"id")])


func test_a_third_of_every_chest_is_sigils() -> void:
	for id: StringName in CHESTS:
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


## Run loop RL7b: every relic can be found in every chest and at the staff, sigil and relic altar, at
## its tier's weight (a ward rare, Splitting Seed and Echoing Bell very rare, rarer than the wards),
## each altar line with its price; no relic drops from a foe (no other table names one).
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
			check(weights.has(relic.id), "%s names the relic %s" % [id, relic.id])
			if relic.ward != &"" and weights.has(relic.id) and weights.has(&"echoing_bell"):
				check(float(weights[relic.id]) > float(weights[&"echoing_bell"]), "%s: a ward (rare) weighs more than a very rare relic" % id)
	var shelf := _registry.call(&"get_resource", RewardsScript.TABLES, &"shelf") as RewardTable
	var sells: bool = false
	for altar: ShelfAltar in shelf.altars:
		if altar.kinds.has(ItemKinds.RELIC):
			sells = true
	check(sells, "an altar sells the relic lines")
