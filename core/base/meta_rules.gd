class_name MetaRules
extends Resource
## Runedust's numbers and its one scale (docs/milestones/meta-progression.md, "The currency: Runedust,
## a choice", "Numbers are data"; meta progression MP5b): one file, `content/meta/meta_rules.tres`,
## found by the registry under `meta` and handed to the run by its pool (`ContentPool.meta_rules`).
## Every number is data here, so a balance pass touches this file only; the code's defaults are the
## plan's first numbers.
##
## **Whole numbers, floors in a written order** (no float ever touches an amount): every share is in
## basis points (`BP`, 10000 = × 1), and each step is a floor of its own, in this order:
##
## 1. **The run's scale** (`pile`): `floor(base × scale_bp / 10000)`, where `scale_bp` is 10000 plus
##    the pacts' shares (`scale_bp(shares)`: their `DustEffect`s' basis points, added; the ruling's
##    `dust` section, `DustSection.shares_of`: the pacts on, MP13). Every pile takes it: a dropped one
##    (a boss's, a mini boss's, an elite's: the party's, never scaled by seats) and a shrine's.
## 2. **The party's factor** (a shrine's pile only, each seat's own, MP5c): × `party_bp(players)`
##    (`dust_party_bp`: 1 player 20000, 2 10000, 3 6667, 4 5000: two piles' worth shared by the seats).
## 3. **The seat's streak** (a shrine's pile only, MP5c): × `streak_bp(taken)` (10000 plus
##    `dust_streak_bp` for each Hollow pile the seat took in the run, at most `dust_streak_cap_bp`).
##
## `shrine_pile` is the three in that order; `dropped_pile` the first alone. `depth_pile` grows a
## room kind's own pile by `dust_per_biome_bp` a biome deeper (the Rune Hollow's, MP5c).
##
## Beside Runedust's numbers, the boons' own (MP6): the potion a foe's healing drop is
## (`heal_drop_potion`, the Runekeeper's Mending Drops; its chance is the `heal_drop` run stat); and
## the blueprints' prices at the blueprint table by the drawn thing's tier (MP9, `blueprint_price`).

## One, in basis points.
const BP: int = 10000
## The kind of a reward choice that is a shrine's pile of Runedust (meta progression MP5c: the Rune
## Hollow's pick, beside its power rewards; no item: taken, it is the save's, `dust_taken`). Its count
## is the pile before the seat's streak; the Rewards area's view and the HUD's reward card read it.
const PILE_KIND: StringName = &"runedust"
## The seats there are (`party_bp` takes 1 to SEATS).
const SEATS: int = 4

## Its id in the registry's `meta` folder (one file).
@export var id: StringName = &"meta_rules"
## The party's factor for a shrine's pile, by players (index 0 for one player), in basis points.
@export var dust_party_bp: PackedInt32Array = PackedInt32Array([20000, 10000, 6667, 5000])
## A seat's streak: each Hollow pile taken raises its next by this, in basis points ...
@export var dust_streak_bp: int = 2500
## ... up to this factor, in basis points.
@export var dust_streak_cap_bp: int = 20000
## A room kind's own pile (the Hollow's `RoomKind.dust`) grows by this for each biome deeper in the
## world, in basis points of the pile.
@export var dust_per_biome_bp: int = 5000
## The potion a foe's healing drop is (its id under content/potions; MP6b, the owner's of 2026-12-16:
## "Into the bag"): walked over, it goes into the bag, drunk when needed. The Small Healing Potion
## (15 health) by default.
@export var heal_drop_potion: StringName = &"small_healing"
## A blueprint's price at the blueprint table by the tier of what it draws (`LootTier`: common,
## uncommon, rare, very rare, fabled), in Runedust (meta progression MP9, "Blueprints"; the plan's
## "Balance": 6, 8, 12, 20, 30). An item's own `BlueprintRule.cost` above 0 is its price instead.
@export var blueprint_prices: PackedInt32Array = PackedInt32Array([6, 8, 12, 20, 30])


## The run's scale in basis points from the pacts' shares `shares_bp` (added; never below 0).
static func scale_bp(shares_bp: int) -> int:
	return maxi(BP + shares_bp, 0)


## `amount` times `factor_bp` basis points, floored (never below 0).
static func times(amount: int, factor_bp: int) -> int:
	if amount <= 0 or factor_bp <= 0:
		return 0
	return amount * factor_bp / BP


## A pile of `base` at the run's scale (step 1): what a boss, a mini boss or an elite drops.
static func dropped_pile(base: int, shares_bp: int) -> int:
	return times(base, scale_bp(shares_bp))


## The party's factor for `players` seats (clamped to 1 to SEATS; the last row for more than written).
func party_bp(players: int) -> int:
	if dust_party_bp.is_empty():
		return BP
	return dust_party_bp[mini(clampi(players, 1, SEATS), dust_party_bp.size()) - 1]


## A seat's streak factor after `taken` Hollow piles in the run, in basis points.
func streak_bp(taken: int) -> int:
	return mini(BP + dust_streak_bp * maxi(taken, 0), maxi(dust_streak_cap_bp, BP))


## A shrine's pile for one seat: `base` at the run's scale, then the party's factor for `players`,
## then the seat's streak after `taken` piles, each a floor in that order.
func shrine_pile(base: int, shares_bp: int, players: int, taken: int) -> int:
	return times(times(dropped_pile(base, shares_bp), party_bp(players)), streak_bp(taken))


## The price of a blueprint of a thing of tier `tier` (`LootTier`, clamped) whose own cost is `own`
## (`BlueprintRule.cost`; 0: its tier's price).
func blueprint_price(tier: int, own: int) -> int:
	if own > 0:
		return own
	if blueprint_prices.is_empty():
		return 0
	return blueprint_prices[clampi(tier, 0, blueprint_prices.size() - 1)]


## A room kind's pile `base` grown for a biome `deeper` biomes into the world (0: the first).
func depth_pile(base: int, deeper: int) -> int:
	return times(base, BP + dust_per_biome_bp * maxi(deeper, 0))


## What is wrong with the numbers, one line each (the registry's meta validator).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var owner: String = "The meta rules (%s)" % resource_path
	if dust_party_bp.size() != SEATS:
		found.append("%s give %d party factors (dust_party_bp): give one for each of 1 to %d players." % [owner, dust_party_bp.size(), SEATS])
	for share: int in dust_party_bp:
		if share <= 0:
			found.append("%s have a party factor of %d: each must be above 0." % [owner, share])
			break
	if dust_streak_bp < 0 or dust_per_biome_bp < 0:
		found.append("%s have a streak or depth share below 0." % owner)
	if heal_drop_potion == &"":
		found.append("%s name no potion for a foe's healing drop (heal_drop_potion)." % owner)
	if blueprint_prices.size() != LootTier.TIERS.size():
		found.append("%s give %d blueprint prices (blueprint_prices): give one for each of the %d tiers." % [owner, blueprint_prices.size(), LootTier.TIERS.size()])
	for price: int in blueprint_prices:
		if price <= 0:
			found.append("%s have a blueprint price of %d: each must be above 0." % [owner, price])
			break
	if dust_streak_cap_bp < BP:
		found.append("%s cap the streak at %d, below one (%d)." % [owner, dust_streak_cap_bp, BP])
	return found
