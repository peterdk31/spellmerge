class_name ChestOdds
extends RefCounted
## How a chest picks the card of a line of any card (docs/milestones/run-loop.md, RL3b, "Chests:
## fewer, bigger, 1 of 3" and "Rarity tiers"): its tier first, by `tier_weights` (`LootRules` a tier
## richer than a drop, at the chest's depth, with the party's `loot_luck`), a tier with none of the
## cards the line allows falling to the next lower (then higher); then one of that tier's by the build
## lean (`lean`, `LootLean.weigh`: the party's element, a carrier's wanted modifiers, a copy held, the
## complexity floor rising with depth). `RewardRoll` asks it with the run's chance it rolled; a roll
## with none (a shop's shelf) picks evenly among the cards a line allows, as it always did.
##
## Plain data, made by the Rewards area for one roll; it keeps nothing between rolls and reads no
## node.

## The run's chance's purpose for a chest card's tier (keyed by the seat, counted as the card's pick).
const TIER_PURPOSE: StringName = &"reward_tier"
## And for a reroll's (apart, so a reroll never shifts the seat's later offers).
const REROLL_TIER_PURPOSE: StringName = &"reward_reroll_tier"

## The tier weights, common to fabled (`LootRules.tier_weights`).
var tier_weights: PackedFloat64Array = PackedFloat64Array()
## Each card's tier (`LootTier`), by its index in the roll's `RewardCards`.
var tiers: PackedInt32Array = PackedInt32Array()
## Each card's weight (`LootLean.weigh`), by the same index; empty: even.
var lean: PackedFloat64Array = PackedFloat64Array()
## How many times its line's weight each relic weighs (`LootLean.ward_lean`, run loop RL7b), by relic id;
## a relic not in it weighs as its line says.
var relic_lean: Dictionary[StringName, float] = {}
## The purpose the tier is rolled under (`TIER_PURPOSE` or `REROLL_TIER_PURPOSE`).
var tier_purpose: StringName = TIER_PURPOSE


## What the line `entry` weighs in this roll: its own weight, a relic's times its `relic_lean`.
func weight_of(entry: RewardEntry) -> float:
	if entry.kind == ItemKinds.RELIC:
		return entry.weight * float(relic_lean.get(entry.id, 1.0))
	return entry.weight


## The card (its index) picked among `allowed` (indices the line allows; none: -1): the tier `tier_roll`
## lands on (in [0, 1)), then one of the allowed cards of that tier by `card_roll`.
func pick(allowed: PackedInt32Array, tier_roll: float, card_roll: float) -> int:
	if allowed.is_empty():
		return -1
	if tiers.is_empty():
		return allowed[mini(floori(card_roll * float(allowed.size())), allowed.size() - 1)]
	var among: PackedInt32Array = Loot.of_tier(tiers, LootRules.tier_of(tier_weights, tier_roll), allowed)
	if lean.size() != tiers.size():
		return among[mini(floori(card_roll * float(among.size())), among.size() - 1)]
	return LootLean.pick(lean, among, card_roll)


## The card (its index) picked among `allowed` by the build lean alone, no tier (a narrowed line's,
## `RewardEntry.is_narrowed`); evenly without a lean; none: -1.
func pick_by_lean(allowed: PackedInt32Array, card_roll: float) -> int:
	if allowed.is_empty():
		return -1
	if lean.is_empty():
		return allowed[mini(floori(card_roll * float(allowed.size())), allowed.size() - 1)]
	return LootLean.pick(lean, allowed, card_roll)
