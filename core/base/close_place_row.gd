class_name ClosePlaceRow
extends SmithRow
## The Staffsmith takes a staff's last place out again and gives back what it cost. The wood remembers its card.

const ID: StringName = &"close_place"


func row_id() -> StringName:
	return ID


func _has(staff: KeptStaff, _at: int) -> bool:
	return staff.places() > 0


func _done(staff: KeptStaff, _at: int, _meta: RunMeta) -> KeptStaff:
	return staff.closed(smith.price_of(staff.places() - 1))
