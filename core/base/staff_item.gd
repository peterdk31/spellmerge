class_name StaffItem
extends Resource
## A premade staff (items I6, docs/milestones/items.md, "The model"): a staff and the cards in it,
## as data, given by the hub's cheat code (`Inventory.dev_staffs`; the hub's rack until hub awakening
## HA-C) or lying where a room places it. One folder each under
## `content/items/staffs/<id>/` with its own test; the registry finds it under `items` by `id`
## (`ItemKinds.premade_of`). Taken, it is a staff like any other: its stack's id is its staff's
## (`stack()`), so nothing downstream knows it was premade.

## Unique name, also the folder name.
@export var id: StringName = &""
## The name a player reads near it; empty: its staff's.
@export var display_name: String = ""
## The staff (`StaffBase`, content/wizard/staffs: its slots, numbers and head).
@export var staff: StaffBase = null
## Card ids by slot (`&""` for an empty slot); no more than the staff's slots.
@export var cards: Array[StringName] = []
## The sigils on the staff (content/sigils; staff-language L4), in the order put on: at most
## `SigilBase.MOST_A_STAFF`, no two the same. A starter build's staff may carry some (the Warden's
## summons, `StarterBuild.loadout`).
@export var sigils: Array[SigilBase] = []


## The name shown: its own, else its staff's.
func shown_name() -> String:
	if display_name != "":
		return display_name
	return staff.shown_name() if staff != null else String(id)


## What it is as a stack: its staff holding its cards and its sigils, the pool full (null with no
## staff).
func stack() -> ItemStack:
	if staff == null:
		return null
	var made: ItemStack = ItemStack.of_staff(staff, cards)
	made.sigils = sigil_ids()
	return made


## The ids of its sigils, in the order put on.
func sigil_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for sigil: SigilBase in sigils:
		if sigil != null:
			out.append(sigil.id)
	return out


## What is wrong with it, one line each (empty when it is fine): an id, a staff, no more cards than
## the staff has slots, and sigils that are sound, at most `SigilBase.MOST_A_STAFF`, no two the same.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id == &"":
		found.append("It has no id.")
	found.append_array(StaffCards.make(staff, cards).problems())
	if sigils.size() > SigilBase.MOST_A_STAFF:
		found.append("It has %d sigils; at most %d." % [sigils.size(), SigilBase.MOST_A_STAFF])
	var seen: Array[StringName] = []
	for sigil: SigilBase in sigils:
		if sigil == null:
			found.append("It has an empty sigil.")
		elif seen.has(sigil.id):
			found.append("It has the sigil %s twice." % sigil.id)
		else:
			seen.append(sigil.id)
			for problem in sigil.problems():
				found.append("Its sigil %s: %s" % [sigil.id, problem])
	return found
