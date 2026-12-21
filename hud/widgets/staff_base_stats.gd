extends RefCounted
## A staff's own base stats, and each compared with another staff's (the owner, 2026-12-21: "The
## comparisons should only compare base stats"): Slots, Draw, Damage ×, Cooldown, Wind-up, Max mana,
## Mana regen and Spread, read from its `StaffBase` and, for a rolled staff, its `StaffNumbers`,
## never from the cards on it (that is `item_stats.gd`'s plan reading, the item card's). Pure and
## static: it keeps nothing and draws nothing; the popover (`popover.gd`) draws the rows it makes.
##
## Each stat is better one way (`STATS`' `better`: more slots, draw, damage, mana and regen are
## better; a shorter cooldown and wind-up and a tighter spread are), and a compared row says which way
## it went with `ItemStats`' rows (`way` BETTER, WORSE or SAME, and words beside the arrow: "+1 more",
## "-0.1s faster"), never by colour alone.
##
##     var rows: Array[Dictionary] = StaffBaseStats.compare(StaffBaseStats.of_staff(crystal, rolled), StaffBaseStats.of_staff(maul))
##     rows[0]   # {"key": &"slots", "label": "Slots", "short": "SLOT", "value": "6", "way": BETTER, "words": "+1 more"}

const ItemStatsScript := preload("res://hud/widgets/item_stats.gd")

## Each base stat, in the order shown: its key (a `StaffBase` field), its label (full and short, the
## short in a 4-player quarter), which way is better (1 more, -1 less), its unit, its decimals, and
## the words a rise and a fall are said in (`ItemStats.row`'s shape).
const STATS: Array[Dictionary] = [
	{"key": &"slots", "label": "Slots", "short": "SLOT", "better": 1, "unit": "", "places": 0, "up": "more", "down": "fewer"},
	{"key": &"draw", "label": "Draw", "short": "DRAW", "better": 1, "unit": "", "places": 0, "up": "more", "down": "fewer"},
	{"key": &"damage_mult", "label": "Damage", "short": "DMG", "better": 1, "unit": "×", "places": 2, "up": "more", "down": "less"},
	{"key": &"cooldown", "label": "Cooldown", "short": "CD", "better": -1, "unit": "s", "places": 2, "up": "slower", "down": "faster"},
	{"key": &"wind_up", "label": "Wind-up", "short": "WIND", "better": -1, "unit": "s", "places": 2, "up": "slower", "down": "faster"},
	{"key": &"max_mana", "label": "Max mana", "short": "MANA", "better": 1, "unit": "", "places": 0, "up": "more", "down": "less"},
	{"key": &"mana_regen", "label": "Mana regen", "short": "REGEN", "better": 1, "unit": "/s", "places": 1, "up": "more", "down": "less"},
	{"key": &"spread", "label": "Spread", "short": "SPR", "better": -1, "unit": "°", "places": 1, "up": "wider", "down": "tighter"},
]


## The base stats of `base`, with `numbers` (a rolled staff's, `ItemStack.numbers()`) in place of its
## own where given: {} for no staff. Draw is always the `StaffBase`'s (a roll does not change it).
static func of_staff(base: StaffBase, numbers: StaffNumbers = null) -> Dictionary:
	if base == null:
		return {}
	var made: Dictionary = {&"draw": float(base.draw)}
	for field: StringName in StaffNumbers.FIELDS:
		if has_stat(field):
			made[field] = float(numbers.get(field)) if numbers != null else float(base.get(field))
	return made


## The base stats of a `Spells.staff_view` plan's staff (its `staff`, the rolled numbers already
## applied): never its casts. {} for an empty or unknown plan.
static func of_plan(plan: Dictionary) -> Dictionary:
	return of_staff(plan.get("staff") as StaffBase)


## True when `key` is one of STATS.
static func has_stat(key: StringName) -> bool:
	for stat: Dictionary in STATS:
		if stat["key"] == key:
			return true
	return false


## One row a stat of `stats`, each compared with the same stat of `against` (empty: nothing to compare
## with, every row's `way` NONE). The rows are `ItemStats.row`'s.
static func compare(stats: Dictionary, against: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if stats.is_empty():
		return rows
	for stat: Dictionary in STATS:
		var key: StringName = stat["key"]
		rows.append(ItemStatsScript.row(stat, float(stats.get(key, 0.0)), against.has(key), float(against.get(key, 0.0))))
	return rows


## How many of `rows` went better and worse: {"better": n, "worse": n}.
static func tally(rows: Array[Dictionary]) -> Dictionary:
	var better: int = 0
	var worse: int = 0
	for row: Dictionary in rows:
		if int(row["way"]) == ItemStatsScript.BETTER:
			better += 1
		elif int(row["way"]) == ItemStatsScript.WORSE:
			worse += 1
	return {"better": better, "worse": worse}
