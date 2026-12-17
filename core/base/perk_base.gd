class_name PerkBase
extends Resource
## A perk (docs/milestones/meta-progression.md, "Perks: unlocks in groups", decision 5 and answers 13,
## 21; meta progression MP14): a small help the party takes into a run, one of each group at most.
## **One folder is one perk** (`content/perks/<id>/<id>.tres`, with its icon and its own test), found by
## the registry under `perks`; the perk satchel's rows are made from every perk (`PerkSatchel`), so
## nothing else names one.
##
## - **Its group** (`group`, a plain id: `greed`, `grit`, `pathfinder`): a new group is a perk naming a
##   new one, never a list. A group's shown name is its id's, capitalised (`group_name`).
## - **What it does** is its `effects` (`MetaEffect`s, applied once while it is set: a `StatEffect` of a
##   run stat, every seat's). Each reader reads its own row of the run's meta ruling, never a perk by id;
##   a new kind of effect is a new `MetaEffect` class, never a line here.
## - **Unlocked** (`is_unlocked`) by its price in Runedust, bought at the perk satchel (then kept as built
##   at rank 1, as a pact bought is: `RunMeta.rank_of`, written by the save keeper from `meta_built`), or
##   free by its `deed` done (`RunMeta.DEEDS`; a deed named and no cost: the deed's alone). Its price is
##   its `cost` and the satchel's step for each perk of its group already unlocked (`PerkRow.price`).
## - **Set** (`is_set`): the hub's meta's `RunMeta.PERKS_ON`, one a group, set by any seat at the perk
##   satchel (its row, `PerkRow.apply`; the last change wins, two seats in one tick in seat order). The
##   run from the circle takes the hub's meta with the perks set (`Frames.hold_meta`), and its ruling
##   applies their effects (`MetaEffects.of`, through `ContentPool.perks_on`).
##
## Read-only content, shared like a card: pure questions on a `RunMeta`, nothing stored.

## The registry folder of the perks (content/perks), and the place they are bought and set at (the
## Steward's, `FolkBase.place`).
const FOLDER: StringName = &"perks"
const PLACE: StringName = &"perk_satchel"

## Its id: its folder's name, unique among every id of the content (a meta id: never reuse a deleted
## perk's, a save that bought it keeps the id).
@export var id: StringName = &""
## Its name for people ("Dowsing Rod"); empty: its id in words.
@export var display_name: String = ""
## What it does, plainly ("Every Rune Hollow on the map from the start.").
@export_multiline var description: String = ""
## Its icon, as a card's (16 by 16 world units, `icon@2x.svg`).
@export var icon: Texture2D = null
## Its group's id (`pathfinder`): one perk of a group is set at a time.
@export var group: StringName = &""
## The Runedust it is first offered for at the perk satchel (0: not for sale, its `deed` alone unlocks
## it); each perk of its group already unlocked adds the satchel's step.
@export_range(0, 10000) var cost: int = 0
## A deed's id (`content/meta/deeds/<id>.tres`): done, the perk is unlocked free. Empty: none.
@export var deed: StringName = &""
## What it does while set (`MetaEffect`s; a `StatEffect` of a run stat, every seat's).
@export var effects: Array[MetaEffect] = []
## Its place in the perk satchel's menu, lowest first (its group's perks together).
@export var order: int = 0


## Every perk of `registry` (anything that answers `get_all(folder)`), in id order.
static func all_of(registry: Object) -> Array[PerkBase]:
	var found: Array[PerkBase] = []
	if registry == null:
		return found
	for resource: Resource in registry.call(&"get_all", FOLDER):
		var perk := resource as PerkBase
		if perk != null and perk.id != &"":
			found.append(perk)
	found.sort_custom(func(a: PerkBase, b: PerkBase) -> bool: return String(a.id) < String(b.id))
	return found


## Its name for people: `display_name`, else its id in words.
func shown_name() -> String:
	return display_name if display_name != "" else String(id).capitalize()


## Its group's name for people: the id, capitalised ("Pathfinder").
func group_name() -> String:
	return String(group).capitalize()


## Whether `meta` has it unlocked: bought (built), or its deed done.
func is_unlocked(meta: RunMeta) -> bool:
	if meta == null:
		return false
	if meta.rank_of(id) > 0:
		return true
	return deed != &"" and meta.has(RunMeta.DEEDS, deed)


## Whether it is set in `meta` (and unlocked there: a perk set but locked, which no act makes, is not).
func is_set(meta: RunMeta) -> bool:
	return meta != null and meta.has(RunMeta.PERKS_ON, id) and is_unlocked(meta)


## Meta content (`MetaContent`): owned whole, a perk for sale is bought (built at rank 1); one its deed
## alone unlocks is held in no set (the deed is).
func meta_id() -> StringName:
	return id


func top_rank() -> int:
	return 1 if cost > 0 else 0


func meta_sets() -> Array[StringName]:
	return []


## What is wrong with the perk on its own, one line each: no id, no group, no words, no way to unlock it
## (no cost and no deed), nothing it does, an effect's problems. Whether its deed exists is the
## content's (tests/core/test_perks.gd).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var owner: String = "The perk '%s' (%s)" % [id, resource_path]
	if id == &"":
		found.append("A perk (%s) has no id." % resource_path)
	if not RunMeta.is_id(group):
		found.append("%s names no group: give it its group's id (greed, grit, pathfinder, or a new one)." % owner)
	if description.strip_edges() == "":
		found.append("%s says nothing of what it does." % owner)
	if cost < 0:
		found.append("%s costs %d; costs are 0 or more." % [owner, cost])
	if cost <= 0 and deed == &"":
		found.append("%s has no cost and no deed: give it a price in Runedust, or the deed that unlocks it." % owner)
	if effects.is_empty():
		found.append("%s does nothing: give it its effects (a StatEffect of a run stat)." % owner)
	for effect: MetaEffect in effects:
		if effect == null:
			found.append("%s has an empty effect." % owner)
			continue
		found.append_array(effect.problems(owner))
	return found
