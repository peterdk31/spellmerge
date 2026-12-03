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
## - `ward` (RL7b): an element its holder takes no damage of, from any source (Combat's wards: the
##   hit still lands, its status, push and stop as ever; only that element's share of its damage is 0).
##   Its holder's Inventory tells Combat its wards as bits (`ward_bits`, `relics_changed`).
## - `passes` (RL7c): what its holder's own spells pass through, `self` (the holder) or `team` (the other
##   seats' wizards): no damage, status, push or hit of theirs lands there, so it is no target of them at
##   all (unlike a ward, whose hit still lands). Told to the projectile manager by Spells with the rest
##   of the relics (`pass_bits`, `Spells.sense_relics`); two copies pass as one.
##
## An item's content (`ItemContent`: id, name, description, icon). **An active relic** (the owner,
## 2026-11-20) is one with an `active_use` (`use_of`): usable, so it binds to a d-pad arm and is used
## from there or the inventory. Its use is kept (`ItemUse.consumed`, false by default; the checker
## refuses a relic use that is consumed, `problems`): the relic stays in the bag with its stat
## changes, and recharges for its use's `cooldown` (above 0: `ItemUse.problems`). The recharge is
## the relic's own (`ItemStack.recharge_left`): dropped, it keeps recharging on the ground, and
## whoever takes it takes it mid-recharge; a use pressed while it recharges is refused.

## The elements a ward may be of (the owner's answer Q: fire, frost and lightning), each a bit of a
## holder's wards (`bit_of`) by its place here.
const WARD_ELEMENTS: Array[StringName] = [&"fire", &"frost", &"lightning"]

## What a relic's holder's spells may pass through (`passes`, RL7c): its holder, its teammates.
const PASSES: Array[StringName] = [&"self", &"team"]
## The bits of `pass_bits`, by PASSES' place.
const PASS_SELF: int = 1
const PASS_TEAM: int = 2
## Every ward the corner panel shows, a slot each (`sign_bits_of`): the elements, then the passes.
const SIGNS: Array[StringName] = [&"fire", &"frost", &"lightning", &"self", &"team"]

## The element its holder takes no damage of (one of WARD_ELEMENTS; `&""`: no ward).
@export var ward: StringName = &""
## What its holder's own spells pass through (one of PASSES; `&""`: nothing).
@export var passes: StringName = &""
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
	if ward != &"" and not WARD_ELEMENTS.has(ward):
		found.append("%s wards '%s'; a ward is of fire, frost or lightning (RelicBase.WARD_ELEMENTS)." % [name, ward])
	if passes != &"" and not PASSES.has(passes):
		found.append("%s passes '%s'; a relic's spells pass through 'self' or 'team' (RelicBase.PASSES)." % [name, passes])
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


## The ward bit of the element `element` (WARD_ELEMENTS' place); 0 for one no ward is of.
static func bit_of(element: StringName) -> int:
	var at: int = WARD_ELEMENTS.find(element)
	return 1 << at if at >= 0 else 0


## The ward bits of `relics` together (each one's `ward`, `bit_of`): what Combat is told.
static func ward_bits(relics: Array[RelicBase]) -> int:
	var bits: int = 0
	for relic: RelicBase in relics:
		if relic != null:
			bits |= bit_of(relic.ward)
	return bits


## The element of the ward bit `bit` (one bit), `&""` for none.
static func element_of_bit(bit: int) -> StringName:
	for at in WARD_ELEMENTS.size():
		if bit == 1 << at:
			return WARD_ELEMENTS[at]
	return &""


## The pass bit of `through` (one of PASSES: PASS_SELF, PASS_TEAM), 0 for none.
static func pass_bit_of(through: StringName) -> int:
	var at: int = PASSES.find(through)
	return 1 << at if at >= 0 else 0


## What the spells of the holder of `relics` pass through, together (each one's `passes`): what the
## projectile manager is told (`Spells.sense_relics`). Two copies pass as one.
static func pass_bits(relics: Array[RelicBase]) -> int:
	var bits: int = 0
	for relic: RelicBase in relics:
		if relic != null:
			bits |= pass_bit_of(relic.passes)
	return bits


## The corner panel's slots (SIGNS) of `relic`: its ward's element, then its pass.
static func sign_bits_of(relic: RelicBase) -> int:
	if relic == null:
		return 0
	return bit_of(relic.ward) | (pass_bit_of(relic.passes) << WARD_ELEMENTS.size())
