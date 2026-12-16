class_name BlueprintRow
extends PlaceRow
## One blueprint at the blueprint table (docs/milestones/meta-progression.md, "Blueprints"; decision 6:
## "the card, relic or sigil only unlocks once it is built at the hub with the currency"; meta
## progression MP9): the row of one card, relic or sigil whose blueprint drops (a `BlueprintRule` with
## no deed), made by the table (`BlueprintTable.rows`) from the item, never a resource of its own.
##
## - **Listed** (`shown`) once the hub's meta has its blueprint found (`RunMeta.BLUEPRINTS`) and until
##   it is built (`RunMeta.rank_of` above 0), so the table lists what there is to build.
## - **Built** (`apply`): found, not built, and the hub's Runedust covers its price: the price paid and
##   the item built at rank 1, which unlocks it in the pools from the next run (`ContentPool`). What it
##   changed is told by Progression from the meta before and after (`meta_built`, `currency_changed`).
##
## Plain data made from the item: its id, kind, tier (`ContentPool.tier_of`), name, icon and price
## (`MetaRules.blueprint_price`). It knows no event and no save.

## Its kind's name for people, by item kind.
const KIND_WORDS: Dictionary = {&"card": "card", &"relic": "relic", &"sigil": "sigil"}

## The place that lists it (the table's).
var place: StringName = &""
## The item it draws: its id (also the row's), its kind (`ItemKinds`) and its tier (`LootTier`).
var item_id: StringName = &""
var kind: StringName = &""
var tier: int = LootTier.COMMON
## Its name and icon for people (the item's).
var title: String = ""
var icon: Texture2D = null
## Its price in Runedust.
var price: int = 0


## The row of `item` (a card, relic or sigil of kind `kind`) at `of_place`, priced `of_price`.
static func of_item(item: Resource, of_kind: StringName, of_place: StringName, of_price: int) -> BlueprintRow:
	var made := BlueprintRow.new()
	made.place = of_place
	made.item_id = StringName(str(item.get(&"id")))
	made.kind = of_kind
	made.tier = ContentPool.tier_of(item)
	var named: String = str(item.get(&"display_name")) if "display_name" in item else ""
	made.title = named if named != "" else String(made.item_id).capitalize()
	made.icon = item.get(&"icon") as Texture2D if "icon" in item else null
	made.price = maxi(of_price, 0)
	return made


func row_place() -> StringName:
	return place


func row_id() -> StringName:
	return item_id


## Cheaper first: by its tier.
func row_order() -> int:
	return tier


## Whether `meta` has its blueprint found.
func is_found(meta: RunMeta) -> bool:
	return meta != null and meta.has(RunMeta.BLUEPRINTS, item_id)


## Whether `meta` has it built.
func is_built(meta: RunMeta) -> bool:
	return meta != null and (meta.all_unlocked or meta.rank_of(item_id) > 0)


func shown(meta: RunMeta) -> bool:
	return is_found(meta) and not is_built(meta)


func view(meta: RunMeta) -> RowView:
	var made: RowView = RowView.make(item_id, title)
	made.detail = "%s %s's blueprint: build it to find it in runs." % [LootTier.name_of(tier), KIND_WORDS.get(kind, "item")]
	made.icon = icon
	made.top_rank = 1
	made.rank = 1 if is_built(meta) else 0
	made.done = is_built(meta)
	made.price = -1 if made.done else price
	made.why_not = why_not(meta)
	made.enabled = made.why_not == ""
	made.short = meta != null and not made.done and meta.runedust < price
	made.done_verb = "Built"
	return made


func apply(meta: RunMeta, _arg: int) -> String:
	var why: String = why_not(meta)
	if why != "":
		return why
	meta.set_runedust(meta.runedust - price)
	meta.set_rank(item_id, 1)
	return ""


## Why it cannot be built with `meta` now ("" when it can): built, not found, or too little Runedust.
func why_not(meta: RunMeta) -> String:
	if meta == null:
		return "No meta"
	if is_built(meta):
		return "Built"
	if not is_found(meta):
		return "Its blueprint is not found yet"
	if meta.runedust < price:
		return "Not enough Runedust"
	return ""
