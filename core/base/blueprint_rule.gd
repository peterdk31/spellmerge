class_name BlueprintRule
extends Resource
## How a card, relic or sigil outside the core set is unlocked (docs/milestones/meta-progression.md,
## "Blueprints"): a small leaf in the item's own `.tres` (`SpellComponent.blueprint`,
## `ItemContent.blueprint`). No rule there: the item is in the core set, unlocked on every save.
##
## With no `deed`, its blueprint drops from bosses, mini bosses and elites and is built at the
## blueprint table for `cost` Runedust (0: its tier's price, worked out where the run's pool is built,
## from `MetaRules`). With a `deed`, it is unlocked free once that deed is done. The leaf names no
## other meta type: the deed is an id, checked by the registry's meta validator
## (`Registry.validate_meta`, `MetaValidator`). Whether a run's meta has unlocked the item is the run's
## pool's to say (`ContentPool.is_unlocked`, meta progression MP4), never a roll site's.

## Its price in Runedust at the blueprint table; 0: its tier's price.
@export var cost: int = 0
## A deed's id (`content/meta/deeds/<id>.tres`, a `DeedRule`): done, the item is unlocked free.
## Empty: it is unlocked by its blueprint.
@export var deed: StringName = &""


## What an item with a rule is as meta content (`MetaContent`, the item's `meta_id`): owned whole, it
## is built at rank 1 and its blueprint is found.
static func top_rank() -> int:
	return 1


static func meta_sets() -> Array[StringName]:
	return [RunMeta.BLUEPRINTS]


## What is wrong with the rule, one line each, named with `owner` (the item that holds it, for
## people): a price below 0. Whether its deed exists is the validator's (it needs the registry).
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	if cost < 0:
		found.append("%s has a blueprint cost of %d; it must be 0 (its tier's price) or more." % [owner, cost])
	return found
