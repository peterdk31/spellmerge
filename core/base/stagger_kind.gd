class_name StaggerKind
extends Resource
## One kind of body's stagger numbers (the owner's decision of 2026-12-07, gameplay/combat/README.md,
## "Stagger"): a row of the stagger rules (`StaggerRules.kinds`), named by its `id`. A body takes
## the row its data names (`EnemyBase.stagger`: `enemy`, `boss`, `mini_boss`), an elite the
## `elite` row in place of `enemy`, a wizard `wizard` and a soul `soul` (`Actor.stagger_kind`).
## Read-only data: the body copies the numbers into Combat's rows as it is registered.

## The kind's name, as the data names it.
@export var id: StringName = &""
## The interrupt mark, in meter points: a wind-up is broken when the meter's interrupt part reaches
## it. 0: the body has no meter at all (a prop).
@export_range(0.0, 1000.0, 0.5, "or_greater") var mark: float = 6.0
## The whole meter, in meter points (below `mark`: as `mark`). Only a kind that `dazes` fills past
## its mark.
@export_range(0.0, 1000.0, 0.5, "or_greater") var full: float = 0.0
## True when a full meter dazes the body (bosses and mini bosses): it acts no more for the rules'
## `daze_seconds`, then the meter empties. Else a full meter only interrupts.
@export var dazes: bool = false
## Meter points drained a second, the interrupt part and the whole alike.
@export_range(0.0, 100.0, 0.25, "or_greater") var drain: float = 3.0
## True when its meter's changes are told on the bus (`Events.stagger_changed`) for the HUD: a
## wizard's corner panel, a boss's bar. The others' meters are drawn from Combat's view by Feel.
@export var told: bool = false


## The whole meter as the body takes it: never below the mark.
func whole() -> float:
	return maxf(full, mark)


## What is wrong with the numbers, as lines for the content checks (empty when nothing is).
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"":
		out.append("a stagger kind has no id: name it (enemy, elite, wizard, soul, boss, mini_boss)")
	if not (mark >= 0.0) or not (full >= 0.0) or not (drain >= 0.0):
		out.append("stagger kind '%s': mark, full and drain are 0 or more" % id)
	if dazes and full <= mark:
		out.append("stagger kind '%s' dazes but its full (%s) is not above its mark (%s): set full above mark" % [id, full, mark])
	return out
