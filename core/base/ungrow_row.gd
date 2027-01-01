class_name UngrowRow
extends PlaceRow
## Undoing all a staff on the rack has grown (kept staffs KS6), made by `StaffUpgrades`: it is as it was found, and gives
## back all the Heartwood spent on it. So trying something out never costs anything. `apply`'s `arg` is the staff's peg.

const ID: StringName = &"ungrow"
const NOTHING: String = "It hasn't grown"

var place: StringName = &""


func row_place() -> StringName:
	return place


func row_id() -> StringName:
	return ID


## After every ladder.
func row_order() -> int:
	return 1000


func apply(meta: RunMeta, arg: int) -> String:
	if meta == null or arg < 0 or arg >= meta.rack.size():
		return GrowRow.NO_STAFF
	var staff: KeptStaff = meta.rack[arg]
	if staff.spent <= 0:
		return NOTHING
	meta.set_heartwood(meta.heartwood + staff.spent)
	meta.rehang(arg, staff.as_found())
	return ""
