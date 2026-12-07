class_name StaffRow
extends RefCounted
## A staff as plain values (run loop RL5b, docs/milestones/run-loop.md, "Rolled staffs"): what an event
## carries of a staff between areas, so no area hands another its objects. Run rolls each elite's staff
## as the room is filled and sends it in `run_room_filled` as a row; Flow makes the stack again and
## gives it to the elite (`Actor.elite_staff`).
##
## A row is an Array of five plain values, in this order:
## `[head id (StringName), numbers (PackedFloat64Array, by StaffNumbers.FIELDS), name (String),
## cards (PackedStringArray, by slot, "" for an empty one), sigils (PackedStringArray)]`.
## An empty Array is no staff. A row from before the damage factor (its numbers one short, the last of
## FIELDS left out) reads it as 1. Static only; it keeps nothing.
##
##     var row: Array = StaffRow.of(stack)
##     var again: ItemStack = StaffRow.stack_of(row, registry)   # the same numbers, name, cards, sigils

const RegistryScript := preload("res://core/registry/registry.gd")

## Where each value lies in a row, and how long a row is.
const HEAD: int = 0
const NUMBERS: int = 1
const NAME: int = 2
const CARDS: int = 3
const SIGILS: int = 4
const SIZE: int = 5
## The fewest numbers a row has: StaffNumbers.FIELDS before `damage_mult` (2026-12-07).
const OLDEST_NUMBERS: int = 7


## The row of the staff `stack` (its rolled numbers, else its staff's): empty for no staff.
static func of(stack: ItemStack) -> Array:
	if stack == null or stack.staff == null:
		return []
	var numbers: StaffNumbers = stack.numbers()
	var values := PackedFloat64Array()
	for field: StringName in StaffNumbers.FIELDS:
		values.append(numbers.value_of(field))
	return [stack.staff.id, values, numbers.name, PackedStringArray(stack.cards), PackedStringArray(stack.sigils)]


## The staff a row says (a rolled stack: its head the content staff `wizard` folder has, its numbers
## as the row's, its cards and sigils, its pool full), or null for an empty row, one of another shape,
## a head the registry has none of, or numbers out of a staff's ranges (`StaffNumbers.problems`).
static func stack_of(row: Array, registry: RegistryScript) -> ItemStack:
	if row.size() != SIZE or not row[NUMBERS] is PackedFloat64Array or not row[NAME] is String:
		return null
	if not row[CARDS] is PackedStringArray or not row[SIGILS] is PackedStringArray:
		return null
	var head := ItemKinds.content(ItemKinds.STAFF, StringName(str(row[HEAD])), registry) as StaffBase
	var values: PackedFloat64Array = row[NUMBERS]
	if head == null or values.size() < OLDEST_NUMBERS or values.size() > StaffNumbers.FIELDS.size():
		return null
	# A number the row has not (one from before it was added) keeps StaffNumbers' default.
	var numbers := StaffNumbers.new()
	for at in values.size():
		var field: StringName = StaffNumbers.FIELDS[at]
		numbers.set(field, roundi(values[at]) if field == &"slots" else values[at])
	numbers.name = row[NAME]
	if not numbers.problems().is_empty():
		return null
	var cards: Array[StringName] = []
	for id: String in row[CARDS]:
		cards.append(StringName(id))
	var made := ItemStack.of_rolled(head, numbers, cards)
	for id: String in row[SIGILS]:
		made.sigils.append(StringName(id))
	return made
