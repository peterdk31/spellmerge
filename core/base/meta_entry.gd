class_name MetaEntry
extends Resource
## One hub entry (docs/milestones/meta-progression.md, "An unlock or an upgrade is one folder"): an
## upgrade a save can build, rank by rank, at one place of the hub (a Runekeeper's boon, a tome stat,
## an Armory rank). One folder each, `content/meta/<id>/<id>.tres` with its own test, found by the
## registry under `meta`; deleting the folder removes it from the hub (content/meta/README.md).
##
## How it is unlocked is plain fields any entry may have, never an enum of ways: `costs` (Runedust a
## rank), a `deed` (done, it is built free) and `needs` (meta ids held first). What it does is its
## `effects`, each applied once per rank built. `problems()` checks it alone; what needs the rest of
## the content (its place is known, its deed and needs exist, the needs make no cycle) is the
## registry's meta validator's (`Registry.validate_meta`, `MetaValidator`).

## The places of the first island that offer entries. Every other place is a folk's (its `place`,
## content/folk): a new place comes with its folk's folder, never a line here.
const FIRST_ISLAND_PLACES: Array[StringName] = [&"runekeeper", &"armory"]

## Unique name across the meta's ids (entries, deeds, folk), also its folder's. Never reuse a deleted
## entry's id: a save that built it keeps the id.
@export var id: StringName = &""
## Its name for people; empty: its id in words.
@export var display_name: String = ""
## What it does, plainly, for people ("+15 starting coins a rank").
@export_multiline var description: String = ""
## Its icon, as a card's (16 by 16 world units, `icon@2x.svg`); null until the place menu shows it.
@export var icon: Texture2D = null
## The hub place that offers it (`FIRST_ISLAND_PLACES`, or a folk's place).
@export var place: StringName = &""
## How many times it can be built (1 for most).
@export var ranks: int = 1
## The Runedust each rank costs, in order (`costs.size() == ranks`). Empty: free, for an entry
## unlocked by its `deed`.
@export var costs: PackedInt32Array = PackedInt32Array()
## A deed's id (`content/meta/deeds/<id>.tres`): done, the entry is built free. Empty: none.
@export var deed: StringName = &""
## The meta ids (an entry, a deed, a folk) a save must hold before this can be built.
@export var needs: Array[StringName] = []
## What each rank built does (`MetaEffect`s).
@export var effects: Array[MetaEffect] = []
## Its place in its place's menu, lowest first.
@export var order: int = 0


## Its name for people: `display_name`, else its id in words.
func shown_name() -> String:
	return display_name if display_name != "" else String(id).capitalize()


## The Runedust its rank `rank` (1 for the first) costs; 0 for a free entry or a rank it has not.
func cost_of(rank: int) -> int:
	return costs[rank - 1] if rank >= 1 and rank <= costs.size() else 0


## Meta content (`MetaContent`): owned whole, it is built to its last rank and held in no set.
func meta_id() -> StringName:
	return id


func top_rank() -> int:
	return ranks


func meta_sets() -> Array[StringName]:
	return []


## What is wrong with the entry on its own, one line each: no id, no description, no place, fewer
## than one rank, a cost list of the wrong size (empty only with a deed), a cost below 0, a need of
## its own id or twice, an effect's problems.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var owner: String = "The meta entry '%s' (%s)" % [id, resource_path]
	if id == &"":
		found.append("A meta entry (%s) has no id." % resource_path)
	if description.strip_edges() == "":
		found.append("%s says nothing of what it does." % owner)
	if place == &"":
		found.append("%s names no place." % owner)
	if ranks < 1:
		found.append("%s has %d ranks; it needs at least 1." % [owner, ranks])
	if costs.is_empty():
		if deed == &"":
			found.append("%s has no costs and no deed: give it one cost a rank, or the deed that unlocks it." % owner)
	elif costs.size() != ranks:
		found.append("%s has %d costs for %d ranks: give it one a rank." % [owner, costs.size(), ranks])
	for cost: int in costs:
		if cost < 0:
			found.append("%s has a cost of %d; costs are 0 or more." % [owner, cost])
	var seen: Array[StringName] = []
	for need: StringName in needs:
		if need == id:
			found.append("%s needs itself." % owner)
		elif need == &"" or seen.has(need):
			found.append("%s names an empty need or one twice ('%s')." % [owner, need])
		seen.append(need)
	for effect: MetaEffect in effects:
		if effect == null:
			found.append("%s has an empty effect." % owner)
			continue
		found.append_array(effect.problems(owner))
	return found
