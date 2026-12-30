class_name RewardOffer
extends RefCounted
## One player's reward not yet picked (connected biomes CB10): a row of the Rewards area
## (gameplay/rewards/rewards.gd). Its number (handed out once a run), whose it is, the room whose
## clear rolled it and whether the player's wizard was there (`here`), and its choices, one entry of
## each list a choice (an item: its kind, `ItemKinds.RULES`, its id and a count; a rolled staff its
## stack too, RL5b). State, walked and snapshotted member
## by member (core/sim/README.md); `new()` with no arguments makes a blank one.

const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"number", &"seat", &"room", &"here", &"lying", &"at", &"shrine", &"across", &"table", &"first_kind", &"kinds", &"ids", &"counts", &"stacks"]

## Its number (`reward_rolled`, `reward_pick_requested` name it).
var number: int = -1
## The seat it is for.
var seat: int = -1
## The room whose clear rolled it (`room_cleared`'s number).
var room: int = -1
## Whether the seat's wizard was in that room as it was cleared.
var here: bool = false
## Whether it lies as an item in that room (the owner's ask of 2026-11-19: a present player's reward
## is an item in the room's middle, opened with A at it), and where (world pixels). One that lies
## no more (the world went, or none was there) waits on the player's corner panel.
var lying: bool = false
var at: Vector2 = Vector2.ZERO
## Whether it lies at its room's rune shrine rather than as a chest (meta progression MP5c, the Rune
## Hollow; `RuneShrines`): its look is the shrine's, its last choice may be a pile of Runedust
## (`MetaRules.PILE_KIND`), and its world going leaves it waiting, never lost.
var shrine: bool = false
## True for a chest on an island whose bridge is not up (docs/milestones/across-the-void.md): it is opened
## only by a body that crossed to it, and is lost if the party leaves for good without.
var across: bool = false
## The reward table it was rolled from (content/rewards; a reward reroll rolls from it again).
var table: StringName = &""
## The item kind its first choice was rolled among first (a seat's first chest: `ItemKinds.SIGIL`,
## docs/milestones/run-loop.md, RL3b; empty: none), so a reward reroll keeps the guarantee.
var first_kind: StringName = &""
## Its choices: what each gives, the card's id (empty for coins) and how many.
var kinds: Array[StringName] = []
var ids: Array[StringName] = []
var counts: PackedInt32Array = PackedInt32Array()
## By the same index: a rolled staff's stack (docs/milestones/run-loop.md, RL5b: a line naming a roll
## tier, `StaffLines`), null for any other choice.
var stacks: Array[ItemStack] = []


## How many players there may be.
const SEATS: int = 4


## A stack for a saved run to read into (`RunKeep`).
func saved_blank(_member: StringName) -> Object:
	return ItemStack.new()


## What is wrong with the lists a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	if seat < 0 or seat >= SEATS:
		return "an offer to no player"
	return RunKeep.uneven(self, [[&"kinds", &"ids", &"counts", &"stacks"]])


## Its choices as this build has them (`KnownItems`), one that is gone left out. False when none is left.
func settle(registry: RegistryScript) -> bool:
	for at in range(kinds.size() - 1, -1, -1):
		if stacks[at] != null:
			if KnownItems.settle(stacks[at], registry):
				continue
		elif not ItemKinds.has(kinds[at]) or ids[at] == &"":
			# A pile of Runedust, coins: nothing to look up.
			continue
		else:
			ids[at] = KnownItems.id_of(kinds[at], ids[at], registry)
			if ids[at] != &"":
				continue
		kinds.remove_at(at)
		ids.remove_at(at)
		counts.remove_at(at)
		stacks.remove_at(at)
	return size() > 0


## How many choices it offers.
func size() -> int:
	return kinds.size()


## True when it already offers a choice of `kind` `id` `count`.
func offers(kind: StringName, id: StringName, count: int) -> bool:
	for choice in kinds.size():
		if kinds[choice] == kind and ids[choice] == id and counts[choice] == count:
			return true
	return false


## True when a choice is the item `id` of `kind`, however many of it.
func holds(kind: StringName, id: StringName) -> bool:
	for choice in kinds.size():
		if kinds[choice] == kind and ids[choice] == id:
			return true
	return false


## Its rarity tier: the best of its choices' (`LootTier`), so a chest holding a fabled thing looks
## and bursts open as one (docs/milestones/run-loop.md, "Rarity tiers"). Worked out from its choices,
## never kept.
func tier(registry: RegistryScript, spells: SpellsScript) -> int:
	var found: int = LootTier.COMMON
	for choice in kinds.size():
		if kinds[choice] == MetaRules.PILE_KIND:
			continue
		var stack: ItemStack = stack_of(choice)
		found = maxi(found, LootTier.of(stack, registry, spells) if stack != null else LootTier.of_item(kinds[choice], ids[choice], registry, spells))
	return found


## Its choice that is a pile of Runedust (`MetaRules.PILE_KIND`; -1: none).
func pile_choice() -> int:
	return kinds.find(MetaRules.PILE_KIND)


## Add a choice.
func add(kind: StringName, id: StringName, count: int) -> void:
	kinds.append(kind)
	ids.append(id)
	counts.append(count)
	stacks.append(null)


## Add a choice at index `at` (clamped to its choices: at the end past them).
func insert(at: int, kind: StringName, id: StringName, count: int) -> void:
	at = clampi(at, 0, kinds.size())
	kinds.insert(at, kind)
	ids.insert(at, id)
	counts.insert(at, count)
	stacks.insert(at, null)


## Choice `choice`'s stack: a rolled staff (RL5b) or a card of a higher level (RL6a, `RewardEntry.level`),
## or null for any other choice (given as its kind, id and count).
func stack_of(choice: int) -> ItemStack:
	return stacks[choice] if choice >= 0 and choice < stacks.size() else null


## Choice `choice` is the item of `stack` now, one of it.
func replace(choice: int, stack: ItemStack) -> void:
	kinds[choice] = stack.kind
	ids[choice] = stack.id
	counts[choice] = 1
	set_stack(choice, stack)


## Choice `choice` gives `stack` (a rolled staff, a card of a higher level).
func set_stack(choice: int, stack: ItemStack) -> void:
	while stacks.size() < kinds.size():
		stacks.append(null)
	if choice >= 0 and choice < stacks.size():
		stacks[choice] = stack
