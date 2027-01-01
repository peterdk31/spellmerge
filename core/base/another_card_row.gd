class_name AnotherCardRow
extends SmithRow
## The Staffsmith draws another card for a place of a staff. What it costs never comes back.

const ID: StringName = &"another_card"


func row_id() -> StringName:
	return ID


func price(staff: KeptStaff, at: int) -> int:
	return smith.another_price_of(staff, at)


func _has(staff: KeptStaff, at: int) -> bool:
	return at >= 0 and at < staff.places()


func _done(staff: KeptStaff, at: int, meta: RunMeta) -> KeptStaff:
	var card: StringName = smith.drawn(staff, at, meta, registry)
	return staff.redrawn(at, card, price(staff, at)) if card != &"" else null
