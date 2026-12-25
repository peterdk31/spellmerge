class_name RewardTable
extends Resource
## A reward table (connected biomes CB10, docs/milestones/connected-biomes.md, decisions 16 and 17):
## what a reward offers its choices from, one weighted line each (`RewardEntry`). One file per
## table, `content/rewards/<id>.tres`, found by the registry under `rewards`; the first is
## `clear`, what a room's clear offers. The Rewards area rolls each player's choices from it, each
## choice a line other than the ones already offered (as long as lines are left). Read-only content.

## Unique name, also its folder's; the registry finds it by this.
@export var id: StringName = &""
## Its lines.
@export var entries: Array[RewardEntry] = []
## A shop's table only (docs/milestones/run-loop.md, RL4): its altars, each a few of the shop's spots
## selling one type of its lines (`ShelfAltar`), in the order they take the spots. Empty: one shelf of
## any line, as before altars.
@export var altars: Array[ShelfAltar] = []
## How many choices a roll of it offers each seat (meta progression MP5c: the Rune Hollow's two power
## rewards beside its shrine's pile). 0: the seat's `reward_choices` run stat, as every chest.
@export_range(0, 8) var choices: int = 0
## The run stat (`RunStats`) that, above 0, gives each seat that many more offers at the run's first
## clear rolled from this table (meta progression MP14: the treasure table's `first_treasure_bonus`,
## the perk Lucky Start: one more chest each in the run's first treasure room). Empty: none.
@export var first_bonus: StringName = &""
## How many tiers richer than another chest of its room a chest rolled from it is (an island's across a
## gap, docs/milestones/across-the-void.md: 1). 0: as every chest.
@export_range(0, 4) var richer: int = 0
## A shop's table only: the share of the usual price each of its wares costs (an island's peddler, who
## sells cheap). 1: the usual price.
@export_range(0.1, 4.0) var price_share: float = 1.0


## The sum of its lines' weights (lines that weigh nothing or less count nothing).
func total_weight() -> float:
	var total: float = 0.0
	for entry: RewardEntry in entries:
		if entry != null and entry.weight > 0.0:
			total += entry.weight
	return total


## True when an offer's first choice is rolled among its lines marked so (`RewardEntry.opens`).
func has_openers() -> bool:
	return entries.any(func(entry: RewardEntry) -> bool: return entry != null and entry.opens and entry.weight > 0.0)


## How many different things it can offer with `cards` the cards there are: each card any line gives
## once, whatever its count or level, and each other line's item and count once.
func different_offers(cards: RewardCards) -> int:
	var things: Dictionary[String, bool] = {}
	for entry: RewardEntry in entries:
		if entry == null or entry.weight <= 0.0:
			continue
		if entry.kind != ItemKinds.CARD:
			things["%s %s %d" % [entry.kind, entry.id, entry.count]] = true
			continue
		for at in cards.size():
			if cards.line_gives(entry, at):
				things["%s %s" % [entry.kind, cards.ids[at]]] = true
	return things.size()


## What is wrong with it, one line each: no id, no line, an empty line, each line's own.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var name: String = "The reward table '%s'" % id
	if id == &"":
		found.append("A reward table has no id.")
	if entries.is_empty():
		found.append("%s: no lines." % name)
	if choices < 0:
		found.append("%s: choices %d is below 0." % [name, choices])
	if richer < 0:
		found.append("%s: richer %d is below 0." % [name, richer])
	if not is_finite(price_share) or price_share <= 0.0:
		found.append("%s: price_share %s must be above 0." % [name, price_share])
	if first_bonus != &"" and not RunStats.has(first_bonus):
		found.append("%s: first_bonus '%s' is no run stat (RunStats.ROWS)." % [name, first_bonus])
	for entry: RewardEntry in entries:
		if entry == null:
			found.append("%s: an empty line." % name)
		else:
			found.append_array(entry.problems(name))
	for altar: ShelfAltar in altars:
		if altar == null:
			found.append("%s: an empty altar." % name)
		else:
			found.append_array(altar.problems(name))
	return found
