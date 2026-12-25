class_name StaggerRules
extends Resource
## The stagger rules (the owner's decision of 2026-12-07, gameplay/combat/README.md, "Stagger"): the
## numbers a designer tunes, in one file (`gameplay/combat/stagger_rules.tres`), which Combat loads by
## its literal path. Each kind of body is a row (`StaggerKind`); what fills a meter besides damage,
## and how long a daze lasts, are shared by every kind. It has no `id`, so the registry skips it.

## The kinds, each named by its `id` (enemy, elite, wizard, soul, boss, mini_boss).
@export var kinds: Array[StaggerKind] = []
## The whole meter of a kind that dazes, as times its interrupt mark (the owner, 2026-12-07: 2.5).
@export_range(1.0, 10.0, 0.05, "or_greater") var daze_scale: float = 2.5
## Meter points (health points) a shove adds, per pixel a second of the push the body takes (after its mass): a
## heavy hit, a slam, a storm hit, a plow's carry shove the meter more than their damage alone.
@export_range(0.0, 1.0, 0.001, "or_greater") var shove_share: float = 0.02
## The share of the body's interrupt mark a freeze adds as it lands.
@export_range(0.0, 4.0, 0.05, "or_greater") var freeze_share: float = 0.5
## How long a full meter dazes a body that dazes, in seconds.
@export_range(0.0, 10.0, 0.05, "or_greater") var daze_seconds: float = 2.0
## The kind of a body whose data names none it knows.
@export var fallback: StringName = &"enemy"


## The row named `id`, else the fallback's, else null.
func kind_of(id: StringName) -> StaggerKind:
	var found: StaggerKind = null
	for kind: StaggerKind in kinds:
		if kind == null:
			continue
		if kind.id == id:
			return kind
		if kind.id == fallback:
			found = kind
	return found


## True when a row is named `id`.
func has_kind(id: StringName) -> bool:
	for kind: StaggerKind in kinds:
		if kind != null and kind.id == id:
			return true
	return false


## What is wrong with the rules, as lines for the content checks (empty when nothing is).
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var seen: Dictionary[StringName, bool] = {}
	for kind: StaggerKind in kinds:
		if kind == null:
			out.append("an empty stagger kind: remove it")
			continue
		out.append_array(kind.problems())
		if seen.has(kind.id):
			out.append("stagger kind '%s' is named twice" % kind.id)
		seen[kind.id] = true
	for kind: StaggerKind in kinds:
		if kind != null and kind.dazes and not (daze_seconds > 0.0):
			out.append("stagger kind '%s' dazes but daze_seconds is 0: set it above 0" % kind.id)
			break
	if not has_kind(fallback):
		out.append("the fallback stagger kind '%s' has no row" % fallback)
	if not (shove_share >= 0.0) or not (freeze_share >= 0.0) or not (daze_seconds >= 0.0):
		out.append("shove_share, freeze_share and daze_seconds are 0 or more")
	if not (daze_scale > 1.0):
		out.append("daze_scale is above 1: a dazing body's whole meter is past its mark")
	return out
