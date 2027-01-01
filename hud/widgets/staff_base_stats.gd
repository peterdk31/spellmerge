extends RefCounted
## A staff's own base stats, and each compared with another staff's (the owner, 2026-12-21: "The
## comparisons should only compare base stats"): Slots, Draw, Damage ×, Cooldown, Wind-up, Max mana,
## Mana regen and Spread, read from its `StaffBase` and, for a rolled staff, its `StaffNumbers`,
## never from the cards on it. Pure and static: it keeps nothing and draws nothing; the popover
## (`popover.gd`) draws the rows it makes, and Equipment's list tallies them.
##
## Each stat is better one way (`STATS`' `better`: more slots, draw, damage, mana and regen are
## better; a shorter cooldown and wind-up and a tighter spread are). A compared row says which way it
## went by `way` (BETTER, WORSE or SAME) and its signed difference (`delta`: "+1", "-0.03s", "+0.2×"),
## drawn with an arrow and its colour; no words (the owner, 2026-12-21: "Don't write text in the
## comparison. The colors, signs and arrows says it all").
##
##     var rows: Array[Dictionary] = StaffBaseStats.compare(StaffBaseStats.of_plan(plan), StaffBaseStats.of_plan(held))
##     rows[0]   # {"key": &"slots", "label": "Slots", "short": "SLOT", "value": "6", "way": BETTER, "delta": "+1"}

const ItemStatsScript := preload("res://hud/widgets/item_stats.gd")

const BETTER: int = ItemStatsScript.BETTER
const WORSE: int = ItemStatsScript.WORSE
const SAME: int = ItemStatsScript.SAME
const NONE: int = ItemStatsScript.NONE

## Each base stat, in the order shown: its key (a `StaffBase` field), its label (full and short, the
## short in a 4-player quarter), which way is better (1 more, -1 less), its unit and its decimals; `times`, what its value is shown times, and `rare`, shown only where a
## staff has it.
const STATS: Array[Dictionary] = [
	{"key": &"slots", "label": "Slots", "short": "SLOT", "better": 1, "unit": "", "places": 0},
	{"key": &"draw", "label": "Draw", "short": "DRAW", "better": 1, "unit": "", "places": 0},
	{"key": &"damage_mult", "label": "Damage", "short": "DMG", "better": 1, "unit": "×", "places": 2},
	{"key": &"cooldown", "label": "Cooldown", "short": "CD", "better": -1, "unit": "s", "places": 2},
	{"key": &"wind_up", "label": "Wind-up", "short": "WIND", "better": -1, "unit": "s", "places": 2},
	{"key": &"max_mana", "label": "Max mana", "short": "MANA", "better": 1, "unit": "", "places": 0},
	{"key": &"mana_regen", "label": "Mana regen", "short": "REGEN", "better": 1, "unit": "/s", "places": 1},
	{"key": &"spread", "label": "Spread", "short": "SPR", "better": -1, "unit": "°", "places": 1},
	{"key": &"empty_slot_damage", "label": "Per empty slot", "short": "EMPTY", "better": 1, "unit": "%", "places": 0, "times": 100.0, "rare": true},
]
## The stats that are always the `StaffBase`'s: a roll changes neither.
const OF_BASE: Array[StringName] = [&"draw", &"empty_slot_damage"]


## The base stats of `base`, with `numbers` (a rolled staff's, `ItemStack.numbers()`) in place of its
## own where given: {} for no staff. Some are always the `StaffBase`'s (OF_BASE).
static func of_staff(base: StaffBase, numbers: StaffNumbers = null) -> Dictionary:
	if base == null:
		return {}
	var made: Dictionary = {}
	for stat: Dictionary in STATS:
		var key: StringName = stat["key"]
		var from: Object = numbers if numbers != null and not OF_BASE.has(key) else base
		made[key] = float(from.get(key)) * float(stat.get("times", 1.0))
	return made


## The base stats of a `Spells.staff_view` plan's staff (its `staff`, the rolled numbers already
## applied): never its casts or cards. {} for an empty or unknown plan.
static func of_plan(plan: Dictionary) -> Dictionary:
	return of_staff(plan.get("staff") as StaffBase)


## One row a stat of `stats`, each compared with the same stat of `against` (empty: nothing to compare
## with, every row's `way` NONE).
static func compare(stats: Dictionary, against: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if stats.is_empty():
		return rows
	for stat: Dictionary in STATS:
		var key: StringName = stat["key"]
		if bool(stat.get("rare", false)) and is_zero_approx(float(stats.get(key, 0.0))) and is_zero_approx(float(against.get(key, 0.0))):
			continue
		rows.append(row(stat, float(stats.get(key, 0.0)), against.has(key), float(against.get(key, 0.0))))
	return rows


## The row of `stat` (one of STATS) at `value`, against `other` when `compared`: compared as shown,
## each rounded as it is drawn, so the sign never contradicts the numbers.
static func row(stat: Dictionary, value: float, compared: bool, other: float) -> Dictionary:
	var places: int = int(stat["places"])
	var unit: String = String(stat["unit"])
	var made: Dictionary = {"key": stat["key"], "label": String(stat["label"]), "short": String(stat["short"]), "value": ItemStatsScript.shown(value, places) + unit, "way": NONE, "delta": ""}
	if not compared:
		return made
	var step: float = pow(10.0, -float(places))
	var diff: float = snappedf(snappedf(value, step) - snappedf(other, step), step)
	if absf(diff) < step * 0.5:
		made["way"] = SAME
		return made
	var rise: bool = diff > 0.0
	made["way"] = BETTER if (int(stat["better"]) > 0) == rise else WORSE
	made["delta"] = "%s%s%s" % ["+" if rise else "-", ItemStatsScript.shown(absf(diff), places), unit]
	return made


## How many of `rows` went better and worse: {"better": n, "worse": n}.
static func tally(rows: Array[Dictionary]) -> Dictionary:
	var better: int = 0
	var worse: int = 0
	for made: Dictionary in rows:
		if int(made["way"]) == BETTER:
			better += 1
		elif int(made["way"]) == WORSE:
			worse += 1
	return {"better": better, "worse": worse}
