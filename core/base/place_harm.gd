class_name PlaceHarm
extends Resource
## How much harder the foes of one place of a run hit (the owner, 2026-12-29: "bosses should hit harder"; a boss deals
## what its spells and its `ActorStats.power` say wherever it stands, so a late one hit no harder than the first): a
## factor on the damage of their spells, for each kind of foe its own. One entry of `RunScaling.per_place`; the area
## Difficulty puts it on each body as it stands (`Actor.harm`). An enemy whose data says `EnemyBase.own_harm` has none.

## The bosses' and the mini bosses', with their partners, their pieces and their adds.
@export_range(0.05, 10.0, 0.05) var bosses: float = 1.0
## The elites'.
@export_range(0.05, 10.0, 0.05) var elites: float = 1.0
## Every other enemy's.
@export_range(0.05, 10.0, 0.05) var others: float = 1.0


static func make(of_bosses: float, of_elites: float = 1.0, of_others: float = 1.0) -> PlaceHarm:
	var made := PlaceHarm.new()
	made.bosses = of_bosses
	made.elites = of_elites
	made.others = of_others
	return made


## What is wrong with it, one line each, named `what` (empty when every factor is above 0, finite and
## `ScaleCurve.MOST` at most).
func problems(what: String) -> PackedStringArray:
	var found := PackedStringArray()
	for pair: Array in [["bosses", bosses], ["elites", elites], ["others", others]]:
		var value: float = pair[1]
		if not (value > 0.0) or not is_finite(value) or value > ScaleCurve.MOST:
			found.append("%s: %s %s; above 0, %s at most." % [what, pair[0], value, ScaleCurve.MOST])
	return found
