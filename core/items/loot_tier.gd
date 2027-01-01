class_name LootTier
extends RefCounted
## An item's rarity tier (docs/milestones/run-loop.md, "Rarity tiers"; the owner's answer 9 and second
## answer A): common, uncommon, rare, very rare and, far rarer, fabled. Every item that can drop or lie
## in a chest has one; coins, keys, rerolls and potions are common. **The one place a tier is worked out:** a pure function of the item, so Items' and Rewards'
## views carry it as a plain int and Feel and the HUD draw what the simulation decided, never working
## it out again.
##
## - **a card:** its own `SpellComponent.rarity` when set, else from its complexity (`of_card`: 0-1
##   common, 2 uncommon, 3 rare, 4 and up very rare; fabled only by its own rarity); one tier up for
##   each level above 1 (card levels, RL6a), at most fabled. A card's fields are Spells' to read
##   (`Spells.component_tier`), so this script is handed numbers, never the card.
## - **a staff** (a stack's: `of`): rolled or premade, from how good its numbers are
##   (`StaffRoll.tier_of`: its value against `StaffRoll.TIER_AT`; the dev staff's builds fabled), one
##   tier up with a sigil on it.
## - **a sigil:** its own `SigilBase.tier`; **a relic:** its own `RelicBase.tier`; **a curio** (a
##   usable item such as the rift shard, open-world OW13): its own `CurioBase.tier`.
##
## Static only; it keeps nothing.
##
##     var tier: int = LootTier.of(stack, registry, spells)
##     LootTier.name_of(tier)   # "Very rare"

const SpellsScript := preload("res://core/spells/spells.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const COMMON: int = 0
const UNCOMMON: int = 1
const RARE: int = 2
const VERY_RARE: int = 3
const FABLED: int = 4
## The tiers by number, lowest first (`TIERS[tier]`).
const TIERS: Array[StringName] = [&"common", &"uncommon", &"rare", &"very_rare", &"fabled"]
## Each tier's name in words, as the HUD shows it.
const NAMES: PackedStringArray = ["Common", "Uncommon", "Rare", "Very rare", "Fabled"]
## Each tier's colours (shadow, base, light; three a tier) from the palette (docs/STYLE.md), never a
## player's: common Bone, uncommon Arc, rare Ice, very rare Void, fabled Spark. For the views only
## (Feel's looks, the HUD's hint); nothing in the game reads them.
const RAMPS: PackedColorArray = [
	Color("a39fb8"), Color("d4d0e0"), Color("f4f1ea"),
	Color("3f6b10"), Color("b4e82a"), Color("eeffa6"),
	Color("1f7080"), Color("4fd6dc"), Color("c4f6f2"),
	Color("4a1450"), Color("a0309a"), Color("e08ad8"),
	Color("b8801f"), Color("f2c230"), Color("fff3a6"),
]
## A card's `rarity` left unset: its tier comes from its complexity.
const UNSET: int = -1
## A card's tier by complexity (index: its complexity, clamped to the table), when its rarity is unset.
const BY_COMPLEXITY: PackedInt32Array = [COMMON, COMMON, UNCOMMON, RARE, VERY_RARE]


## The tier of `stack` (null: common).
static func of(stack: ItemStack, registry: RegistryScript, spells: SpellsScript) -> int:
	if stack == null:
		return COMMON
	if stack.kind == ItemKinds.STAFF and stack.staff != null:
		if stack.staff.deed != &"":
			# Found only on a save that did its deed: fabled, whatever its numbers trade.
			return FABLED
		if stack.staff.rarity >= 0:
			# A kind rare in itself (the Wellspring), a tier up with a sigil as any other.
			return stepped(clamp_tier(stack.staff.rarity), 0 if stack.sigils.is_empty() else 1)
		# Rolled or premade, by its numbers (`StaffRoll.tier_of`), a tier up with a sigil on it: the
		# premade dev-staff builds are fabled (the owner, 2026-12-03: "they should definitely not be
		# common drops").
		return StaffRoll.tier_of(stack.numbers(), not stack.sigils.is_empty())
	# A card's level steps it up (run loop RL6a: a merged common shows as uncommon).
	return of_item(stack.kind, stack.id, registry, spells, stack.level)


## The tier of the item `kind` `id` at card level `level` (1: a card as it drops; only a card has
## levels). A staff's tier needs its stack (its numbers, its sigils): ask `of`; here a staff is common.
static func of_item(kind: StringName, id: StringName, registry: RegistryScript, spells: SpellsScript, level: int = 1) -> int:
	if kind == ItemKinds.CARD:
		var base: int = spells.component_tier(id) if spells != null else COMMON
		return stepped(base, level - 1)
	var content: Resource = ItemKinds.content(kind, id, registry)
	if content is SigilBase:
		return clamp_tier((content as SigilBase).tier)
	if content is RelicBase:
		return clamp_tier((content as RelicBase).tier)
	if content is CurioBase:
		return clamp_tier((content as CurioBase).tier)
	return COMMON


## A card's tier from its own numbers: its `rarity` (UNSET: from its `complexity`), one up for each
## `level` above 1, at most fabled.
static func of_card(rarity: int, complexity: int, level: int = 1) -> int:
	var base: int = rarity
	if base == UNSET:
		base = BY_COMPLEXITY[clampi(complexity, 0, BY_COMPLEXITY.size() - 1)]
	return stepped(clamp_tier(base), level - 1)


## `tier` stepped up `steps` tiers (none for 0 or fewer), at most fabled.
static func stepped(tier: int, steps: int) -> int:
	return clamp_tier(tier + maxi(steps, 0))


## `tier` kept to a real tier (common to fabled).
static func clamp_tier(tier: int) -> int:
	return clampi(tier, COMMON, FABLED)


## The best of `tiers` (common for none).
static func best(tiers: PackedInt32Array) -> int:
	var found: int = COMMON
	for tier: int in tiers:
		found = maxi(found, clamp_tier(tier))
	return found


## `tier`'s base colour (RAMPS).
static func colour_of(tier: int) -> Color:
	return RAMPS[clamp_tier(tier) * 3 + 1]


## `tier`'s name in words ("Very rare").
static func name_of(tier: int) -> String:
	return NAMES[clamp_tier(tier)]
