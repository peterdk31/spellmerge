extends RefCounted
## What a save built at the blueprint table and every save has now (a card moved into the core set: its blueprint rule
## gone) is paid back, once, at the price of its tier, and is built no more. Static only, the save keeper's.

const RegistryScript := preload("res://core/registry/registry.gd")


## Pays back on `save` what it built of the unlocked content of `registry`. Returns the Runedust it got (0: nothing to pay).
static func settle(save: SaveFile, registry: RegistryScript) -> int:
	if save == null or registry == null:
		return 0
	var kept: SaveMeta = save.meta()
	if kept.ranks().is_empty():
		return 0
	var prices: MetaRules = BlueprintTable.rules_of(registry)
	var owed: Dictionary[StringName, int] = {}
	for kind: StringName in ContentPool.KINDS:
		for folder: StringName in ItemKinds.content_of(kind):
			for item: Resource in registry.get_all(folder):
				if not ItemKinds.is_content(kind, item) or item.get(&"blueprint") != null:
					continue
				var id := StringName(str(item.get(&"id")))
				if kept.rank_of(id) > 0:
					owed[id] = prices.blueprint_price(ContentPool.tier_of(item), 0)
	return save.pay_back(owed)
