class_name StaffLadder
extends Resource
## One number of a staff that Heartwood grows, a rung at a time (kept staffs KS6, docs/milestones/kept-staffs.md,
## "Growing a staff"). A step takes the number to the next rung past what it is, and the price is the rung's: a better
## find has less left to pay. Data only (`StaffUpgrades.ladders`).

## The number (one of `StaffNumbers.FIELDS`), which way it grows being `StaffBase.BETTER`'s, and its name for people.
@export var field: StringName = &""
@export var title: String = ""
## The rungs, each better than the one before, and the Heartwood each costs to reach.
@export var rungs: PackedFloat64Array = PackedFloat64Array()
@export var prices: PackedInt32Array = PackedInt32Array()


## The rung past `value` (-1: it is at the end, or past it).
func next_after(value: float) -> int:
	for at in rungs.size():
		if is_better(rungs[at], value):
			return at
	return -1


## Whether `one` is better than `other` (a rolled 0.30000000000000004 is a rung's 0.3: no better, and nothing to pay for).
func is_better(one: float, other: float) -> bool:
	if is_equal_approx(one, other):
		return false
	return one < other if int(StaffBase.BETTER.get(String(field), 1)) < 0 else one > other


## What is wrong with it, a line each.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if not StaffNumbers.FIELDS.has(field) or title == "":
		out.append("'%s' is no number of a staff, or has no title" % field)
	if rungs.is_empty() or rungs.size() != prices.size():
		out.append("%s: %d rungs and %d prices" % [field, rungs.size(), prices.size()])
		return out
	for at in rungs.size():
		if prices[at] < 1:
			out.append("%s: rung %d costs nothing" % [field, at])
		if at > 0 and not is_better(rungs[at], rungs[at - 1]):
			out.append("%s: rung %d is no better than the one before" % [field, at])
	return out
