class_name DeedRule
extends Resource
## A deed (docs/milestones/meta-progression.md, "Deeds"): conditions on one run, all of which must
## hold, checked once at its end by Progression. Done once, kept in the save; an entry, a pact, a
## perk or a blueprint rule names it by id and is then unlocked free. One file each,
## `content/meta/deeds/<id>.tres`, found by the registry under `meta` (one namespace of meta ids with
## the entries).

## Unique name across the meta's ids, also its file's; entries and blueprint rules name it by this.
@export var id: StringName = &""
## Its name for people; empty: its id in words.
@export var display_name: String = ""
## What it asks, for people ("Beat the Old Broom with no one downed").
@export_multiline var description: String = ""
## Every condition that must hold at the run's end (at least one).
@export var conditions: Array[DeedCondition] = []
## Doing it wakes the boss after a run's last one (`RunDefinition.last_foe_waits`), for every party its player is in.
@export var wakes: bool = false


## Whether a party with the meta `meta` has woken a run's last foe: a deed of `deeds` that wakes it is done, by the host's save
## or by one of its guests (`RunMeta.waking`).
static func is_woken(meta: RunMeta, deeds: Array[Resource]) -> bool:
	if meta == null:
		return false
	if meta.waking != 0:
		return true
	for resource: Resource in deeds:
		var deed := resource as DeedRule
		if deed != null and deed.wakes and meta.has(RunMeta.DEEDS, deed.id):
			return true
	return false


## The bosses a save that has done the deeds `done` has beaten, by what `deeds` ask: what is known of a save from before
## bosses were counted (kept staffs KS1).
static func beaten_by(done: Array[StringName], deeds: Array) -> Array[StringName]:
	var bosses: Array[StringName] = []
	for resource: Resource in deeds:
		var deed := resource as DeedRule
		if deed == null or not done.has(deed.id):
			continue
		for condition: DeedCondition in deed.conditions:
			if condition != null and condition.fact == &"bosses_down" and condition.id != &"" and condition.at_least >= 1 and not bosses.has(condition.id):
				bosses.append(condition.id)
	return bosses


## Its name for people: `display_name`, else its id in words.
func shown_name() -> String:
	return display_name if display_name != "" else String(id).capitalize()


## Meta content (`MetaContent`): owned whole, it is done (the save's DEEDS), never built.
func meta_id() -> StringName:
	return id


func top_rank() -> int:
	return 0


func meta_sets() -> Array[StringName]:
	return [RunMeta.DEEDS]


## What is wrong with the deed on its own, one line each: no id, no description, no condition, a
## condition's problems.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var owner: String = "The deed '%s' (%s)" % [id, resource_path]
	if id == &"":
		found.append("A deed (%s) has no id." % resource_path)
	if description.strip_edges() == "":
		found.append("%s says nothing of what it asks." % owner)
	if conditions.is_empty():
		found.append("%s has no condition." % owner)
	for condition: DeedCondition in conditions:
		if condition == null:
			found.append("%s has an empty condition." % owner)
			continue
		found.append_array(condition.problems(owner))
	return found
