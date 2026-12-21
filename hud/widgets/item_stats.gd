extends RefCounted
## A staff's plan read as numbers, and how a number is shown. Pure and static: it reads plain views
## only (a staff's `Spells.staff_view` plan), never gameplay, keeps nothing and draws nothing.
## Equipment's hand rows show a plan's numbers ("DMG 25  DLY 0.15s  MANA 20", `numbers_of_plan`);
## comparisons are of a staff's base stats only (`staff_base_stats.gd`, the owner, 2026-12-21), which
## take the ways below and `shown`.
##
##     var numbers: Dictionary = ItemStats.numbers_of_plan(plan)
##     ItemStats.shown(0.150, 2)   # "0.15"

## Which way a compared number went: better, worse, the same, or nothing to compare with (an empty
## hand: the value alone, no arrow).
const BETTER: int = 1
const WORSE: int = -1
const SAME: int = 0
const NONE: int = 2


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


## `value` with at most `places` decimals, its trailing zeros dropped ("25", "0.15", "3.5").
static func shown(value: float, places: int) -> String:
	if places <= 0:
		return str(roundi(value))
	var said: String = String.num(snappedf(value, pow(10.0, -float(places))), places)
	if said.contains("."):
		said = said.rstrip("0").trim_suffix(".")
	return said
