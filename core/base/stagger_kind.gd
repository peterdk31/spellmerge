class_name StaggerKind
extends Resource
## One kind of body's stagger numbers (the owner's decisions of 2026-12-07, gameplay/combat/README.md,
## "Stagger"): a row of the stagger rules (`StaggerRules.kinds`), named by its `id`. A body takes
## the row its data names (`EnemyBase.stagger`: `enemy`, `boss`, `mini_boss`), an elite the
## `elite` row in place of `enemy`, a wizard `wizard` and a soul `soul` (`Actor.stagger_kind`).
## Read-only data: Combat copies the shares into its rows as the body is registered, and works the
## marks out from the body's most health (after its scaling: depth, players, elite) as it fills.

## The kind's name, as the data names it.
@export var id: StringName = &""
## The interrupt mark as a share of the body's most health: a wind-up breaks when the meter's
## interrupt part reaches it (the owner, 2026-12-07: "Early on, enemies should be easy to interrupt").
## 0: the body has no meter at all.
@export_range(0.0, 2.0, 0.01, "or_greater") var mark_share: float = 0.25
## True when a full meter dazes the body (bosses and mini bosses): it acts no more for the rules'
## `daze_seconds`, then the meter empties. Its whole meter is the rules' `daze_scale` times its mark;
## a kind that does not daze has its whole at its mark (it is only interrupted).
@export var dazes: bool = false
## The share of its mark the meter drains a second, the interrupt part and the whole alike.
@export_range(0.0, 4.0, 0.01, "or_greater") var drain_share: float = 0.4
## True when its meter's changes are told on the bus (`Events.stagger_changed`) for the HUD: a
## wizard's corner panel, a boss's bar. The others' meters are drawn from Combat's view by Feel.
@export var told: bool = false


## What is wrong with the numbers, as lines for the content checks (empty when nothing is).
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"":
		out.append("a stagger kind has no id: name it (enemy, elite, wizard, soul, boss, mini_boss)")
	if not (mark_share >= 0.0) or not (drain_share >= 0.0):
		out.append("stagger kind '%s': mark_share and drain_share are 0 or more" % id)
	return out
