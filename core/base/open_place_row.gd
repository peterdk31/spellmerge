class_name OpenPlaceRow
extends SmithRow
## The Staffsmith opens a staff's next place for a built-in card: with the card the wood remembers there, else one drawn.
## There is no last one.

const ID: StringName = &"open_place"


func row_id() -> StringName:
	return ID


func price(staff: KeptStaff, _at: int) -> int:
	return smith.price_of(staff.places())


func _has(staff: KeptStaff, _at: int) -> bool:
	return staff.places() < StaffNumbers.MOST_BUILT_IN


func _done(staff: KeptStaff, _at: int, meta: RunMeta) -> KeptStaff:
	var card: StringName = staff.remembered()
	if card == &"":
		card = smith.drawn(staff, staff.places(), meta, registry)
	return staff.opened(card, price(staff, 0)) if card != &"" else null
