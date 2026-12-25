class_name RunStats
extends RefCounted
## The run stats (connected biomes CB10, docs/milestones/connected-biomes.md, "Run stats", decision
## 26): named numbers the run's systems read by name (`value_of`, `whole_of`), never knowing where a
## change came from. Each is worked out for one player at a time: its base (`ROWS`), then the run's
## rule changes in order (`RunRuleChange` targets of `RUN_STAT`, the run's start's unlocks), then
## that player's relics in order (`RelicBase.stat_changes`), then held to its row's range (and
## rounded for a whole number). A new stat is a row here; a new relic is a file.
##
## Plain arithmetic on the changes (`+ - *`, the same on every machine); it keeps nothing, so the
## caller holds what it is worked out from (the run's changes are state where they are kept).
##
##     var choices: int = RunStats.whole_of(&"reward_choices", run_changes, relics)

## One row a stat: its base, the range it is held to and whether it is a whole number.
## - `reward_choices`: how many choices a reward offers ("pick 1 of 3": decision 17, raised from 2 by the owner, 2026-11-19).
## - `start_coins`: the coins put into a player's coin stack as a run starts (decision 18).
## - `price_scale`: what a shop's prices are multiplied by (CB11's shop).
## - `map_reveal`: how many rooms past the seen ones the map shows (CB9's map).
## - `secret_sense`: how far from a room the party entered a secret room shows on this player's own
##   map, in pixels (rectangle to rectangle; CB9's map, the owner's answer of 2026-11-19).
## - `fountain_pool`: what a fountain's pool is multiplied by (CB11).
## - `start_reward_rerolls`: the reward rerolls put into a player's currency bag as a run starts
##   (`RerollBase`; the owner, 2026-11-19: 1 for now).
## - `loot_cards`: the cards a fight's foes drop for each player present as it begins (docs/milestones/
##   run-loop.md, RL3a: the room's budget is the present players' sum, rounded).
## - `loot_lean`: how strongly a dropped card leans toward the party's builds (`LootLean`).
## - `loot_luck`: how far a dropped card's tier roll shifts toward the rarer tiers (`LootRules`).
## - `coin_drop_scale`: what the coins a foe drops are multiplied by (meta progression MP6, the
##   Runekeeper's Rich Dead; `Loot.coins`: the whole part, and one more by the fraction's chance).
## - `heal_drop`: the chance a foe drops a small healing drop as it dies (MP6, the Runekeeper's Mending
##   Drops; 0: none, as before meta progression).
## - `start_keys`: the keys put into a player's currency bag as a run starts (`KeyBase.START_STAT`;
##   meta progression MP14, the perk Pocket Key; 0: none, as before).
## - `special_reveal`: above 0, the rooms of a special kind (`RoomKind.shown_by`) are on the party's map
##   from a biome's start (MP14, the perk Cartographer; read by Flow, as `map_reveal` is).
## - `hollow_reveal`: above 0, every Rune Hollow is on the party's map from a biome's start (MP14, the
##   perk Dowsing Rod; `RoomKind.shown_by` of `rune_hollow`).
## - `merge_price_scale`: what a Spellmerger merge's price is multiplied by, after `price_scale` (MP14,
##   the perk Merger's Thumb; Rewards' merger).
## - `sell_scale`: what a card sold at an altar pays is multiplied by (MP14, the perk Fence's Eye;
##   Rewards' altars).
## - `revive_scale`: what the time a downed wizard takes to revive is multiplied by (MP14, the perk
##   Quick Revive; Coop's revive, from the run's meta ruling).
## - `biome_heals`: the small healing potions lying by the party as each world of a run begins (MP14,
##   the perk Second Wind; Rewards).
## - `start_barrier`: the barrier charges each wizard is given as each world of a run begins (MP14, the
##   perk Warded Start; Combat's barrier).
## - `first_treasure_bonus`: the more chests each player finds at the run's first clear of a table
##   that names it (`RewardTable.first_bonus`: the first treasure room; MP14, the perk Lucky Start).
const ROWS: Dictionary = {
	&"reward_choices": {"base": 3.0, "low": 1.0, "high": 4.0, "whole": true},
	&"start_coins": {"base": 0.0, "low": 0.0, "high": 999.0, "whole": true},
	&"price_scale": {"base": 1.0, "low": 0.1, "high": 10.0, "whole": false},
	&"map_reveal": {"base": 0.0, "low": 0.0, "high": 99.0, "whole": true},
	&"secret_sense": {"base": 0.0, "low": 0.0, "high": 1024.0, "whole": false},
	&"fountain_pool": {"base": 1.0, "low": 0.0, "high": 10.0, "whole": false},
	&"start_reward_rerolls": {"base": 1.0, "low": 0.0, "high": 99.0, "whole": true},
	&"loot_cards": {"base": 1.0, "low": 0.0, "high": 8.0, "whole": false},
	&"loot_lean": {"base": 2.0, "low": 0.0, "high": 20.0, "whole": false},
	&"loot_luck": {"base": 0.0, "low": -0.9, "high": 10.0, "whole": false},
	&"coin_drop_scale": {"base": 1.0, "low": 0.0, "high": 10.0, "whole": false},
	&"heal_drop": {"base": 0.0, "low": 0.0, "high": 1.0, "whole": false},
	&"start_keys": {"base": 0.0, "low": 0.0, "high": 9.0, "whole": true},
	&"special_reveal": {"base": 0.0, "low": 0.0, "high": 1.0, "whole": true},
	&"hollow_reveal": {"base": 0.0, "low": 0.0, "high": 1.0, "whole": true},
	&"merge_price_scale": {"base": 1.0, "low": 0.1, "high": 10.0, "whole": false},
	&"sell_scale": {"base": 1.0, "low": 0.1, "high": 10.0, "whole": false},
	&"revive_scale": {"base": 1.0, "low": 0.1, "high": 10.0, "whole": false},
	&"biome_heals": {"base": 0.0, "low": 0.0, "high": 9.0, "whole": true},
	&"start_barrier": {"base": 0.0, "low": 0.0, "high": 9.0, "whole": true},
	&"first_treasure_bonus": {"base": 0.0, "low": 0.0, "high": 4.0, "whole": true},
}


## True when `stat` is a row.
static func has(stat: StringName) -> bool:
	return ROWS.has(stat)


## Every stat, in the table's order.
static func names() -> Array[StringName]:
	var out: Array[StringName] = []
	for stat: StringName in ROWS:
		out.append(stat)
	return out


## The base of `stat` (0 for no row).
static func base_of(stat: StringName) -> float:
	return float((ROWS.get(stat, {}) as Dictionary).get("base", 0.0))


## `stat` for one player: its base, changed by each of `run_changes` (the run's) and then by each
## relic's changes of `relics` (the player's), each in order, held to its range (rounded when whole).
## A change of another stat, an empty one and a relic that is no `RelicBase` change nothing. 0 for a
## stat no row has (with a warning).
static func value_of(stat: StringName, run_changes: Array[StatChange] = [], relics: Array[Resource] = []) -> float:
	if not ROWS.has(stat):
		push_warning("RunStats: no run stat '%s'." % stat)
		return 0.0
	var row: Dictionary = ROWS[stat]
	var value: float = float(row["base"])
	for change: StatChange in run_changes:
		if change != null and change.stat == stat:
			value = change.changed(value)
	for relic: Resource in relics:
		var held: RelicBase = relic as RelicBase
		if held == null:
			continue
		for change: StatChange in held.stat_changes:
			if change != null and change.stat == stat:
				value = change.changed(value)
	if not is_finite(value):
		value = float(row["base"])
	value = clampf(value, float(row["low"]), float(row["high"]))
	return roundf(value) if bool(row["whole"]) else value


## Every row's value for one player (`value_of`), by name.
static func all_of(run_changes: Array[StatChange] = [], relics: Array[Resource] = []) -> Dictionary:
	var out: Dictionary = {}
	for stat: StringName in names():
		out[stat] = value_of(stat, run_changes, relics)
	return out


## `stat` for one player whose relics do `effects` (`RelicEffects`, run loop RL7c: their stat changes,
## each copy, in the bag's order): `value_of`, the relics' changes after the run's (null: none).
static func value_with(stat: StringName, run_changes: Array[StatChange], effects: RelicEffects) -> float:
	if effects == null or effects.stat_changes.is_empty():
		return value_of(stat, run_changes)
	return value_of(stat, run_changes + effects.stat_changes)


## Every row's value for one player whose relics do `effects` (`value_with`), by name.
static func all_with(run_changes: Array[StatChange], effects: RelicEffects) -> Dictionary:
	var out: Dictionary = {}
	for stat: StringName in names():
		out[stat] = value_with(stat, run_changes, effects)
	return out


## `stat` for one player as a whole number (`value_of`, rounded).
static func whole_of(stat: StringName, run_changes: Array[StatChange] = [], relics: Array[Resource] = []) -> int:
	return roundi(value_of(stat, run_changes, relics))
