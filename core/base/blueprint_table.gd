class_name BlueprintTable
extends PlaceRows
## The blueprint table's rows (docs/milestones/meta-progression.md, "Blueprints"; meta progression
## MP9): one file, `content/meta/blueprint_table.tres`, naming the place that lists the blueprints (the
## Wright's, `blueprint_table`) and the table's look. Its rows are made from the content, never listed:
## a `BlueprintRow` for every card, relic and sigil whose own `BlueprintRule` has no deed (so its
## blueprint drops), priced by `MetaRules.blueprint_price` (the content's rules, else the defaults)
## from its tier and its rule's own cost. A card locked by a new line in its own file is at the table
## with no edit here; deleting the card deletes its row.

## The registry's folder of the meta (its rules, `MetaRules`).
const META_FOLDER: StringName = &"meta"


func rows(registry: Object) -> Array[PlaceRow]:
	var made: Array[PlaceRow] = []
	if registry == null:
		return made
	var prices: MetaRules = rules_of(registry)
	for kind: StringName in ContentPool.KINDS:
		for folder: StringName in ItemKinds.content_of(kind):
			for item: Resource in registry.call(&"get_all", folder):
				if not ItemKinds.is_content(kind, item):
					continue
				var rule := item.get(&"blueprint") as BlueprintRule
				if rule == null or rule.deed != &"":
					continue
				made.append(BlueprintRow.of_item(item, kind, place, prices.blueprint_price(ContentPool.tier_of(item), rule.cost)))
	return made


## The meta rules of `registry` (its first `MetaRules` under `meta`), else the defaults.
static func rules_of(registry: Object) -> MetaRules:
	for found: Resource in registry.call(&"get_all", META_FOLDER):
		if found is MetaRules:
			return found as MetaRules
	return MetaRules.new()
