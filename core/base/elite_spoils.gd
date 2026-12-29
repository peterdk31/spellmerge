class_name EliteSpoils
extends Resource
## What a dying elite gives beside what it carries (the owner, 2026-12-29: "Elite rooms drops waaay to many
## staffs and therefore cards", "just lower the drop chance alot for elites", then "One good card and more
## coins"): now and then ONE of the staffs it fought with, whole, else one card of them and a pile of coins.
## In a room of many elites the first few to fall give it, the rest only what they carry (`most_a_room`).
## Numbers a designer tunes, in one file (`gameplay/rewards/elite_spoils.tres`), which Rewards loads by its
## path (gameplay/rewards/elite_drops.gd says how they are used).

## The chance that it leaves one of its staffs, whole with its cards, in place of the card and the coins.
@export_range(0.0, 1.0, 0.01) var staff_chance: float = 0.12
## The coins of its pile (each one is a coin for every player), on top of the few it carries.
@export_range(0, 60) var coins: int = 6
## The most elites of one room that give anything of this: the first to fall.
@export_range(1, 40) var most_a_room: int = 3
## How much each card of its staffs weighs in the draw, by the card's rarity (`LootTier`, common to fabled).
@export var card_weights: PackedFloat32Array = PackedFloat32Array([1.0, 3.0, 6.0, 10.0, 10.0])


## Whether the roll `die` (0 to 1) leaves one of its staffs.
func leaves_staff(die: float) -> bool:
	return die < staff_chance


## The coins of its pile, times the party's `scale` (the run stat `coin_drop_scale`).
func pile(scale: float) -> int:
	return maxi(roundi(float(coins) * scale), 0)


## How much a card of `tier` weighs in the draw.
func weight_of(tier: int) -> float:
	return card_weights[clampi(tier, 0, card_weights.size() - 1)] if not card_weights.is_empty() else 1.0


## What is wrong with the numbers, as lines for the content checks (empty when nothing is).
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if not (staff_chance >= 0.0 and staff_chance <= 1.0):
		out.append("staff_chance %s; 0 to 1" % staff_chance)
	if coins < 0:
		out.append("coins %d; 0 or more" % coins)
	if most_a_room < 1:
		out.append("most_a_room %d; 1 or more" % most_a_room)
	if card_weights.size() != LootTier.FABLED + 1:
		out.append("%d card weights; one for each rarity, common to fabled" % card_weights.size())
	for weight in card_weights:
		if not (weight > 0.0) or not is_finite(weight):
			out.append("a card weight of %s; above 0" % weight)
	return out
