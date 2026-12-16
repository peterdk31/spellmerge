class_name RulingSection
extends RefCounted
## One part of a run's `MetaRuling` (docs/milestones/meta-progression.md, "An unlock or an upgrade is
## one folder"): what one kind of `MetaEffect` worked out for the run, read by that kind's one reader
## (`StatsSection` by Rewards, `RulesSection` by Run, ...). Abstract: each kind is its own small
## class beside its effect, named by its `id()`, so the ruling holds sections without knowing a kind.
## Made at a run's start and only read after (derived from `Sim.meta`, never stored).


## The name the ruling keys it by (each kind's own constant `ID`).
func id() -> StringName:
	return &""
