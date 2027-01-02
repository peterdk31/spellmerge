extends WizardEffect
## A trial of the first playthrough's bench: an upgrade whose ranks each give their own share of a wizard's stat, where the
## game's (`WizardEffect`) all give the same.

## What each rank adds, in basis points of the stat.
var steps: PackedInt32Array = []


func apply(into: RulingSection, rank: int) -> void:
	var section := into as WizardSection
	if section != null:
		for at in mini(rank, steps.size()):
			section.add(stat, steps[at])
