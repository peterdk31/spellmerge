class_name StaffGrowth
extends Resource
## How a rolled staff's numbers grow through a run (the owner, 2026-12-29: staffs "should increase in stats
## progressively. And more than 12 slots should be ok later in a run"): the ranges `StaffRoll.roll` rolls some
## numbers in, by the place of the run the staff is found in (1: the first place, to LAST). In the first place, and
## for a number it does not name, the roll's own rules' ranges hold (`StaffRollRules`). Every rolled staff grows by
## it: chests', shops', elites', the bosses'. One file, `core/items/staff_growth.tres`, loaded by its path.

## The first place of a run, and the last its numbers grow in (a place past it rolls as it does).
const FIRST: int = 1
const LAST: int = 5

## By field (its name as a String): its range Vector2(worst, best) in the second place, the third, to LAST.
@export var ranges: Dictionary[String, PackedVector2Array] = {}


## The range `field` is rolled in at `place`; `own`, its rules', in the first place or for a field not named.
func range_at(field: StringName, place: int, own: Vector2) -> Vector2:
	if place <= FIRST or not ranges.has(String(field)):
		return own
	return ranges[String(field)][mini(place, LAST) - FIRST - 1]


## What is wrong with it, one line each (empty when nothing is): a field no staff rolls, a range missing for a
## place, or one that runs best to worst; every number here is better the higher it is.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	for field: String in ranges:
		if not StaffNumbers.FIELDS.has(StringName(field)):
			found.append("%s: no number a staff rolls (StaffNumbers.FIELDS)" % field)
		if ranges[field].size() != LAST - FIRST:
			found.append("%s: %d ranges; one for each place from the second to the %dth" % [field, ranges[field].size(), LAST])
		var before := Vector2.ZERO
		for span: Vector2 in ranges[field]:
			if span.y < span.x or span.x < before.x or span.y < before.y:
				found.append("%s: %s after %s; worst before best, and no place worse than the one before" % [field, span, before])
			before = span
	return found
