class_name StarterCardEffect
extends MetaEffect
## A meta effect that gives the starter builds more cards (docs/milestones/meta-progression.md, "An
## unlock or an upgrade is one folder"; MP11, the Armory's ranks; the owner, 2026-12-15: "More cards to
## the starter builds at the armory"): `cards` more of each build's own rank cards
## (`StarterBuild.rank_cards`, in order) in its bag a rank built, written into the ruling's `starter`
## section (`StarterSection`). Read by Flow's Armory, which dresses a seat in its build with them. The
## Armory's Kit (content/meta/armory_kit) is one.

## How many more of each build's rank cards a rank adds (at least 1).
@export_range(1, 8, 1) var cards: int = 1


func new_section() -> RulingSection:
	return StarterSection.new()


func apply(into: RulingSection, rank: int) -> void:
	var section: StarterSection = into as StarterSection
	if section == null or rank < 1:
		return
	section.cards += cards * rank


## A count below 1 (a rank that adds nothing).
func problems(owner: String) -> PackedStringArray:
	if cards < 1:
		return PackedStringArray(["%s has a starter card effect that adds %d cards, not 1 or more." % [owner, cards]])
	return PackedStringArray()
