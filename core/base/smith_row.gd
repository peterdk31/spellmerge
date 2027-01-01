class_name SmithRow
extends PlaceRow
## One thing the Staffsmith does to a staff on the rack (`Staffsmith`, which makes them). Abstract: what a kind of it
## asks for, costs and does. `apply`'s `arg` is `Staffsmith.arg_of`. It knows no event and no save: Progression tells
## what changed (`staff_grown`).

var smith: Staffsmith = null
## The content, for what a staff and a card are.
var registry: Object = null
var order: int = 0


func row_place() -> StringName:
	return smith.place if smith != null else &""


func row_order() -> int:
	return order


func apply(meta: RunMeta, arg: int) -> String:
	var why: String = why_not(meta, arg)
	if why != "":
		return why
	var peg: int = Staffsmith.peg_in(arg)
	var before: KeptStaff = meta.rack[peg]
	var after: KeptStaff = _done(before, Staffsmith.place_in(arg), meta)
	if after == null:
		return Staffsmith.NO_CARD
	meta.set_heartwood(meta.heartwood + before.paid() - after.paid())
	meta.rehang(peg, after)
	return ""


## Why it can't be done with `arg` now ("" when it can).
func why_not(meta: RunMeta, arg: int) -> String:
	var peg: int = Staffsmith.peg_in(arg)
	if meta == null or peg < 0 or peg >= meta.rack.size():
		return GrowRow.NO_STAFF
	var staff: KeptStaff = meta.rack[peg]
	if StaffUpgrades.is_fixed(registry, staff.id):
		return Staffsmith.FIXED
	var at: int = Staffsmith.place_in(arg)
	if not _has(staff, at):
		return Staffsmith.NO_PLACE
	return GrowRow.SHORT if meta.heartwood < price(staff, at) else ""


## What it costs with place `at` of `staff`. The base: nothing.
func price(_staff: KeptStaff, _at: int) -> int:
	return 0


## Whether `staff` has a place `at` for it.
func _has(_staff: KeptStaff, _at: int) -> bool:
	return false


## `staff` once it is done; null when he knows no card for it.
func _done(_staff: KeptStaff, _at: int, _meta: RunMeta) -> KeptStaff:
	return null
