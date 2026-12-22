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
##   Its holder's relics' summary carries them as bits (`RelicEffects.wards`, told in `relics_changed`).
## - `passes` (RL7c): what its holder's own spells pass through, `self` (the holder) or `team` (the other
##   seats' wizards): no damage, status, push or hit of theirs lands there, so it is no target of them at
##   all (unlike a ward, whose hit still lands). Its holder's relics' summary carries it
##   (`RelicEffects.passes`), which Combat hands the projectile manager; two copies pass as one.
##
## - `walks_void` (Void Step, the owner, 2026-12-09): its holder's body walks the void between a biome's
##   pieces (the dark between the rooms and off a slab's edge) as floor, and its spells fly over it
##   (`RelicEffects.walks_void`: the holder's Mover, `RoomGrid.walk_mask`; Combat, the projectile
##   manager's `set_void_caster`); nothing else crosses it.
##   Two copies walk as one.
## - `hovers` (the owner, 2026-12-22): its holder's body hovers for as long as it is worn, over props and
##   pits, never over the void (`RelicEffects.hovers`: the holder's Mover, `Mover.hover_worn`). Two copies
##   hover as one. A hover for a while is a use's (`HoverUse`); it is one hover either way.
##
## **Anyone wears a relic**: a wizard, or an enemy by its data (`EnemyBase.relics`), through the same
## Inventory, and it does the same for both. One that could do nothing for an enemy is refused in its
## data, by what the relic does (`foe_problems`), never by its name.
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
## The bits of a holder's passes (`RelicEffects.passes`), by PASSES' place.
const PASS_SELF: int = 1
const PASS_TEAM: int = 2
## Every ward the corner panel shows, a slot each (`RelicEffects.sign_bits`): the elements, then the passes.
const SIGNS: Array[StringName] = [&"fire", &"frost", &"lightning", &"self", &"team"]

## The element its holder takes no damage of (one of WARD_ELEMENTS; `&""`: no ward).
@export var ward: StringName = &""
## What its holder's own spells pass through (one of PASSES; `&""`: nothing).
@export var passes: StringName = &""
## Whether its holder's body walks the void (Void Step; see the class doc).
@export var walks_void: bool = false
## Whether its holder's body hovers while it is worn (see the class doc).
@export var hovers: bool = false
## The cards it adds to its holder's casts (`CardGraft`), applied in this order.
@export var grafts: Array[CardGraft] = []
## The numbers it changes on its holder's cards (`CardChange`), applied in this order.
@export var card_changes: Array[CardChange] = []
## Its changes to the holder's run stats, applied in this order.
@export var stat_changes: Array[StatChange] = []
## Its rarity tier (`LootTier`: a relic is rare, very rare or fabled; docs/milestones/run-loop.md,
## "Rarity tiers"), what its look on the ground and in a chest shows.
@export_range(2, 4) var tier: int = 2
## Whether it is won only from a foe that wears it (the owner, 2026-12-22: "only from the Last Mourner"):
## no reward table names it, it has no blueprint, and a foe lays it by its own chance
## (`EnemyBase.relic_drops`).
@export var foes_only: bool = false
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
	if foes_only and blueprint != null:
		found.append("%s is won only from a foe (foes_only), so a blueprint of it would unlock nothing." % name)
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


## Why an enemy cannot wear it (`EnemyBase.relics`), one line each, by what it does; empty when it can.
## `casts`: whether the enemy holds a staff.
func foe_problems(casts: bool) -> PackedStringArray:
	var found := PackedStringArray()
	if (shapes_spells() or passes != &"") and not casts:
		found.append("the relic '%s' changes its holder's spells, and it has no staff with a card: give it one." % id)
	if passes != &"":
		found.append("the relic '%s' passes its holder's spells through the players' wizards (passes), which only a player's own spells do." % id)
	if walks_void:
		found.append("the relic '%s' walks the void (walks_void), and an enemy finds no way over it." % id)
	if not stat_changes.is_empty():
		found.append("the relic '%s' changes a player's run numbers (stat_changes), and an enemy has none." % id)
	if active_use != null and active_use.opens_pocket:
		found.append("the relic '%s' opens a pocket (opens_pocket), which only a player may enter." % id)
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
