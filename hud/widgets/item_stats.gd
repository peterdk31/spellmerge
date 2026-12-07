extends RefCounted
## An item's numbers as the item card shows them, and each number compared with another's (the
## owner, 2026-12-07: "stats (and comparisons) should be clearly visible for every item (also before
## picking them)"). Pure and static: it reads plain views only (a staff's `Spells.staff_view` plan),
## never gameplay, keeps nothing and draws nothing; `item_card.gd` draws what it says.
##
## A staff's numbers (`numbers_of_plan`), the radial builder's reading of a plan: `damage` (its
## cycle's damage, each cast's summed), `delay` (its cooldown, seconds), `mana` (its dearest cast's
## mana), `spread` (degrees) and `slots`. Each is better one way (`STATS`' `better`: more damage
## and slots are better, a shorter delay, lower mana and a tighter spread are), so a comparison row
## says per number which way it went: `way` BETTER, WORSE or SAME, and always in words beside the
## arrow ("+18 more", "+0.1s slower", "+20 costlier", "same"), never by colour alone.
##
##     var rows: Array[Dictionary] = ItemStats.compare(ItemStats.numbers_of_plan(plan), ItemStats.numbers_of_plan(held))
##     rows[0]   # {"key": &"damage", "label": "Damage", "short": "DMG", "value": "25", "way": BETTER, "words": "+18 more"}

const BETTER: int = 1
const WORSE: int = -1
const SAME: int = 0
## Nothing to compare with (an empty hand, a relic with a slot free): the value alone, no arrow.
const NONE: int = 2

## Each number a staff shows, in order: its key in `numbers_of_plan`, its label (full and short, the
## short in a 4-player quarter), which way is better (1 more, -1 less), its unit, how many decimals
## it is shown with, and the words a rise and a fall are said in.
const STATS: Array[Dictionary] = [
	{"key": &"damage", "label": "Damage", "short": "DMG", "better": 1, "unit": "", "places": 1, "up": "more", "down": "less"},
	{"key": &"delay", "label": "Delay", "short": "DLY", "better": -1, "unit": "s", "places": 2, "up": "slower", "down": "faster"},
	{"key": &"mana", "label": "Mana", "short": "MANA", "better": -1, "unit": "", "places": 0, "up": "costlier", "down": "cheaper"},
	{"key": &"spread", "label": "Spread", "short": "SPR", "better": -1, "unit": "°", "places": 1, "up": "wider", "down": "tighter"},
	{"key": &"slots", "label": "Slots", "short": "SLOT", "better": 1, "unit": "", "places": 0, "up": "more", "down": "fewer"},
]
const SAME_WORDS: String = "same"


## A staff plan's numbers (`Spells.staff_view`'s, with its `StaffBase` under `staff`): {} for an
## empty or unknown plan.
static func numbers_of_plan(plan: Dictionary) -> Dictionary:
	var staff: StaffBase = plan.get("staff") as StaffBase
	if plan.is_empty() or staff == null:
		return {}
	var damage: float = 0.0
	var mana: float = 0.0
	var casts: Variant = plan.get("casts", [])
	if casts is Array:
		for cast: Variant in casts:
			if cast is Dictionary:
				damage += float((cast as Dictionary).get("damage", 0.0))
				mana = maxf(mana, float((cast as Dictionary).get("mana", 0.0)))
	return {&"damage": damage, &"delay": staff.cooldown, &"mana": mana, &"spread": staff.spread, &"slots": float(staff.slots)}


## One row a number of `numbers`, each compared with the same number of `against` (empty: nothing to
## compare with, every row's `way` NONE).
static func compare(numbers: Dictionary, against: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if numbers.is_empty():
		return rows
	for stat: Dictionary in STATS:
		var key: StringName = stat["key"]
		rows.append(row(stat, float(numbers.get(key, 0.0)), against.has(key), float(against.get(key, 0.0))))
	return rows


## The row of `stat` (one of STATS) at `value`, against `other` when `compared`.
static func row(stat: Dictionary, value: float, compared: bool, other: float) -> Dictionary:
	var places: int = int(stat["places"])
	var made: Dictionary = {"key": stat["key"], "label": String(stat["label"]), "short": String(stat["short"]), "value": shown(value, places) + String(stat["unit"]), "way": NONE, "words": ""}
	if not compared:
		return made
	var step: float = pow(10.0, -float(places))
	# Compared as shown: each rounded as it is drawn, so the words never contradict the numbers.
	var diff: float = snappedf(snappedf(value, step) - snappedf(other, step), step)
	if absf(diff) < step * 0.5:
		made["way"] = SAME
		made["words"] = SAME_WORDS
		return made
	var rise: bool = diff > 0.0
	made["way"] = BETTER if (int(stat["better"]) > 0) == rise else WORSE
	made["words"] = "%s%s%s %s" % ["+" if rise else "-", shown(absf(diff), places), String(stat["unit"]), String(stat["up"] if rise else stat["down"])]
	return made


## `value` with at most `places` decimals, its trailing zeros dropped ("25", "0.15", "3.5").
static func shown(value: float, places: int) -> String:
	if places <= 0:
		return str(roundi(value))
	var said: String = String.num(snappedf(value, pow(10.0, -float(places))), places)
	if said.contains("."):
		said = said.rstrip("0").trim_suffix(".")
	return said
