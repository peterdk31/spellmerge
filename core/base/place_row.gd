class_name PlaceRow
extends Resource
## One row of a hub place's menu (docs/milestones/meta-progression.md, "The hub's places", "Adding
## something is a folder or a class"; meta progression MP6): a thing a seat may act on at a place (a
## boon bought, and later a blueprint built, a pact toggled, a perk set, an islet raised). Abstract: a
## new verb at a place is a new subclass, never a new command or a switch. The interface, small:
##
## - `row_place()`, `row_id()`, `row_order()`: the place that offers it, its id there (unique at its
##   place) and its place in the menu, lowest first.
## - `shown(meta) -> bool`: whether the menu lists it with the hub's meta `meta` now (the base: always;
##   a blueprint only once found and until built, MP9).
## - `view(meta) -> RowView`: what the menu shows of it with the hub's meta `meta` now (its words, its
##   price, whether acting on it would be done and why not). The menu (hud/menus/place) renders it and
##   knows no kind of row.
## - `apply(meta, arg) -> String`: act on it, changing `meta` (the hub's meta, a copy Progression keeps
##   only when the act is done): "" when done, else why not (and `meta` unchanged). `arg` as the row
##   reads it (0 for none). Applied by Progression alone, in the steps, from the one place command
##   (`place_act_requested`), so every machine of the hub applies the same.
##
## What an act changed is told by Progression from the meta before and after (a rank raised:
## `meta_built`; the Runedust spent: `currency_changed`), so a row says nothing and knows no event.
## `rows_at(registry, place)` finds a place's rows: every resource of the registry that is one, so a
## new row is a folder (a `MetaEntry` is one), never a line in a list; and the rows a source of rows
## at the place makes (`PlaceRows`: rows that are no resource of their own, as each blueprint at the
## blueprint table, made from the items' own rules, MP9).


## The place that offers it (`MetaEntry.FIRST_ISLAND_PLACES`, or a folk's place). The base: none.
func row_place() -> StringName:
	return &""


## Its id at its place. The base: none.
func row_id() -> StringName:
	return &""


## Its place in its place's menu, lowest first.
func row_order() -> int:
	return 0


## Whether the menu lists it with the hub's meta `meta` now. The base: always.
func shown(_meta: RunMeta) -> bool:
	return true


## What the menu shows of it with the hub's meta `meta`. The base: its id, never enabled.
func view(_meta: RunMeta) -> RowView:
	var made: RowView = RowView.make(row_id(), String(row_id()).capitalize())
	made.why_not = "Nothing to do here"
	return made


## Whether it was ever bought with Runedust in `meta`'s save: what is bought is kept as built (`RunMeta.rank_of`).
func is_bought(meta: RunMeta) -> bool:
	return meta != null and meta.rank_of(row_id()) > 0


## Act on it with `arg`, changing `meta`: "" when done, else why not (`meta` unchanged). The base
## does nothing.
func apply(_meta: RunMeta, _arg: int) -> String:
	return "Nothing to do here"


## The rows of `registry` (anything that answers `get_folders()` and `get_all(folder)`) offered at
## `place`, by their order, then their ids (`String` order): the same on every machine. Those of a
## source of rows (`PlaceRows`) at the place are made anew each time: ask as a menu opens or an act is
## applied, never a frame.
static func rows_at(registry: Object, place: StringName) -> Array[PlaceRow]:
	if registry == null:
		return [] as Array[PlaceRow]
	return rows_in(registry, place, registry.call(&"get_folders"))


## As `rows_at`, but only the rows in `folders` of the registry: no other folder is loaded for it, with all its art.
static func rows_in(registry: Object, place: StringName, folders: Array[StringName]) -> Array[PlaceRow]:
	var found: Array[PlaceRow] = []
	if registry == null or place == &"":
		return found
	for folder: StringName in folders:
		for resource: Resource in registry.call(&"get_all", folder):
			var row := resource as PlaceRow
			if row != null and row.row_place() == place and row.row_id() != &"":
				found.append(row)
				continue
			var source := resource as PlaceRows
			if source != null and source.place == place:
				for made: PlaceRow in source.rows(registry):
					if made != null and made.row_place() == place and made.row_id() != &"":
						found.append(made)
	found.sort_custom(_before)
	return found


## Whether the hub's place `place` sells something from `folders` with `meta`, and nothing of it was ever bought: new to
## this save.
static func is_unused(registry: Object, place: StringName, folders: Array[StringName], meta: RunMeta) -> bool:
	var sells: bool = false
	for row: PlaceRow in rows_in(registry, place, folders):
		if row.is_bought(meta):
			return false
		sells = sells or (row.shown(meta) and row.view(meta).price > 0)
	return sells


## The row `id` at `place` in `registry`; null for none.
static func find(registry: Object, place: StringName, id: StringName) -> PlaceRow:
	for row: PlaceRow in rows_at(registry, place):
		if row.row_id() == id:
			return row
	return null


static func _before(a: PlaceRow, b: PlaceRow) -> bool:
	if a.row_order() != b.row_order():
		return a.row_order() < b.row_order()
	return String(a.row_id()) < String(b.row_id())
