class_name GrowRow
extends PlaceRow
## Growing one number of a staff on the rack by a rung (kept staffs KS6), made by `StaffUpgrades`. `apply`'s `arg` is the
## staff's peg: its price is paid in Heartwood and remembered in the staff (`KeptStaff.spent`), and the staff hangs there
## grown. It knows no event and no save: Progression tells what changed (`staff_grown`).

const NO_STAFF: String = "That staff is not here"
const FIXED: String = "This one never grows"
const TOP: String = "It can't grow further"
const SHORT: String = "Not enough Heartwood"

var place: StringName = &""
var ladder: StaffLadder = null
var order: int = 0
## The content, for what a staff is.
var registry: Object = null


func row_place() -> StringName:
	return place


func row_id() -> StringName:
	return StringName("grow_%s" % ladder.field) if ladder != null else &""


func row_order() -> int:
	return order


func apply(meta: RunMeta, arg: int) -> String:
	var why: String = why_not(meta, arg)
	if why != "":
		return why
	var staff: KeptStaff = meta.rack[arg]
	var rung: int = ladder.next_after(staff.numbers.value_of(ladder.field))
	meta.set_heartwood(meta.heartwood - ladder.prices[rung])
	meta.rehang(arg, staff.grown(ladder.field, ladder.rungs[rung], ladder.prices[rung]))
	return ""


## Why the staff of peg `peg` can't grow now ("" when it can).
func why_not(meta: RunMeta, peg: int) -> String:
	if meta == null or ladder == null or peg < 0 or peg >= meta.rack.size():
		return NO_STAFF
	if StaffUpgrades.is_fixed(registry, meta.rack[peg].id):
		return FIXED
	var rung: int = ladder.next_after(meta.rack[peg].numbers.value_of(ladder.field))
	if rung < 0:
		return TOP
	return SHORT if meta.heartwood < ladder.prices[rung] else ""
