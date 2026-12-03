class_name LootRules
extends RefCounted
## The tier roll of a fight's dropped card (docs/milestones/run-loop.md, RL3a, "Rarity tiers"; the
## owner's second answer A, then answer R): each tier's weight, common to fabled (`LootTier`), and how
## the run stat `loot_luck` shifts them toward the rarer tiers, so a relic may. A chest's and an
## altar's rolls (later steps) take their own weights here too.
##
## Plain arithmetic (`* +`, the same on every machine); static only, it keeps nothing and reads no
## node.
##
##     var tier: int = LootRules.tier_of(LootRules.tier_weights(luck), sim.chance(...))

## A fight's card's tier weights, common, uncommon, rare, very rare, fabled (today's crypt: a party of
## two exploring sees a fabled card in about one run in five).
const FIGHT_WEIGHTS: PackedFloat64Array = [66.6, 23.0, 7.0, 2.2, 1.2]


## The tier weights with `luck` (`loot_luck`: 0 as they are): tier `t`'s weight times `(1 + luck)`
## to the power `t`, so luck lifts each rarer tier more and common stays put. A luck at or below -1
## leaves only common.
static func tier_weights(luck: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var step: float = maxf(1.0 + luck, 0.0)
	var lift: float = 1.0
	for tier in FIGHT_WEIGHTS.size():
		out.append(FIGHT_WEIGHTS[tier] * lift)
		lift *= step
	return out


## The tier `roll` (in [0, 1), the run's chance) lands on among `weights` (by index: the tier); common
## when they hold nothing.
static func tier_of(weights: PackedFloat64Array, roll: float) -> int:
	var total: float = 0.0
	for weight: float in weights:
		total += maxf(weight, 0.0)
	if total <= 0.0:
		return LootTier.COMMON
	var aim: float = roll * total
	for tier in weights.size():
		var weight: float = maxf(weights[tier], 0.0)
		if aim < weight:
			return LootTier.clamp_tier(tier)
		aim -= weight
	# A roll at the very top (rounding): the last tier with any weight.
	for tier in range(weights.size() - 1, -1, -1):
		if weights[tier] > 0.0:
			return LootTier.clamp_tier(tier)
	return LootTier.COMMON
