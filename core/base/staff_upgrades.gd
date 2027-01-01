class_name StaffUpgrades
extends PlaceRows
## What Heartwood does for a staff on the hub's rack (kept staffs KS6, docs/milestones/kept-staffs.md, "Growing a
## staff"): one file, `content/meta/staff_upgrades.tres`, with a ladder a number that can grow. It gives the rack's place
## a row a ladder (`GrowRow`) and the one that undoes it all (`UngrowRow`), so growing is the one place command like any
## other act in the hub (`place_act_requested`, its `arg` the staff's peg). A price is changed in the file alone.

@export var ladders: Array[StaffLadder] = []


func rows(registry: Object) -> Array[PlaceRow]:
	var made: Array[PlaceRow] = []
	for at in ladders.size():
		var grow := GrowRow.new()
		grow.place = place
		grow.ladder = ladders[at]
		grow.order = at
		grow.registry = registry
		made.append(grow)
	var undo := UngrowRow.new()
	undo.place = place
	made.append(undo)
	return made


## The upgrades `registry` has (the first under `meta`); null for none.
static func of(registry: Object) -> StaffUpgrades:
	if registry != null:
		for found: Resource in registry.call(&"get_all", BlueprintTable.META_FOLDER):
			if found is StaffUpgrades:
				return found as StaffUpgrades
	return null


## Whether the staff of id `id` never grows: a unique one (the owner, 2027-01-01), or one the content has not.
static func is_fixed(registry: Object, id: StringName) -> bool:
	if registry != null:
		for folder: StringName in ItemKinds.content_of(ItemKinds.STAFF):
			var base := registry.call(&"get_resource", folder, id) as StaffBase
			if base != null:
				return base.unique
	return true


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	for ladder: StaffLadder in ladders:
		out.append_array(ladder.problems() if ladder != null else PackedStringArray(["an empty ladder"]))
	return out
