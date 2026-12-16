class_name DustEffect
extends MetaEffect
## A meta effect that makes every pile of Runedust of a run richer (docs/milestones/meta-progression.md,
## "Pacts", answers 22 and 25; meta progression MP13): `share_bp` basis points more a rank (2500 is
## +25%), written into the ruling's `dust` section (`DustSection`), the shares of every effect added
## (pacts stack, their bonuses added: answer 22). Every pile's scale takes it (`MetaRules.scale_bp`: a
## shrine's, a boss's, a mini boss's, an elite's), read by Rewards as it lays one. A pact's reward is
## one (its harder run pays in richer piles, never a payout).

## How much more Runedust every pile holds a rank, in basis points (10000 = twice as much).
@export_range(1, 100000, 1) var share_bp: int = 2500


func new_section() -> RulingSection:
	return DustSection.new()


func apply(into: RulingSection, rank: int) -> void:
	var section: DustSection = into as DustSection
	if section == null or rank < 1:
		return
	section.add(share_bp * rank)


## A share that adds nothing (or is past 100000, ten times as much).
func problems(owner: String) -> PackedStringArray:
	var out := PackedStringArray()
	if share_bp < 1 or share_bp > 100000:
		out.append("%s has a dust effect of %d basis points, not 1 to 100000." % [owner, share_bp])
	return out
