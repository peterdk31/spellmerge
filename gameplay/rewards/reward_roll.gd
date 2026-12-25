class_name RewardRoll
extends RefCounted
## How a reward's choices are rolled (connected biomes CB10, decisions 16 and 17): from a reward
## table (`RewardTable`), as many as the player's `reward_choices`, each a line picked by weight and,
## for a line of any card, a card picked evenly from those it allows; never one the offer already
## has (a few tries each, then it offers fewer). Its chance is the run's (`sim.chance`, purpose
## `PURPOSE`, keyed by the seat, its counter the seat's roll count times `TRIES_A_ROLL` plus the
## try), so every machine rolls the same, and one seat's roll never shifts another's. One small
## policy, apart from the area that keeps the offers, so it changes alone. It keeps nothing.
##
## **A chest's cards** (docs/milestones/run-loop.md, RL3b): a roll given `ChestOdds` picks the card of
## a line of any card by its tier and the build lean (`ChestOdds.pick`, the tier under the odds' own
## purpose with the card's counter); a roll with none (a shop's shelf) picks evenly. **A first kind**
## (`first_kind`: a seat's first chest, its guaranteed sigil): the first choice is rolled among the
## lines of that item kind only (same purposes, keys and counters), any line once none of them gives.
## **A table with openers** (`RewardEntry.opens`: a coin chest's coins) rolls its first choice among those
## lines only, and a first kind asked for as well its second. **A narrowed line** (a kind of card or a theme,
## `RewardEntry.is_narrowed`) picks by the lean alone, no tier, and never a card the offer has.
## **A relic line** weighs by the odds' ward lean (`ChestOdds.weight_of`, run loop RL7b).

## The chance's purposes: which line, and which card of a line of any card.
const PURPOSE: StringName = &"reward"
const CARD_PURPOSE: StringName = &"reward_card"
## The tries a choice gets to find a reward the offer has not, and the most choices an offer has.
const TRIES: int = 8
const MOST: int = 8
## The counters one roll may use: every try of every choice.
const TRIES_A_ROLL: int = TRIES * MOST


## Fill `offer` with up to `count` choices from `table` for seat `seat`'s roll number `roll`,
## `cards` being the cards a line of any card may give (`RewardCards`). `purpose` and
## `card_purpose`: the chance's (a shop's shelf rolls under its own, keyed by its room in place of a
## seat; connected biomes CB11). Each choice's line is in `lines`, when given, by the same index (a
## shelf's prices). `odds`: a chest's (null: cards evenly). `first_kind`: the item kind the first
## choice is rolled among first (empty: none).
static func fill(offer: RewardOffer, table: RewardTable, count: int, sim: Sim, seat: int, roll: int, cards: RewardCards, purpose: StringName = PURPOSE, card_purpose: StringName = CARD_PURPOSE, lines: Array[RewardEntry] = [], odds: ChestOdds = null, first_kind: StringName = &"") -> void:
	if table == null or sim == null:
		return
	if cards == null:
		cards = RewardCards.new()
	var allowed := PackedInt32Array()
	var weights := PackedFloat64Array()
	var opens: bool = table.has_openers()
	var first_choice: int = 1 if opens else 0
	for choice in mini(count, MOST):
		var base: int = roll * TRIES_A_ROLL + choice * TRIES
		if choice == 0 and opens and _choose(offer, table, sim, seat, base, cards, purpose, card_purpose, allowed, weights, lines, odds, &"", true):
			continue
		if choice == first_choice and first_kind != &"" and _choose(offer, table, sim, seat, base, cards, purpose, card_purpose, allowed, weights, lines, odds, first_kind):
			continue
		_choose(offer, table, sim, seat, base, cards, purpose, card_purpose, allowed, weights, lines, odds)


## One choice: up to TRIES lines rolled among the table's (counters from `base`), the first giving
## what the offer has not added. False when none does. `only`: the item kind a line must be of to
## weigh anything (empty: any); `opening`: only a line that opens the offer does (`RewardEntry.opens`).
static func _choose(offer: RewardOffer, table: RewardTable, sim: Sim, seat: int, base: int, cards: RewardCards, line_purpose: StringName, pick_purpose: StringName, allowed: PackedInt32Array, weights: PackedFloat64Array, lines: Array[RewardEntry], odds: ChestOdds, only: StringName = &"", opening: bool = false) -> bool:
	var total: float = 0.0
	weights.resize(table.entries.size())
	for at in table.entries.size():
		var entry: RewardEntry = table.entries[at]
		var weight: float = 0.0
		if entry != null and entry.weight > 0.0 and (only == &"" or entry.kind == only) and (entry.opens or not opening):
			weight = odds.weight_of(entry) if odds != null else entry.weight
		weights[at] = weight
		total += weight
	if total <= 0.0:
		return false
	for attempt in TRIES:
		var counter: int = base + attempt
		var entry: RewardEntry = _line(table, weights, total, sim.chance(line_purpose, seat, counter))
		if entry == null:
			continue
		var id: StringName = entry.id
		if entry.kind == ItemKinds.CARD:
			if id == &"":
				allowed.clear()
				var narrowed: bool = entry.is_narrowed()
				for at in cards.size():
					if cards.line_gives(entry, at) and not (narrowed and offer.holds(ItemKinds.CARD, cards.ids[at])):
						allowed.append(at)
				if allowed.is_empty():
					continue
				if odds == null:
					id = cards.ids[allowed[sim.chance_int(pick_purpose, seat, counter, allowed.size())]]
				elif narrowed:
					id = cards.ids[odds.pick_by_lean(allowed, sim.chance(pick_purpose, seat, counter))]
				else:
					id = cards.ids[odds.pick(allowed, sim.chance(odds.tier_purpose, seat, counter), sim.chance(pick_purpose, seat, counter))]
		if not offer.offers(entry.kind, id, entry.count):
			offer.add(entry.kind, id, entry.count)
			if entry.kind == ItemKinds.CARD and entry.level > CardLevels.FIRST:
				# A card of a higher level (run loop RL6a) is given as its stack, its level on it.
				offer.set_stack(offer.size() - 1, ItemStack.card(id, entry.count, entry.level))
			lines.append(entry)
			return true
	return false


## The line of `table` a roll of `at` (0 to 1) lands on, by `weights` (by the same index; `total`
## their sum).
static func _line(table: RewardTable, weights: PackedFloat64Array, total: float, at: float) -> RewardEntry:
	var point: float = at * total
	var last: RewardEntry = null
	for index in table.entries.size():
		var weight: float = weights[index]
		if weight <= 0.0:
			continue
		last = table.entries[index]
		if point < weight:
			return last
		point -= weight
	return last
