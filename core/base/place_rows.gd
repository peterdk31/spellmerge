class_name PlaceRows
extends Resource
## A source of a hub place's rows (docs/milestones/meta-progression.md, "The hub's places", "Adding
## something is a folder or a class"; meta progression MP9): for a place whose rows are no resources of
## their own but are made from other content (the blueprint table: a row for each card, relic and sigil
## whose blueprint can be found, from the item's own `BlueprintRule`). One file, found by the registry
## (under `meta`); `PlaceRow.rows_at` asks every one at the place asked for, so the place menu, the
## place command and the hub's layout find its rows as they find any row, and no list of places exists.
## Abstract: a new kind of made row is a subclass (`rows`), never a switch.
##
## It may also give its place a look (`look`, its art at 2x detail, drawn by Feel where the place
## stands on its islet, `IsletBase.place_at`, once the islet is up), so a place with no prop of its own
## (an islet's) is seen; null: none drawn.

## Its id in the registry's folder (also its file's name).
@export var id: StringName = &""
## The hub place it gives rows to (a folk's `place`, content/folk).
@export var place: StringName = &""
## Its place's look (2x detail: two art pixels a world pixel), its foot (art pixels from its top-left,
## the point standing on the floor) and where that foot stands from the place's spot (world pixels).
@export var look: Texture2D = null
@export var look_foot: Vector2 = Vector2.ZERO
@export var look_at: Vector2 = Vector2.ZERO


## The rows it gives at `place`, made from `registry`'s content (anything that answers `get_folders()`,
## `get_all(folder)` and `get_resource(folder, id)`). The base: none.
func rows(_registry: Object) -> Array[PlaceRow]:
	return []
