class_name RelicBase
extends ItemContent
## A relic (connected biomes CB10, decision 26; the run loop's relics, docs/milestones/run-loop.md,
## "Relics"): a passive a player holds in their relics bag (`ItemKinds.RELIC`), found by the registry
## under `relics` (content/relics). **What it does is mostly to cards**, all of it data:
##
## - `grafts` (`CardGraft`, RL7a): cards it adds to every cast that matches, as if they stood in the
##   staff, free of mana, compiled by the ordinary rules (wasted where the card is);
## - `card_changes` (`CardChange`, RL7a): numbers changed on the cards it names, after a card's own
##   numbers and its level;
## - `stat_changes`: its changes to the run's numbers, which `RunStats` applies for the player holding
##   it, after the run's rule changes (kept for the few relics that bend the run, not the spells).
##
## The holder's grafts and changes reach the compiler through Spells (`Spells.sense_relics`: the
## holder's Caster hands them over on every change of the relics bag), so a relic taken changes its
## holder's spells at once, and compiling stays pure.
##
## An item's content (`ItemContent`: id, name, description, icon). **An active relic** (the owner,
## 2026-11-20) is one with an `active_use` (`use_of`): usable, so it binds to a d-pad arm and is used
## from there or the inventory. Its use is kept (`ItemUse.consumed`, false by default; the checker
## refuses a relic use that is consumed, `problems`): the relic stays in the bag with its stat
## changes, and recharges for its use's `cooldown` (above 0: `ItemUse.problems`). The recharge is
## the relic's own (`ItemStack.recharge_left`): dropped, it keeps recharging on the ground, and
## whoever takes it takes it mid-recharge; a use pressed while it recharges is refused.

## The cards it adds to its holder's casts (`CardGraft`), applied in this order.
@export var grafts: Array[CardGraft] = []
## The numbers it changes on its holder's cards (`CardChange`), applied in this order.
@export var card_changes: Array[CardChange] = []
## Its changes to the holder's run stats, applied in this order.
@export var stat_changes: Array[StatChange] = []
## Its rarity tier (`LootTier`: a relic is rare, very rare or fabled; docs/milestones/run-loop.md,
## "Rarity tiers"), what its look on the ground and in a chest shows.
@export_range(2, 4) var tier: int = 2
## What a use of it does (null: none, a passive relic): an active relic's. Kept (an `ItemUse` is
## not consumed unless it says so, and a relic's never is), with a `cooldown` above 0.
@export var active_use: ItemUse = null


## Its use: `active_use`.
func use_of() -> ItemUse:
	return active_use


## What is wrong with it, one line each: no id, an empty change, each change's own, its use's (a
## consumed one too: a use would take the relic, its stat changes with it). (No icon or description
## is asked for yet: the relics themselves come with M3.)
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var name: String = "The relic '%s'" % id
	if id == &"":
		found.append("A relic has no id.")
	for change: StatChange in stat_changes:
		if change == null:
			found.append("%s: an empty stat change." % name)
		else:
			found.append_array(change.problems(name))
	for graft: CardGraft in grafts:
		if graft == null:
			found.append("%s: an empty graft." % name)
	for change: CardChange in card_changes:
		if change == null:
			found.append("%s: an empty card change." % name)
		else:
			found.append_array(change.problems(name))
	if tier < 2 or tier > 4:
		found.append("%s has tier %d; a relic is rare (2), very rare (3) or fabled (4)." % [name, tier])
	found.append_array(use_problems())
	if active_use != null and active_use.consumed:
		found.append("%s (%s) has a consumed use, so a use would take the relic and its stat changes: a relic's use is kept, so set its consumed to false (and give it a cooldown above 0)." % [name, resource_path])
	return found


## True when it changes its holder's spells (a graft or a card change): what Spells is handed of it.
func shapes_spells() -> bool:
	return not grafts.is_empty() or not card_changes.is_empty()


## What is wrong with its grafts against the spell cards there are (`known`: a card id to its kind,
## `SpellComponent.kind`), one line each (`CardGraft.problems`; `Registry.validate_items`).
func graft_problems(known: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	for graft: CardGraft in grafts:
		if graft != null:
			found.append_array(graft.problems("The relic '%s'" % id, known))
	return found
