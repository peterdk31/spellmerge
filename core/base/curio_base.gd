class_name CurioBase
extends ItemContent
## A curio (open-world OW13, docs/milestones/open-world.md, "D. Pocket worlds"): a usable item kept in
## the potions bag beside the potions (`ItemKinds.CURIO`, its row's `ids`) whose use is not a drink:
## the rift shard (content/items/rift_shard/) opens a pocket world's portal where it is used. One
## folder each under `content/items/`, found by the registry under `items` (the premade staffs'
## folder; `ItemKinds.kind_of` tells them apart by class). Read-only content.
##
## **Its own tier** (the run loop's `LootTier`, RL1): a curio takes its content's tier (`tier`), as a
## sigil and a relic do; the rift shard is fabled.
##
##     var shard := registry.get_resource(&"items", &"rift_shard") as CurioBase
##     shard.use_of().opens_pocket   # true

## Its rarity tier (`LootTier`: 0 common to 4 fabled).
@export_range(0, 4) var tier: int = LootTier.COMMON
## What a use does (an `ItemUse`; consumed or kept, with its cooldown). Null: none (not usable).
@export var use: ItemUse = null


## Its use (`ItemContent.use_of`).
func use_of() -> ItemUse:
	return use


## What is wrong with it, one line each: its item's (`ItemContent.problems`: its id, icon, words and
## use), and a tier past the tiers.
func problems() -> PackedStringArray:
	var found: PackedStringArray = super.problems()
	if tier < LootTier.COMMON or tier > LootTier.FABLED:
		found.append("The curio '%s' has tier %d: make it 0 (common) to 4 (fabled)." % [id, tier])
	return found
