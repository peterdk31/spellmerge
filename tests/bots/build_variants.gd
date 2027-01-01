extends RefCounted
## What-ifs of the build-steering bench (tests/bots/build_odds.gd): changes of a chamber run made in memory for one
## bench and never shipped, so a change can be measured before it is built. TODAY changes nothing. Several are
## joined with a plus: `lean+rerolls`.

const TODAY: StringName = &"today"
## The doors with a theme.
const THEMED: Array[StringName] = [&"chamber_fire", &"chamber_melee", &"chamber_elements", &"chamber_triggers"]
const MODIFIERS: StringName = &"chamber_modifiers"
const CARRIERS: StringName = &"chamber_carriers"
## The modifiers in four families, a door for each: more shots, how they fly, how hard they hit, what they do besides.
const FAMILIES: Dictionary[StringName, Array] = {
	&"chamber_volley": [&"plus_two", &"plus_three", &"nova", &"penta", &"broadside", &"mirror", &"echo", &"fence", &"totem", &"skyfall", &"double", &"triple", &"burst"],
	&"chamber_flight": [&"homing", &"second_look", &"orbit", &"return", &"curl", &"spiral", &"bounce", &"linger", &"slow", &"faster", &"ghost", &"sniper", &"hold"],
	&"chamber_might": [&"bigger", &"overcharge", &"charge", &"heavy", &"lumber", &"growth", &"jolt", &"pierce", &"chain", &"blast", &"plow", &"reach", &"faster_casting", &"quick_recharge"],
	&"chamber_trickery": [&"barrier", &"deflect", &"magnet", &"point_blank", &"possess", &"pull", &"recoil", &"reel", &"second_chance", &"shield", &"siphon", &"spill", &"sticky", &"taunt", &"wellspring", &"zap"],
}
## The door the new ones are made after.
const LIKE: StringName = &"chamber_triggers"
const SHELF: StringName = &"shelf"
const FULLER_SHELF: StringName = &"shelf_fuller"
## By id: what it is, in words.
const TITLES: Dictionary[StringName, String] = {
	TODAY: "The game as it is",
	&"lean": "Build lean three times as strong (`loot_lean` 6, not 2)",
	&"doors": "Themed doors twice as likely, three of each a level at the most",
	&"modifiers": "A door for modifiers (as likely as triggers', two a level)",
	&"families": "A door for each of four families of modifiers (volley, flight, might, trickery), one of each a level",
	&"carriers": "A door for carriers (as likely as triggers', two a level)",
	&"works": "Modifiers and carriers that work with what the party holds up to four times as likely",
	&"rerolls": "Three reward rerolls at the start, not one",
	&"drawn": "Fight doors drawn again as the party comes to them, toward what it holds",
	&"choices": "Four choices in a chest, not three (where its table sets none)",
	&"shelves": "A shop's altar of modifiers and triggers sells four, not two",
	&"simple": "Simple cards stay as likely as at the run's start (nor does rarity rise)",
	&"wish": "The player names a card it wants; one chest of cards in four holds it",
	&"named": "A card door shows one card its chest is sure to hold",
}


class Variant:
	extends RefCounted
	var id: StringName = TODAY
	## Changes of the run stats (`RunStats`), as a run's definition or a perk makes them.
	var stats: Array[StatChange] = []
	## Content it adds to the registry while it is measured, each [folder, resource].
	var content: Array[Array] = []
	## How strongly the doors ahead are drawn toward what the party holds (`build_door_lean.gd`; 0: not at all).
	var door_lean: float = 0.0
	## Each door of a chest of cards shows one of them.
	var named: bool = false
	## How strongly chests and altars lean toward cards that work with the party's (`build_rewards.gd`; 0: not at all).
	var works_lean: float = 0.0
	## The theme a card belongs to besides its own while it is measured, by card.
	var themes: Dictionary[StringName, StringName] = {}
	## The table a shop sells from instead of its own (empty: its own).
	var shelf: StringName = &""
	## How often a chest of cards holds the card its player wants most (0: never but by its rolls).
	var wish: float = 0.0
	## The loot counts no fight begun: `LootLean` never weighs simple cards down, `LootRules` never grows richer.
	var fresh_loot: bool = false
	## What it does to a level's rules, each a Callable(ChamberRules).
	var level_changes: Array[Callable] = []

	## The run definition it plays: `definition` itself where it changes no level.
	func definition_of(definition: RunDefinition) -> RunDefinition:
		if level_changes.is_empty():
			return definition
		var made: RunDefinition = definition.copied()
		for level: ChamberRules in made.chambers:
			for change: Callable in level_changes:
				change.call(level)
		return made

	func add_content(registry: Node) -> void:
		for row: Array in content:
			registry.call(&"add", row[0], row[1])
		for id: StringName in themes:
			var card: SpellComponent = _card(registry, id)
			card.themes = card.themes + ([themes[id]] as Array[StringName])

	func remove_content(registry: Node) -> void:
		for row: Array in content:
			registry.call(&"remove", row[0], (row[1] as Resource).get(&"id"))
		for id: StringName in themes:
			var card: SpellComponent = _card(registry, id)
			card.themes = card.themes.filter(func(theme: StringName) -> bool: return theme != themes[id])

	func _card(registry: Node, id: StringName) -> SpellComponent:
		return registry.call(&"get_resource", &"spells", id) as SpellComponent


## The variant `id` (joined ones apart by a plus; null: one of them is unknown), what it adds made from `registry`.
static func of(id: StringName, registry: Node) -> Variant:
	var made := Variant.new()
	made.id = id
	for part: String in String(id).split("+"):
		match StringName(part):
			TODAY:
				pass
			&"lean":
				made.stats.append(StatChange.make(&"loot_lean", 3.0, StatChange.How.TIMES))
			&"doors":
				made.level_changes.append(_more_themed_doors)
			&"modifiers":
				made.content.append_array(_door(registry, MODIFIERS, [&"modifier", &"multicast", &"copy"], &""))
				made.level_changes.append(_with_door.bind(MODIFIERS, 2.0, 2))
			&"families":
				for family: StringName in FAMILIES:
					made.content.append_array(_door(registry, family, [], family))
					made.level_changes.append(_with_door.bind(family, 1.0, 1))
					for card: StringName in FAMILIES[family]:
						made.themes[card] = family
			&"carriers":
				made.content.append_array(_door(registry, CARRIERS, [&"carrier"], &""))
				made.level_changes.append(_with_door.bind(CARRIERS, 2.0, 2))
			&"works":
				made.works_lean = 3.0
			&"rerolls":
				made.stats.append(StatChange.make(&"start_reward_rerolls", 2.0))
			&"drawn":
				made.door_lean = 6.0
			&"choices":
				made.stats.append(StatChange.make(&"reward_choices", 1.0))
			&"shelves":
				made.content.append([&"rewards", _fuller_shelf(registry)])
				made.shelf = FULLER_SHELF
			&"simple":
				made.fresh_loot = true
			&"wish":
				made.wish = 0.25
			&"named":
				made.named = true
			_:
				return null
	return made


## Whether every part of `id` is a what-if of this file.
static func is_known(id: StringName) -> bool:
	return Array(String(id).split("+")).all(func(part: String) -> bool: return TITLES.has(StringName(part)))


static func title_of(id: StringName) -> String:
	var parts := PackedStringArray()
	for part: String in String(id).split("+"):
		parts.append(TITLES.get(StringName(part), part))
	return " + ".join(parts)


static func _more_themed_doors(level: ChamberRules) -> void:
	for line: KindRule in level.rules.kinds:
		if THEMED.has(line.kind):
			line.weight *= 2.0
			line.max_per_run = 3


static func _with_door(level: ChamberRules, kind: StringName, weight: float, most: int) -> void:
	var line: KindRule = KindRule.make(kind, 1, -2, weight)
	line.max_per_run = most
	level.rules.kinds.append(line)


## The room kind `id` and its chest, as the fight for triggers is but for cards of `card_kinds` and `theme`.
static func _door(registry: Node, id: StringName, card_kinds: Array[StringName], theme: StringName) -> Array[Array]:
	var kind := (registry.call(&"get_resource", &"room_kinds", LIKE) as RoomKind).duplicate(false) as RoomKind
	kind.id = id
	kind.rewards = id
	var table := (registry.call(&"get_resource", &"rewards", LIKE) as RewardTable).duplicate(false) as RewardTable
	table.id = id
	var lines: Array[RewardEntry] = []
	for entry: RewardEntry in table.entries:
		var line := entry.duplicate(false) as RewardEntry
		line.card_kinds = card_kinds
		line.theme = theme
		lines.append(line)
	table.entries = lines
	return [[&"room_kinds", kind], [&"rewards", table]]


## A shop's table with two more spots on its altar of modifiers.
static func _fuller_shelf(registry: Node) -> RewardTable:
	var table := (registry.call(&"get_resource", &"rewards", SHELF) as RewardTable).duplicate(false) as RewardTable
	table.id = FULLER_SHELF
	var altars: Array[ShelfAltar] = []
	for altar: ShelfAltar in table.altars:
		var made := altar.duplicate(false) as ShelfAltar
		made.spots += 2 if made.card_kinds.has(&"modifier") else 0
		altars.append(made)
	table.altars = altars
	return table
