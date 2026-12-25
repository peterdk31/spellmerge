class_name LootRules
extends RefCounted
## The tier roll of a dropped card and of a chest's card (docs/milestones/run-loop.md, RL3a and RL3b,
## "Rarity tiers"; the owner's second answer A, then answer R): each tier's weight, common to fabled
## (`LootTier`), and what shifts them toward the rarer tiers:
##
## - **depth** (the owner, 2026-12-03: deeper rooms shift a few points up): `DEPTH_SHIFT` points of
##   common for each fight begun before (at most `DEPTH_SHIFT_MOST`), shared among rare, very rare and
##   fabled by `DEPTH_SHARES`; drops and chests alike;
## - **a chest** rolls `richer` tiers richer (one: every tier's weight moved a tier up, fabled keeping
##   its own and very rare's);
## - the run stat **`loot_luck`**, last, lifting each rarer tier more, so a relic may.
##
## An altar's rolls (RL4) take their own weights here too. Plain arithmetic (`* + -`, the same on
## every machine); static only, it keeps nothing and reads no node.
##
##     var tier: int = LootRules.tier_of(LootRules.tier_weights(luck, depth, richer), sim.chance(...))

## A fight's card's tier weights, common, uncommon, rare, very rare, fabled (today's crypt: a party of
## two exploring sees a fabled card in about one run in five).
const FIGHT_WEIGHTS: PackedFloat64Array = [66.6, 23.0, 7.0, 2.2, 1.2]
## The points of common moved up for each fight begun before the room's, and the most moved (from the
## eighth fight on: common 60.6, uncommon 23, rare 11.2, very rare 3.7, fabled 1.5).
const DEPTH_SHIFT: float = 0.75
const DEPTH_SHIFT_MOST: float = 6.0
## How the points moved up are shared, by tier (common gives them, uncommon keeps its own).
const DEPTH_SHARES: PackedFloat64Array = [0.0, 0.0, 0.7, 0.25, 0.05]
## How many tiers richer a chest's card rolls than a drop at the same depth.
const CHEST_RICHER: int = 1


## The tier weights at `depth` (fights begun before the room's: 0 as `FIGHT_WEIGHTS` are), `richer`
## tiers richer (a chest's: `CHEST_RICHER`), with `luck` (`loot_luck`: 0 as they are): first the
## depth's points from common to the rarer tiers, then each weight moved `richer` tiers up (those past
## fabled kept in fabled), then tier `t`'s weight times `(1 + luck)` to the power `t`, so luck lifts
## each rarer tier more and common stays put. A luck at or below -1 leaves only common.
static func tier_weights(luck: float, depth: int = 0, richer: int = 0) -> PackedFloat64Array:
	var shifted: PackedFloat64Array = FIGHT_WEIGHTS.duplicate()
	var moved: float = minf(DEPTH_SHIFT * float(maxi(depth, 0)), minf(DEPTH_SHIFT_MOST, shifted[LootTier.COMMON]))
	shifted[LootTier.COMMON] -= moved
	for tier in shifted.size():
		shifted[tier] += moved * DEPTH_SHARES[tier]
	var out := PackedFloat64Array()
	out.resize(shifted.size())
	out.fill(0.0)
	for tier in shifted.size():
		out[mini(tier + maxi(richer, 0), shifted.size() - 1)] += shifted[tier]
	var step: float = maxf(1.0 + luck, 0.0)
	var lift: float = 1.0
	for tier in out.size():
		out[tier] *= lift
		lift *= step
	return out


## How many tiers richer a fight's cards roll at loot scale `scale` (open-world OW2, decision 10: a
## fight off the way to the boss, `MapRules.off_way_loot`, is one tier step richer): 1 above 1, else 0.
static func richer_of(scale: float) -> int:
	return 1 if scale > 1.0 else 0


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
