extends RefCounted
## How a beginner puts what they found on their staffs (bench/bots/novice.gd, tests/bots/README.md, "The beginner"). Bot
## code, never the game's. It knows no good build: it tries a card where there is room and keeps it where the builder's own
## view (`Spells.staff_view`) finds nothing wrong: no card greyed out, every cast and a whole round paid from the staff's
## pool, and the damage it shows not clearly lower. Of the places that are fine it takes any (`_shuffled`), which is what
## makes it a mediocre build.
##
## `next` names one change at a time, as a person makes them, from what the wizard holds alone; the bot sends it as the HUD
## does. In this order:
## - **A clearly better staff** (`score`, CLEARLY_BETTER) takes the place of the one that attacks, the cards moving over
##   ("Equip + move cards"); one already in hand trades cards with it.
## - **A staff for an empty hand,** when the bag has an attack it can cast.
## - **A card** into an empty slot of a staff that attacks, or in place of one of its kind that shows less.
## - **A sigil** on the staff that attacks, unless its text says what the staff then can't do.

const CARRIER: StringName = &"carrier"
## A staff is clearly better from this many times the other's `score` on.
const CLEARLY_BETTER: float = 1.25
## A card put in an empty slot may cost this much of the damage a second shown; one put in another's place must show this
## many times more.
const WORTH_KEEPING: float = 0.8
const WORTH_SWAPPING: float = 1.15
## A staff with one of these words in its sigil's text casts no longer as its holder means it to.
const PUTS_OFF: PackedStringArray = ["can't", "do nothing"]

## A card or a staff that shows less damage a second than this is no attack: a dash that grazes, a shield.
const ATTACKS: float = 1.5

## What changes the pick among places that are all fine.
var dice: int = 0


## The next change to make to what `inventory` holds (empty: none):
## {"do": &"equip", "staff", "hand"}, {"do": &"hand", "staff", "hand"}, {"do": &"cards", "staff", "cards", "levels", "card"}
## or {"do": &"sigil", "staff", "id"}.
func next(inventory: Inventory) -> Dictionary:
	if inventory == null or inventory.actor == null or inventory.actor.spells == null:
		return {}
	var attack: int = attacker(inventory)
	for change: Dictionary in [_better_staff(inventory, attack), _second_staff(inventory), _a_card(inventory), _a_sigil(inventory, attack)]:
		if not change.is_empty():
			return change
	return {}


## How much better than the plainest the card of a chest's `view` looks: the rarer, the better.
func card_looks(_inventory: Inventory, view: Dictionary) -> float:
	return float(view.get("tier", 0))


## The staff in hand that shows the most damage a second (Inventory.NO_STAFF: none attacks).
static func attacker(inventory: Inventory) -> int:
	var best: int = Inventory.NO_STAFF
	var most: float = ATTACKS
	for number: int in inventory.hands():
		var shown: float = shown_of(inventory, number)
		if shown >= most:
			most = shown
			best = number
	return best


## How good a staff looks by its numbers: each times over as good as it is more. Nobody's true worth of it.
static func score(numbers: StaffNumbers) -> float:
	return score_of(numbers.slots, numbers.max_mana, numbers.mana_regen, numbers.cooldown, numbers.damage_mult)


static func score_of(slots: float, mana: float, regen: float, cooldown: float, damage: float) -> float:
	# The square root of what only keeps it casting: a beginner looks at damage and slots first.
	return slots * damage * sqrt(maxf(mana, 1.0) * maxf(regen, 1.0) / maxf(cooldown, 0.1))


## The damage a second staff `number` shows with the cards it holds (below 0: something is wrong with it).
static func shown_of(inventory: Inventory, number: int) -> float:
	if number == Inventory.NO_STAFF:
		return -1.0
	return judge(view_of(inventory, number, inventory.cards_of(number), inventory.levels_of(number)), inventory.staff(number).numbers(), _all_wasted(inventory, number))


## What the builder shows of staff `number` holding `cards` at `levels`.
static func view_of(inventory: Inventory, number: int, cards: Array[StringName], levels: PackedInt32Array) -> Dictionary:
	return inventory.actor.spells.staff_view(cards, inventory.staff(number).as_staff(), levels, inventory.relics())


## The damage a second the builder's `view` of a staff of `numbers` shows, its mana counted; -1 when more than `wasted` of
## its cards are greyed out, or its pool does not pay for a round of its casts.
static func judge(view: Dictionary, numbers: StaffNumbers, wasted: int = 0) -> float:
	if view.is_empty() or bool(view["empty"]) or (view["wasted"] as Dictionary).size() > wasted:
		return -1.0
	var damage: float = 0.0
	var mana: float = 0.0
	var seconds: float = numbers.cooldown
	for cast: Dictionary in view["casts"]:
		damage += float(cast["damage"])
		mana += float(cast["mana"])
		seconds += float(cast["wind_up"]) + float(cast["delay"])
	if mana > numbers.max_mana:
		return -1.0
	return damage / maxf(maxf(seconds, mana / maxf(numbers.mana_regen, 0.1)), 0.1)


static func _all_wasted(inventory: Inventory, number: int) -> int:
	return (view_of(inventory, number, inventory.cards_of(number), inventory.levels_of(number)).get("wasted", {}) as Dictionary).size()


func _better_staff(inventory: Inventory, attack: int) -> Dictionary:
	if attack == Inventory.NO_STAFF:
		return {}
	var held: int = card_count(inventory.cards_of(attack))
	var best: int = Inventory.NO_STAFF
	var most: float = score(inventory.staff(attack).numbers()) * CLEARLY_BETTER
	for number: int in inventory.numbers():
		var numbers: StaffNumbers = inventory.staff(number).numbers()
		if number != attack and numbers.slots >= held and score(numbers) >= most:
			most = score(numbers)
			best = number
	return {"do": &"equip", "staff": best, "hand": inventory.hand_of(attack)} if best != Inventory.NO_STAFF else {}


func _second_staff(inventory: Inventory) -> Dictionary:
	var hand: int = inventory.free_hand()
	if hand < 0:
		return {}
	var best: int = Inventory.NO_STAFF
	for number: int in inventory.numbers():
		if inventory.hand_of(number) == Inventory.NO_HAND and (best == Inventory.NO_STAFF or score(inventory.staff(number).numbers()) > score(inventory.staff(best).numbers())):
			best = number
	if best == Inventory.NO_STAFF:
		return {}
	for card: ItemStack in _bagged(inventory):
		if judge(view_of(inventory, best, [card.id] as Array[StringName], PackedInt32Array([card.level])), inventory.staff(best).numbers()) >= ATTACKS:
			return {"do": &"hand", "staff": best, "hand": hand}
	return {}


func _a_card(inventory: Inventory) -> Dictionary:
	# The staffs a card may go on: those that attack, the one that shows most first, then an empty one in hand.
	var staffs: Array[int] = []
	var shown: Dictionary[int, float] = {}
	for number: int in inventory.hands():
		if number == Inventory.NO_STAFF:
			continue
		shown[number] = 0.0 if card_count(inventory.cards_of(number)) == 0 else shown_of(inventory, number)
		if shown[number] >= ATTACKS or card_count(inventory.cards_of(number)) == 0:
			staffs.append(number)
	staffs.sort_custom(func(a: int, b: int) -> bool: return shown[a] > shown[b] if shown[a] != shown[b] else a < b)
	for card: ItemStack in _bagged(inventory):
		for number: int in staffs:
			var row: Dictionary = placed(inventory, number, card, shown[number])
			if not row.is_empty():
				return {"do": &"cards", "staff": number, "cards": row["cards"], "levels": row["levels"], "card": card.id}
	return {}


## Staff `number`'s cards and levels with `card` among them, where nothing is wrong with it, or empty.
func placed(inventory: Inventory, number: int, card: ItemStack, shown: float) -> Dictionary:
	var stack: ItemStack = inventory.staff(number)
	var cards: Array[StringName] = inventory.cards_of(number)
	var levels: PackedInt32Array = inventory.levels_of(number)
	var wasted: int = _all_wasted(inventory, number)
	var kind: StringName = inventory.actor.spells.component_kind(card.id)
	var swaps: bool = card_count(cards) >= stack.slots()
	if card_count(cards) == 0 and kind != CARRIER:
		return {}
	if kind == CARRIER and judge(view_of(inventory, number, [card.id] as Array[StringName], PackedInt32Array([card.level])), stack.numbers()) < ATTACKS:
		# One that hurts nobody (a dash, a shield) is no attack: it stays off the staffs that attack.
		return {}
	var least: float = shown * (WORTH_SWAPPING if swaps else WORTH_KEEPING)
	for at: int in _shuffled(cards.size() if swaps else card_count(cards) + 1, card.id):
		if swaps and (inventory.actor.spells.component_kind(cards[at]) != kind or cards[at] == card.id and CardLevels.level_at(levels, at) >= card.level):
			continue
		var row: Dictionary = swapped(cards, levels, at, card) if swaps else inserted(cards, levels, at, card)
		if judge(view_of(inventory, number, row["cards"], row["levels"]), stack.numbers(), wasted) >= maxf(least, 0.01):
			return row
	return {}


func _a_sigil(inventory: Inventory, attack: int) -> Dictionary:
	if attack == Inventory.NO_STAFF or inventory.sigils_of(attack).size() >= SigilBase.MOST_A_STAFF:
		return {}
	for stack: ItemStack in inventory.stacks_in(ItemKinds.bag_of(ItemKinds.SIGIL)):
		var said: String = String(ItemLooks.of(ItemKinds.SIGIL, stack.id, inventory.registry, inventory.actor.spells)["description"])
		if not inventory.sigils_of(attack).has(stack.id) and not Array(PUTS_OFF).any(func(words: String) -> bool: return said.contains(words)):
			return {"do": &"sigil", "staff": attack, "id": stack.id}
	return {}


static func _bagged(inventory: Inventory) -> Array[ItemStack]:
	return inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD))


static func card_count(cards: Array[StringName]) -> int:
	return cards.size() - cards.count(&"")


## The cards, closed up to the left, with `card` put in before the `at`-th of them.
static func inserted(cards: Array[StringName], levels: PackedInt32Array, at: int, card: ItemStack) -> Dictionary:
	var row: Array[StringName] = []
	var row_levels := PackedInt32Array()
	for slot in cards.size():
		if cards[slot] != &"":
			row.append(cards[slot])
			row_levels.append(CardLevels.level_at(levels, slot))
	row.insert(at, card.id)
	row_levels.insert(at, card.level)
	return {"cards": row, "levels": row_levels}


static func swapped(cards: Array[StringName], levels: PackedInt32Array, at: int, card: ItemStack) -> Dictionary:
	var row: Array[StringName] = cards.duplicate()
	var row_levels: PackedInt32Array = levels.duplicate()
	row_levels.resize(row.size())
	row[at] = card.id
	row_levels[at] = card.level
	return {"cards": row, "levels": row_levels}


## 0 to `count` - 1 in an order of its own for each card.
func _shuffled(count: int, card: StringName) -> Array[int]:
	var out: Array[int] = []
	out.assign(range(count))
	out.sort_custom(func(a: int, b: int) -> bool: return hash([dice, card, a]) < hash([dice, card, b]))
	return out
