class_name EliteDrops
extends RefCounted
## What of a dying elite's things is its own and what a player put on it (docs/milestones/run-loop.md, RL5b;
## the owner, 2026-12-29: an elite's staffs fall rarely, `EliteSpoils`). A foe may be possessed, its staffs
## filled, emptied or changed for others (gameplay/actor/README.md, "Possession"), and what a player put there
## always falls back:
##
## - **Its staffs** are those it came with (`Actor.elite_staffs`, known by their numbers, and its data's own):
##   any other it holds it took (`taken`).
## - **Its cards and sigils** are as many as the staffs it holds came with: of what it holds, on them and
##   in its bags, the copies past those are a player's (`added`).
##
## Static only; it reads a body and changes nothing.


## Each staff `body` holds of those it came with: its number to the stack as it came (`Actor.elite_staffs`).
static func own(body: Actor) -> Dictionary[int, ItemStack]:
	var out: Dictionary[int, ItemStack] = {}
	var came: Array[ItemStack] = body.elite_staffs.duplicate()
	for number in body.inventory.rolled_staffs():
		var held: StaffNumbers = body.inventory.staff(number).rolled
		for stack: ItemStack in came:
			if stack.rolled != null and stack.rolled.same_as(held):
				out[number] = stack
				came.erase(stack)
				break
	return out


## The numbers of the staffs `body` holds that it did not come with.
static func taken(body: Actor) -> PackedInt32Array:
	var mine: Dictionary[int, ItemStack] = own(body)
	var given: Array[StringName] = []
	for entry: StaffCards in _entries(body):
		given.append(entry.staff.id)
	var out := PackedInt32Array()
	for number in body.inventory.numbers():
		var stack: ItemStack = body.inventory.staff(number)
		if not mine.has(number) and (stack.rolled != null or not given.has(stack.staff.id)):
			out.append(number)
	return out


## The cards and sigils a player put on `body`, a stack for each (a card's by its level): what it holds past
## what the staffs it holds came with. `falling`: the number of the one of those about to be dropped (asked while
## it still holds it): what is on that one past what it came with falls with it, so it is not told here.
static func added(body: Actor, falling: int = Inventory.NO_STAFF) -> Array[ItemStack]:
	# By [kind, id, level], in the order met: a Dictionary keeps it, so what falls is the same on every machine.
	var held: Dictionary[Array, int] = {}
	for number in body.inventory.numbers():
		_count(held, body.inventory.cards_of(number), body.inventory.levels_of(number), body.inventory.sigils_of(number), 1)
	for kind: StringName in [ItemKinds.CARD, ItemKinds.SIGIL]:
		for stack: ItemStack in body.inventory.stacks_in(ItemKinds.bag_of(kind)):
			_add(held, kind, stack.id, stack.level, stack.count)
	var mine: Dictionary[int, ItemStack] = own(body)
	for number: int in mine:
		_count(held, mine[number].cards, mine[number].levels, mine[number].sigils, -1)
	_add(held, ItemKinds.CARD, body.elite_card, CardLevels.FIRST, -1)
	for entry: StaffCards in _entries(body):
		var sigils: Array[StringName] = []
		for sigil: SigilBase in entry.sigils:
			sigils.append(sigil.id if sigil != null else &"")
		_count(held, entry.cards, entry.levels, sigils, -1)
	var with_it: Dictionary[Array, int] = {}
	if mine.has(falling):
		_count(with_it, body.inventory.cards_of(falling), body.inventory.levels_of(falling), body.inventory.sigils_of(falling), 1)
		_count(with_it, mine[falling].cards, mine[falling].levels, mine[falling].sigils, -1)
	for key: Array in with_it:
		held[key] = int(held.get(key, 0)) - maxi(with_it[key], 0)
	var out: Array[ItemStack] = []
	for key: Array in held:
		if held[key] <= 0:
			continue
		if key[0] == ItemKinds.CARD:
			out.append(ItemStack.card(key[1], held[key], key[2]))
		else:
			out.append(ItemStack.of(key[0], key[1], held[key]))
	return out


## The cards `body` fought with: of the staffs it came with and still holds, those still there.
static func fought_with(body: Actor) -> Array[StringName]:
	var out: Array[StringName] = []
	var mine: Dictionary[int, ItemStack] = own(body)
	for number: int in mine:
		var left: Array[StringName] = body.inventory.cards_of(number)
		for card: StringName in mine[number].cards:
			if card != &"" and left.has(card):
				left.erase(card)
				out.append(card)
	return out


## One of `cards` drawn by `die` (0 to 1), each by its rarity's weight (`EliteSpoils.weight_of`; `tier_of`
## gives a card's `LootTier`); empty for no cards.
static func drawn(cards: Array[StringName], spoils: EliteSpoils, tier_of: Callable, die: float) -> StringName:
	var weights := PackedFloat64Array()
	var whole: float = 0.0
	for card: StringName in cards:
		weights.append(spoils.weight_of(int(tier_of.call(card))))
		whole += weights[-1]
	var left: float = die * whole
	for at in cards.size():
		left -= weights[at]
		if left < 0.0:
			return cards[at]
	return cards.back() if not cards.is_empty() else &""


## The staffs `body`'s data gives it, in every phase.
static func _entries(body: Actor) -> Array[StaffCards]:
	var out: Array[StaffCards] = []
	out.append_array(body.own_staffs())
	if body.data != null:
		for phase: EnemyPhase in body.data.phases:
			if phase != null:
				out.append_array(phase.staffs)
	return out.filter(func(entry: StaffCards) -> bool: return entry != null and entry.staff != null)


static func _count(into: Dictionary[Array, int], cards: Array[StringName], levels: PackedInt32Array, sigils: Array[StringName], sign_of: int) -> void:
	for slot in cards.size():
		_add(into, ItemKinds.CARD, cards[slot], CardLevels.level_at(levels, slot), sign_of)
	for sigil: StringName in sigils:
		_add(into, ItemKinds.SIGIL, sigil, 0, sign_of)


static func _add(into: Dictionary[Array, int], kind: StringName, id: StringName, level: int, count: int) -> void:
	if id == &"":
		return
	var key: Array = [kind, id, level if kind == ItemKinds.CARD else 0]
	into[key] = int(into.get(key, 0)) + count
