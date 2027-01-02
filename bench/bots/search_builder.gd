extends "res://bench/bots/novice_builder.gd"
## How somebody who builds well puts what they found on their staffs: the beginner's finds, laid as well as the builder's own
## numbers let them be (bench/bots/novice.gd, tests/bots/README.md, "The beginner"). What it gets out of the same finds says
## whether the finds or the placing hold a beginner back.
##
## It starts from the cards its attack holds, on every staff they fit on, and makes the one change that adds the most damage a
## second shown (`judge`) until none adds any: a card of the bag put in, one in another's place on a full staff, two that
## change places. Nothing but that number: what a card does that it doesn't show, this player doesn't see either.

## A row or a staff must show this many times more than what it holds to be worth the change.
const WORTH_IT: float = 1.02
## What a card that raises its damage by half is worth beside a chest's other things (`NoviceScript.worth_of`).
const GAIN: float = 2.0


func next(inventory: Inventory) -> Dictionary:
	if inventory == null or inventory.actor == null or inventory.actor.spells == null:
		return {}
	var attack: int = attacker(inventory)
	if attack == Inventory.NO_STAFF:
		return super.next(inventory)
	var on_it: Array[ItemStack] = _cards_on(inventory, attack)
	var in_bag: Array[ItemStack] = _cards_in_bag(inventory)
	var best: Dictionary = best_row(inventory, attack, on_it, in_bag)
	var staff: int = attack
	for number: int in inventory.numbers():
		if number == attack or card_count(inventory.cards_of(number)) > 0 or inventory.staff(number).slots() < on_it.size():
			continue
		var row: Dictionary = best_row(inventory, number, on_it, in_bag)
		if float(row["shows"]) > float(best["shows"]) * WORTH_IT:
			best = row
			staff = number
	if staff != attack:
		# Its cards move over with it; laying them anew is the next change.
		return {"do": &"equip", "staff": staff, "hand": inventory.hand_of(attack)}
	if float(best["shows"]) > shown_of(inventory, attack) * WORTH_IT:
		return {"do": &"cards", "staff": attack, "cards": best["cards"], "levels": best["levels"], "card": &""}
	return _a_sigil(inventory, attack)


## By how much its copies raise the damage its attack can be made to show: GAIN for half as much again, and a card that adds
## nothing below any other thing it could take.
func card_looks(inventory: Inventory, view: Dictionary) -> float:
	var attack: int = attacker(inventory)
	if attack == Inventory.NO_STAFF:
		return super.card_looks(inventory, view)
	var in_bag: Array[ItemStack] = _cards_in_bag(inventory)
	var without: float = float(best_row(inventory, attack, _cards_on(inventory, attack), in_bag)["shows"])
	for copy in int(view.get("count", 1)):
		in_bag.append(ItemStack.card(view["id"], 1, int(view.get("level", CardLevels.FIRST))))
	var gain: float = float(best_row(inventory, attack, _cards_on(inventory, attack), in_bag)["shows"]) / maxf(without, 0.1) - 1.0
	return gain * 2.0 * GAIN if gain > 0.0 else -GAIN


## The row that shows the most damage a second on staff `number`, made from `on_it` and the spare cards `in_bag`:
## {"cards", "levels", "shows"}.
static func best_row(inventory: Inventory, number: int, on_it: Array[ItemStack], in_bag: Array[ItemStack]) -> Dictionary:
	var numbers: StaffNumbers = inventory.staff(number).numbers()
	var row: Array[ItemStack] = on_it
	var left: Array[ItemStack] = in_bag
	var shows: float = _shown(inventory, number, row, numbers)
	while true:
		var found: Dictionary = {}
		var most: float = shows * 1.0001
		for tried: Dictionary in _changes(row, left, numbers.slots):
			var shown: float = _shown(inventory, number, tried["row"], numbers)
			if shown > most:
				most = shown
				found = tried
		if found.is_empty():
			break
		shows = most
		row = found["row"]
		left = found["left"]
	var cards: Array[StringName] = []
	var levels := PackedInt32Array()
	for card: ItemStack in row:
		cards.append(card.id)
		levels.append(card.level)
	return {"cards": cards, "levels": levels, "shows": shows}


## Every row one change away from `row`: a card of `left` put in anywhere, or in another's place on a full staff, or two that
## change places: {"row", "left"}. A card of one kind and level is tried once.
static func _changes(row: Array[ItemStack], left: Array[ItemStack], slots: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tried: Dictionary[Array, bool] = {}
	for from in left.size():
		var key: Array = [left[from].id, left[from].level]
		if tried.has(key):
			continue
		tried[key] = true
		var rest: Array[ItemStack] = left.duplicate()
		rest.remove_at(from)
		if row.size() < slots:
			for at in row.size() + 1:
				var longer: Array[ItemStack] = row.duplicate()
				longer.insert(at, left[from])
				out.append({"row": longer, "left": rest})
			continue
		for at in row.size():
			var other: Array[ItemStack] = row.duplicate()
			other[at] = left[from]
			out.append({"row": other, "left": rest + ([row[at]] as Array[ItemStack])})
	for at in row.size():
		for other in range(at + 1, row.size()):
			var turned: Array[ItemStack] = row.duplicate()
			turned[at] = row[other]
			turned[other] = row[at]
			out.append({"row": turned, "left": left})
	return out


static func _shown(inventory: Inventory, number: int, row: Array[ItemStack], numbers: StaffNumbers) -> float:
	var cards: Array[StringName] = []
	var levels := PackedInt32Array()
	for card: ItemStack in row:
		cards.append(card.id)
		levels.append(card.level)
	return judge(view_of(inventory, number, cards, levels), numbers) if not cards.is_empty() else 0.0


## The cards on staff `number`, one entry a copy.
static func _cards_on(inventory: Inventory, number: int) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	var cards: Array[StringName] = inventory.cards_of(number)
	var levels: PackedInt32Array = inventory.levels_of(number)
	for slot in cards.size():
		if cards[slot] != &"":
			out.append(ItemStack.card(cards[slot], 1, CardLevels.level_at(levels, slot)))
	return out


## The cards in the bag, one entry a copy.
static func _cards_in_bag(inventory: Inventory) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for stack: ItemStack in _bagged(inventory):
		for copy in stack.count:
			out.append(ItemStack.card(stack.id, 1, stack.level))
	return out
