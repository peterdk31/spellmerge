class_name StatEffect
extends MetaEffect
## A meta effect that changes a run stat (docs/milestones/meta-progression.md, "An unlock or an
## upgrade is one folder"): its `change` (a `StatChange` of a `RunStats` row), written into the
## ruling's `stats` section (`StatsSection`) once per rank built, every seat's. Full Purse's
## `start_coins` +15 a rank is one.

## The change each rank makes.
@export var change: StatChange = null


func new_section() -> RulingSection:
	return StatsSection.new()


func apply(into: RulingSection, rank: int) -> void:
	var section: StatsSection = into as StatsSection
	if section == null or change == null:
		return
	for i in rank:
		section.changes.append(change)


## No change, or its own problems (`StatChange.problems`: a row `RunStats` has not, an amount that is
## not a number).
func problems(owner: String) -> PackedStringArray:
	if change == null:
		return PackedStringArray(["%s has a stat effect with no change." % owner])
	return change.problems("%s, its stat effect" % owner)
