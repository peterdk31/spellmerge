extends "res://bench/bots/novice_builder.gd"
## A beginner who reads the numbers as it picks (tests/bots/README.md, "The beginner"): of a chest it takes the card that
## makes its attack show the most damage a second in the best place for it, and the rarer where none shows more. It lays
## its cards as the beginner does, anywhere that is fine. Between `novice_builder.gd` and `search_builder.gd`.

## A card is better by the numbers from this many times the damage shown now on.
const BETTER: float = 1.05
## Worth more than any card by its rarity alone.
const ABOVE_RARITY: float = float(LootTier.FABLED) + 1.0


func card_looks(inventory: Inventory, view: Dictionary) -> float:
	var attack: int = attacker(inventory)
	if attack != Inventory.NO_STAFF:
		var gain: float = most_with(inventory, attack, ItemStack.card(view["id"], 1, int(view.get("level", CardLevels.FIRST)))) / maxf(shown_of(inventory, attack), 0.1)
		if gain >= BETTER:
			return ABOVE_RARITY + gain
	return super.card_looks(inventory, view)


## The most damage a second staff `number` shows with one `card` more, in any place of it; in another card's place where it
## is full.
static func most_with(inventory: Inventory, number: int, card: ItemStack) -> float:
	var cards: Array[StringName] = inventory.cards_of(number)
	var levels: PackedInt32Array = inventory.levels_of(number)
	var full: bool = card_count(cards) >= inventory.staff(number).slots()
	var wasted: int = _all_wasted(inventory, number)
	var most: float = -1.0
	for at in cards.size() if full else card_count(cards) + 1:
		var row: Dictionary = swapped(cards, levels, at, card) if full else inserted(cards, levels, at, card)
		most = maxf(most, judge(view_of(inventory, number, row["cards"], row["levels"]), inventory.staff(number).numbers(), wasted))
	return most
