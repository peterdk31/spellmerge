class_name PerkSatchel
extends PlaceRows
## The perk satchel's rows (docs/milestones/meta-progression.md, "Perks: unlocks in groups", "The hub's
## places"; meta progression MP14): one file, `content/perks/perk_satchel.tres`, naming the place that
## lists the perks (the Steward's, `perk_satchel`), the satchel's look on the Steward's islet and the
## price step. Its rows are made from the content, never listed: a `PerkRow` for every `PerkBase`, each
## handed its group's other perks (the group rule: one set a group) and the step its price grows by for
## each of them unlocked. A new perk, or a new group, is a folder with no edit here. Made anew at each ask
## (`PlaceRow.rows_at`: as a menu opens or an act is applied), never kept.

## The Runedust a perk's price grows by for each perk of its group already unlocked (the plan's 10,
## 15, 20, 25 from a cost of 10).
@export_range(0, 1000) var price_step: int = 5


func rows(registry: Object) -> Array[PlaceRow]:
	var made: Array[PlaceRow] = []
	var perks: Array[PerkBase] = PerkBase.all_of(registry)
	for perk: PerkBase in perks:
		var rivals: Array[PerkBase] = []
		for other: PerkBase in perks:
			if other != perk and other.group == perk.group:
				rivals.append(other)
		made.append(PerkRow.of_perk(perk, place, rivals, price_step))
	return made
