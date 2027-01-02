class_name RunKinds
extends RefCounted
## A run's kind as its rules say it (`SessionRules.run`; chamber runs CH1c, docs/milestones/
## chamber-runs.md, "The run's kind in replays and online"): a run definition's place among the
## registry's runs sorted by id, counted from 1, so a header holds a number and never a name, and 0
## says none. The header's content hash covers the same ids, so a place means one run on every
## machine that plays it.

const FOLDER: StringName = &"runs"
## The two runs of the hub's circle: the chamber run and the world run.
const CHAMBERS: StringName = &"chambers"
const WORLD: StringName = &"crypt"
## The run played unless another is chosen (the owner, 2027-01-02: "The circle starts the chamber run").
const DEFAULT: StringName = CHAMBERS


## The place of the run `id` in `registry` (anything with `get_ids(folder)`, sorted), from 1; 0 for a
## run it does not hold.
static func place_of(id: StringName, registry: Object) -> int:
	return _ids(registry).find(id) + 1


## The run at `place` (from 1); `&""` for none there.
static func id_at(place: int, registry: Object) -> StringName:
	var ids: Array[StringName] = _ids(registry)
	return ids[place - 1] if place >= 1 and place <= ids.size() else &""


static func _ids(registry: Object) -> Array[StringName]:
	var ids: Array[StringName] = []
	if registry != null:
		ids.assign(registry.call(&"get_ids", FOLDER) as Array)
	return ids
