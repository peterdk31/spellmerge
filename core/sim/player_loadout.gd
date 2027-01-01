class_name PlayerLoadout
extends RefCounted
## The player loadout (items I4, docs/milestones/items.md, "The model"): what a run's start takes
## along for one seat, the whole player (owner, 2026-11-13): its bags, its staffs by number and its
## hands. A replay carries one for each seat that takes something along in its header (`PartyLoadout`,
## core/sim/party_loadout.gd), so every machine that plays the recording starts it with the same
## players, though only the machine that made it had them.
##
## Plain data, with no knowledge of what an item is: the inventory writes its own (`Inventory.
## loadout`) and takes one back (`Inventory.take_loadout`).
##
## - **Bags** (`add_stack`, `bags`, `stack_ids`, `stack_counts`): by bag name, the
##   stacks it holds that are counted, each an id and its copies, in their order. An id may come
##   twice in one bag (a kind that does not stack is a stack a copy); one that stacks is merged by
##   the inventory that takes it.
## - **Staffs** (`add_staff`, `staff_numbers`, `staff_id`, `staff_cards`): every staff owned, in the
##   inventory's order, each its number there, the staff it is (its content id) and its card ids by
##   slot (`&""` an empty slot). A staff's mana is not taken along: a run starts with every pool full.
## - **Hands** (`set_hands`, `hands`, `hand_of`): by hand, the number of the staff on it or NO_STAFF.
##   A staff on no hand is in the staff bag.
## - **Quick-use slots** (`set_quick`, `quick_bag`, `quick_id`; the owner, 2026-11-20): by d-pad
##   arm (0 to QUICK_SLOTS - 1), the bag and id of the item bound to it, or none.
## - **Sigils** (`set_staff_sigils`, `staff_sigils`) and **rolled numbers** (`set_staff_rolled`,
##   `staff_rolled`; run loop RL5a): by staff number, what is put on it and, for a rolled staff, its
##   numbers and name (a premade staff has none: its numbers are its content's); its damage factor
##   rides in a section of its own (DAMAGE), so a loadout from before it reads every factor as 1.
## - **Card levels** (run loop RL6a, `CardLevels`): a counted stack's level (`add_stack`'s `level`,
##   `stack_levels`) and a staff's cards' levels by slot (`set_staff_levels`, `staff_levels`). Only what
##   is above the first level is written; a loadout written before them reads as every card at the first.
## - **The Armory's pick** (run loop RL8, `set_starter`, `starter`): the id of the starter build the seat
##   picked in the hub (`&""`: none). It rides along with the hub's own loadout, so a restart to the hub
##   gives it back; a loadout that holds nothing else (`only_starter`) is a pick alone, which the hub
##   seats with its own staffs and bag. A loadout written before it reads as no pick.
## - **Worn relics** (`set_worn`, `worn`, `worn_said`; the owner's relic slots of 2026-12-07): by relic
##   slot, the id of the relic worn there (`&""`: none); the relics themselves are in the relics bag. Only
##   a loadout that says them has the section (`worn_said`): one that says nothing (written before it, or
##   made by hand) is taken with its relics worn in the bag's order, as a pickup wears them.
##
## **The bytes** (`encode_into`, `decode_at`) are tagged sections: a count, then each section as its
## tag, its length and its payload, every one of SECTIONS once, in order. A later section (a name,
## colours) is a new tag after these, and leaves their bytes as they are. Read as strictly as an
## input frame: every count, length, number and id is checked (an id is letters, digits and `_`,
## never a path), a section it does not know rejects the loadout, and nothing is changed by bytes it
## refuses. What a writer refuses (it returns false) the decoder refuses too: they share the limits.

## No staff: a hand that holds none.
const NO_STAFF: int = -1

## The sections' tags, in the order they are written.
const BAGS: int = 1
const STAFFS: int = 2
const HANDS: int = 3
const QUICK: int = 4
## A staff's sigils (staff-language L4): by staff number, its sigil ids. A loadout written before it
## (four sections) is read as one with no sigils.
const SIGILS: int = 5
## A rolled staff's numbers (run loop RL5a, `StaffNumbers`): by staff number, its numbers and name. A
## loadout written before it (four or five sections) is read as one whose staffs are all premade.
const ROLLED: int = 6
## Card levels (run loop RL6a): the counted stacks above the first level, then the staffs with a card
## above it. A loadout written before it (four to six sections) is read as every card at the first.
const LEVELS: int = 7
## The Armory's pick (run loop RL8): the starter build's id (length 0: none). A loadout written before
## it (four to seven sections) is read as one with no pick.
const STARTER: int = 8
## A rolled staff's damage factor (`StaffNumbers.damage_mult`, 2026-12-07): by staff number, each one
## not 1. A loadout written before it (four to eight sections) reads every rolled staff's as 1.
const DAMAGE: int = 9
## The relics worn, by relic slot (the owner, 2026-12-07). Written only when said (`worn_said`), so a
## loadout that says nothing of them has nine sections and is read back the same.
const WORN: int = 10
## The staffs lent from the save's rack (kept staffs KS4): by staff number, its peg. Written only when there are any, and
## so only by a loadout that says what is worn.
const LENT: int = 11
const SECTIONS: PackedByteArray = [BAGS, STAFFS, HANDS, QUICK, SIGILS, ROLLED, LEVELS, STARTER, DAMAGE, WORN, LENT]
## The bytes of one lent staff in LENT (its number in 16 bits, its peg), and the highest peg there is.
const _LENT_BYTES: int = 3
const MAX_PEG: int = 255
const NO_PEG: int = -1
## The sections every loadout has; those past them are read only when its count says so.
const FIRST_SECTIONS: int = 4
## The bytes of one rolled staff's numbers past its number: its slots, then each other number of
## `_ROLLED_FLOATS` as a 64-bit float (exactly as rolled), then its name (its length and letters).
const _ROLLED_BYTES: int = 1 + 8 * 6 + 1
## The numbers ROLLED writes as 64-bit floats, in order: `StaffNumbers.FIELDS` as they were when it was
## made (its bytes never change; a number added since has a section of its own, as DAMAGE).
const _ROLLED_FLOATS: Array[StringName] = [&"max_mana", &"mana_regen", &"cooldown", &"wind_up", &"first_wait", &"spread"]
## The bytes of one rolled staff's damage in DAMAGE: its number (16 bits), its factor (a 64-bit float).
const _DAMAGE_BYTES: int = 2 + 8

## The limits, the writers' and the decoder's: bags, counted stacks in all bags together, copies
## in a stack, staffs owned, a staff's number, the slots of a staff (StaffBase's range), hands.
const MAX_BAGS: int = 8
const MAX_STACKS: int = 512
const MAX_COPIES: int = 0xffff
const MAX_STAFFS: int = 32
const MAX_NUMBER: int = 0xfffe
const MAX_CARDS: int = 64
const MAX_HANDS: int = 8
const QUICK_SLOTS: int = 4
## The most sigils one staff carries (the format's; SigilBase.MOST_A_STAFF is the game's).
const MAX_SIGILS: int = 8
## The most relic slots it says: the format's, not the game's (`SessionRules.MOST_RELIC_SLOTS` is a
## seat's wizard's most; a body no seat plays wears every relic it carries, "Foes wear all", the owner,
## 2026-12-07), so a loadout never loses a worn relic. The byte limit (MAX_BYTES) still bounds it.
const MAX_WORN: int = 64
## The most bytes one takes; a writer refuses what would pass it.
const MAX_BYTES: int = 16384
## A hand with no staff, as its bytes.
const _NO_STAFF_BYTES: int = 0xffff
## The bytes of an empty loadout: the section count, and each section's tag, length and count of none
## (LEVELS has two counts: its stacks' in 16 bits, its staffs'; STARTER an id's length of 0).
const _EMPTY_BYTES: int = 1 + 4 * 7 + 3 + 3 + 4
## The bytes of one stack's level in LEVELS: its bag's place, its place in the bag (16 bits), its level.
const _STACK_LEVEL_BYTES: int = 4

## The bags that hold something, by name, and beside each its stacks' ids (an `Array[StringName]`)
## and their copies (a PackedInt32Array).
var _bags: Array[StringName] = []
var _stack_ids: Array = []
var _stack_counts: Array = []
## Beside each bag's stacks: their levels (a PackedInt32Array; 1 for all but a card above the first).
var _stack_levels: Array = []
var _stacks: int = 0
## The staffs: each one's number, id and cards (an `Array[StringName]`).
var _numbers: PackedInt32Array = PackedInt32Array()
var _staff_ids: Array[StringName] = []
var _staff_cards: Array = []
## By hand: the number of the staff on it, or NO_STAFF.
var _hands: PackedInt32Array = PackedInt32Array()
## The staffs with sigils, by number, and beside each its sigil ids (an `Array[StringName]`).
var _sigil_numbers: PackedInt32Array = PackedInt32Array()
var _sigil_ids: Array = []
## By rolled staff: its number, and beside it its numbers (a `StaffNumbers`, never changed).
var _rolled_numbers: PackedInt32Array = PackedInt32Array()
var _rolled: Array[StaffNumbers] = []
## The staffs with a card above the first level, by number, and beside each its levels by slot.
var _level_numbers: PackedInt32Array = PackedInt32Array()
var _staff_levels: Array = []
## By quick-use slot: the bag and the id bound to it (`&""`: none).
var _quick_bags: Array[StringName] = [&"", &"", &"", &""]
var _quick_ids: Array[StringName] = [&"", &"", &"", &""]
## By relic slot, the relic worn there (`&""`: none): it says them from now on (`worn_said`). False,
## and nothing changes, for more than MAX_WORN slots, an id that is not a name, or a limit passed.
func set_worn(ids: Array[StringName]) -> bool:
	if ids.size() > MAX_WORN:
		return false
	for id: StringName in ids:
		if id != &"" and not _is_name(id):
			return false
	var more: int = _worn_bytes(ids, true) - _worn_bytes(_worn, _worn_said)
	if _size + more > MAX_BYTES:
		return false
	_size += more
	_worn = ids.duplicate()
	_worn_said = true
	return true


## By relic slot, the relic worn there (`&""`: none; a copy).
func worn() -> Array[StringName]:
	return _worn.duplicate()


## True when it says which relics are worn (`set_worn`); false for one written before them.
func worn_said() -> bool:
	return _worn_said


## The bytes of the WORN section of `ids`: none when not `said`, else its tag, length and count, and
## each id.
static func _worn_bytes(ids: Array[StringName], said: bool) -> int:
	if not said:
		return 0
	var total: int = 4
	for id: StringName in ids:
		total += _id_bytes(id)
	return total


## The starter build picked at the Armory (`&""`: none).
var _starter: StringName = &""
## By relic slot, the relic worn there (`&""`: none), and whether it says them at all (`worn_said`).
var _worn: Array[StringName] = []
var _worn_said: bool = false
## The staffs lent from the rack, by number, and beside each its peg.
var _lent_numbers: PackedInt32Array = PackedInt32Array()
var _lent_pegs: PackedInt32Array = PackedInt32Array()
## How many bytes it takes now (`size`).
var _size: int = _EMPTY_BYTES
## Where the last `decode_at` stopped reading (scratch).
var read_to: int = 0


# --- Writing ----------------------------------------------------------------------------

## Bag `bag` holds `copies` more of `id` at `level` (a card's, run loop RL6a), after what it holds.
## False, and nothing changes, when `bag` or `id` is not a name (or is empty), `copies` is not 1 to
## MAX_COPIES, `level` is not a card's (`CardLevels.FIRST` to `TOP`), or a limit is passed.
func add_stack(bag: StringName, id: StringName, copies: int, level: int = CardLevels.FIRST) -> bool:
	if not _is_name(bag) or not _is_name(id) or copies < 1 or copies > MAX_COPIES or _stacks >= MAX_STACKS:
		return false
	if level < CardLevels.FIRST or level > CardLevels.TOP:
		return false
	var at: int = _bags.find(bag)
	var more: int = _id_bytes(id) + 2 + (_STACK_LEVEL_BYTES if level > CardLevels.FIRST else 0)
	if at < 0:
		more += _id_bytes(bag) + 2
		if _bags.size() >= MAX_BAGS:
			return false
	if _size + more > MAX_BYTES:
		return false
	if at < 0:
		at = _bags.size()
		_bags.append(bag)
		var ids: Array[StringName] = []
		_stack_ids.append(ids)
		_stack_counts.append(PackedInt32Array())
		_stack_levels.append(PackedInt32Array())
	var held: Array[StringName] = _stack_ids[at]
	held.append(id)
	var counts: PackedInt32Array = _stack_counts[at]
	counts.append(copies)
	_stack_counts[at] = counts
	var levels: PackedInt32Array = _stack_levels[at]
	levels.append(level)
	_stack_levels[at] = levels
	_stacks += 1
	_size += more
	return true


## It owns the staff `id` under the number `number`, holding `cards` by slot (`&""` an empty
## slot), after the staffs it owns. False, and nothing changes, when the number is taken or out of
## range, `id` is not a name, a card is not an id, or a limit is passed.
func add_staff(number: int, id: StringName, cards: Array[StringName]) -> bool:
	if number < 0 or number > MAX_NUMBER or _numbers.has(number) or not _is_name(id):
		return false
	if _numbers.size() >= MAX_STAFFS or cards.size() > MAX_CARDS:
		return false
	var more: int = 2 + _id_bytes(id) + 1
	for card: StringName in cards:
		if not InputFrame.is_id(String(card)):
			return false
		more += _id_bytes(card)
	if _size + more > MAX_BYTES:
		return false
	_numbers.append(number)
	_staff_ids.append(id)
	_staff_cards.append(cards.duplicate())
	_size += more
	return true


## Staff `number`'s sigils are `ids` (staff-language L4). False, and nothing changes, when it owns
## no such staff, it has its sigils already, there are more than MAX_SIGILS, one is not an id, or it
## would pass MAX_BYTES. None: nothing to write.
func set_staff_sigils(number: int, ids: Array[StringName]) -> bool:
	if ids.is_empty():
		return true
	if not _numbers.has(number) or _sigil_numbers.has(number) or ids.size() > MAX_SIGILS:
		return false
	var more: int = 2 + 1
	for id: StringName in ids:
		if not _is_name(id):
			return false
		more += _id_bytes(id)
	if _size + more > MAX_BYTES:
		return false
	_sigil_numbers.append(number)
	_sigil_ids.append(ids.duplicate())
	_size += more
	return true


## Staff `number` was rolled with `numbers` (run loop RL5a). False, and nothing changes, when it owns
## no such staff, it has its numbers already, they are out of a staff's ranges or its name is not
## one (`StaffNumbers.problems`), its cards are more than their slots, or it would pass MAX_BYTES. None (a premade staff): nothing to write.
func set_staff_rolled(number: int, numbers: StaffNumbers) -> bool:
	if numbers == null:
		return true
	if not _numbers.has(number) or _rolled_numbers.has(number) or not numbers.problems().is_empty():
		return false
	# As a rolled staff's stack holds them: no more cards than its slots.
	if numbers.slots > MAX_CARDS or (_staff_cards[_numbers.find(number)] as Array).size() > numbers.slots:
		return false
	var more: int = 2 + _ROLLED_BYTES + numbers.name.length() + (_DAMAGE_BYTES if numbers.damage_mult != 1.0 else 0)
	if _size + more > MAX_BYTES:
		return false
	_rolled_numbers.append(number)
	_rolled.append(numbers)
	_size += more
	return true


## Staff `number`'s cards are at `levels` by slot (run loop RL6a). False, and nothing changes, when
## it owns no such staff, it has its levels already, there are more than its cards, a level is not a
## card's (`CardLevels.FIRST` to `TOP`), or it would pass MAX_BYTES. All at the first level: nothing to
## write.
func set_staff_levels(number: int, levels: PackedInt32Array) -> bool:
	if not CardLevels.any_above(levels):
		return true
	var at: int = _numbers.find(number)
	if at < 0 or _level_numbers.has(number) or levels.size() > (_staff_cards[at] as Array).size():
		return false
	for level: int in levels:
		if level < CardLevels.FIRST or level > CardLevels.TOP:
			return false
	var more: int = 2 + 1 + levels.size()
	if _size + more > MAX_BYTES:
		return false
	_level_numbers.append(number)
	_staff_levels.append(levels.duplicate())
	_size += more
	return true


## The levels of staff `number`'s cards by slot (a copy; empty when all are at the first level, or for a
## staff it does not own).
func staff_levels(number: int) -> PackedInt32Array:
	var at: int = _level_numbers.find(number)
	return (_staff_levels[at] as PackedInt32Array).duplicate() if at >= 0 else PackedInt32Array()


## The rolled numbers of staff `number`, or null for a premade staff or one it does not own.
func staff_rolled(number: int) -> StaffNumbers:
	var at: int = _rolled_numbers.find(number)
	return _rolled[at] if at >= 0 else null


## The sigil ids of staff `number` (none for a staff it does not own or without any).
func staff_sigils(number: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var at: int = _sigil_numbers.find(number)
	if at >= 0:
		out.assign(_sigil_ids[at])
	return out


## Staff `number` is lent from peg `peg` of the rack (kept staffs KS4). False, and nothing changes, when it owns no such
## staff, it is lent already, or says not what is worn (`set_worn` first), `peg` is none, or it would pass MAX_BYTES.
func set_staff_peg(number: int, peg: int) -> bool:
	if not _numbers.has(number) or _lent_numbers.has(number) or not _worn_said or peg < 0 or peg > MAX_PEG:
		return false
	var more: int = _LENT_BYTES + (4 if _lent_numbers.is_empty() else 0)
	if _size + more > MAX_BYTES:
		return false
	_lent_numbers.append(number)
	_lent_pegs.append(peg)
	_size += more
	return true


## The peg of the rack staff `number` is lent from, or NO_PEG.
func staff_peg(number: int) -> int:
	var at: int = _lent_numbers.find(number)
	return _lent_pegs[at] if at >= 0 else NO_PEG


## Its hands are `numbers`: by hand, the number of a staff it owns or NO_STAFF. False, and nothing
## changes, when there are more than MAX_HANDS, a number is no staff's, or one staff is on two.
func set_hands(numbers: PackedInt32Array) -> bool:
	if numbers.size() > MAX_HANDS:
		return false
	for at in numbers.size():
		var number: int = numbers[at]
		if number == NO_STAFF:
			continue
		if not _numbers.has(number) or numbers.find(number) != at:
			return false
	if _size + 2 * (numbers.size() - _hands.size()) > MAX_BYTES:
		return false
	_size += 2 * (numbers.size() - _hands.size())
	_hands = numbers.duplicate()
	return true


## Quick-use slot `slot` is bound to `id` of `bag` (both `&""`: to nothing). False, and nothing
## changes, for a slot past QUICK_SLOTS, a bag or id that is not a name (one without the other), or
## a limit passed.
func set_quick(slot: int, bag: StringName, id: StringName) -> bool:
	if slot < 0 or slot >= QUICK_SLOTS:
		return false
	var none: bool = bag == &"" and id == &""
	if not none and (not _is_name(bag) or not _is_name(id)):
		return false
	var more: int = (0 if none else 1 + _id_bytes(bag) + _id_bytes(id)) - _quick_bytes(slot)
	if _size + more > MAX_BYTES:
		return false
	_size += more
	_quick_bags[slot] = bag
	_quick_ids[slot] = id
	return true


## The seat picked the starter build `id` at the Armory (run loop RL8; `&""`: none). False, and
## nothing changes, when `id` is not a name, or a limit is passed.
func set_starter(id: StringName) -> bool:
	if id != &"" and not _is_name(id):
		return false
	var more: int = _id_bytes(id) - _id_bytes(_starter)
	if _size + more > MAX_BYTES:
		return false
	_size += more
	_starter = id
	return true


## The starter build picked at the Armory (`&""`: none).
func starter() -> StringName:
	return _starter


## True when it holds a pick at the Armory and nothing else: no stack, no staff, no hand and no
## quick-use binding (the hub seats such a seat with its own staffs and bag).
func only_starter() -> bool:
	return _starter != &"" and _holds_nothing()


func _quick_bytes(slot: int) -> int:
	return 0 if _quick_ids[slot] == &"" else 1 + _id_bytes(_quick_bags[slot]) + _id_bytes(_quick_ids[slot])


# --- Reading ----------------------------------------------------------------------------

## The bag of the item quick-use slot `slot` is bound to (`&""`: none).
func quick_bag(slot: int) -> StringName:
	return _quick_bags[slot] if slot >= 0 and slot < QUICK_SLOTS else &""


## The id of the item quick-use slot `slot` is bound to (`&""`: none).
func quick_id(slot: int) -> StringName:
	return _quick_ids[slot] if slot >= 0 and slot < QUICK_SLOTS else &""


## The bags that hold something counted, in the order they were first written.
func bags() -> Array[StringName]:
	return _bags.duplicate()


## The ids of bag `bag`'s stacks, in order (a copy; empty for a bag with none), and beside each
## its copies (`stack_counts`).
func stack_ids(bag: StringName) -> Array[StringName]:
	var at: int = _bags.find(bag)
	var out: Array[StringName] = []
	if at >= 0:
		out.assign(_stack_ids[at])
	return out


func stack_counts(bag: StringName) -> PackedInt32Array:
	var at: int = _bags.find(bag)
	return (_stack_counts[at] as PackedInt32Array).duplicate() if at >= 0 else PackedInt32Array()


## Beside `stack_ids`: each stack's level (run loop RL6a; 1 for all but a card above the first).
func stack_levels(bag: StringName) -> PackedInt32Array:
	var at: int = _bags.find(bag)
	return (_stack_levels[at] as PackedInt32Array).duplicate() if at >= 0 else PackedInt32Array()


## The numbers of the staffs it owns, in the order they were written.
func staff_numbers() -> PackedInt32Array:
	return _numbers.duplicate()


## The id of staff `number` (`&""` for a number it does not own).
func staff_id(number: int) -> StringName:
	var at: int = _numbers.find(number)
	return _staff_ids[at] if at >= 0 else &""


## The cards of staff `number` by slot (a copy; empty for a number it does not own).
func staff_cards(number: int) -> Array[StringName]:
	var at: int = _numbers.find(number)
	var out: Array[StringName] = []
	if at >= 0:
		out.assign(_staff_cards[at])
	return out


## By hand: the number of the staff on it, or NO_STAFF (a copy).
func hands() -> PackedInt32Array:
	return _hands.duplicate()


## The hand staff `number` is on, or -1 (in the staff bag, or not owned).
func hand_of(number: int) -> int:
	return _hands.find(number) if number != NO_STAFF else -1


## True when it holds nothing: no stack, no staff, no hand, no quick-use binding and no pick.
func is_empty() -> bool:
	return _starter == &"" and _holds_nothing()


func _holds_nothing() -> bool:
	return _bags.is_empty() and _numbers.is_empty() and _hands.is_empty() and _quick_ids == [&"", &"", &"", &""]


## How many bytes it takes (`encode_into`): never more than MAX_BYTES.
func size() -> int:
	return _size


func copy() -> PlayerLoadout:
	var made := PlayerLoadout.new()
	for at in _bags.size():
		var ids: Array[StringName] = []
		ids.assign(_stack_ids[at])
		made._bags.append(_bags[at])
		made._stack_ids.append(ids)
		made._stack_counts.append((_stack_counts[at] as PackedInt32Array).duplicate())
		made._stack_levels.append((_stack_levels[at] as PackedInt32Array).duplicate())
	made._stacks = _stacks
	made._numbers = _numbers.duplicate()
	made._staff_ids = _staff_ids.duplicate()
	for cards: Array[StringName] in _staff_cards:
		made._staff_cards.append(cards.duplicate())
	made._hands = _hands.duplicate()
	made._sigil_numbers = _sigil_numbers.duplicate()
	for ids: Array[StringName] in _sigil_ids:
		made._sigil_ids.append(ids.duplicate())
	made._rolled_numbers = _rolled_numbers.duplicate()
	made._rolled = _rolled.duplicate()
	made._level_numbers = _level_numbers.duplicate()
	for levels: PackedInt32Array in _staff_levels:
		made._staff_levels.append(levels.duplicate())
	made._quick_bags = _quick_bags.duplicate()
	made._quick_ids = _quick_ids.duplicate()
	made._starter = _starter
	made._worn = _worn.duplicate()
	made._worn_said = _worn_said
	made._lent_numbers = _lent_numbers.duplicate()
	made._lent_pegs = _lent_pegs.duplicate()
	made._size = _size
	return made


## True when `other` holds the same, in the same order (its bytes are the same).
func equals(other: PlayerLoadout) -> bool:
	if other == null:
		return false
	var mine := PackedByteArray()
	var theirs := PackedByteArray()
	encode_into(mine)
	other.encode_into(theirs)
	return mine == theirs


# --- The bytes --------------------------------------------------------------------------

## Append it to `out` (`size()` bytes): the section count, then each of SECTIONS as its tag, its
## payload's length (16 bits) and its payload.
## - BAGS: the bag count, then each bag's name, its stack count (16 bits) and each stack's id and
##   copies (16 bits).
## - STAFFS: the staff count, then each staff's number (16 bits), its id, its card count and each
##   card's id (an id is its length and its letters; length 0 an empty slot).
## - HANDS: the hand count, then each hand's staff number (16 bits; 0xffff for none).
## - QUICK: the count of bound slots, then each one's slot, its bag's name and its item's id.
## - SIGILS: the count of staffs with sigils, then each one's number (16 bits), its sigil count and ids.
## - ROLLED: the count of rolled staffs, then each one's number (16 bits), its slots, its other numbers
##   (`_ROLLED_FLOATS` in order, each a 64-bit float) and its name (its length and letters).
## - LEVELS: the count of counted stacks above the first level (16 bits), then each one's bag (its place
##   among this loadout's bags, as BAGS writes them), its place in that bag (16 bits) and its level; then the count of staffs with a card
##   above the first level, then each one's number (16 bits), its level count and each level.
## - STARTER: the Armory's pick, an id (length 0: none).
## - DAMAGE: the count of rolled staffs whose damage factor is not 1, then each one's number (16 bits)
##   and its factor (a 64-bit float).
## - WORN (only when said, `worn_said`: else the count says one section fewer): the relic slots' count,
##   then each slot's relic id (length 0: none).
## - LENT (only with one): the count of staffs lent from the rack, then each one's number (16 bits) and peg.
func encode_into(out: PackedByteArray) -> void:
	var left_out: int = (1 if _lent_numbers.is_empty() else 0) + (0 if _worn_said else 1)
	var written: PackedByteArray = SECTIONS.slice(0, SECTIONS.size() - left_out)
	out.append(written.size())
	for tag in written:
		out.append(tag)
		var length_at: int = out.size()
		out.resize(length_at + 2)
		match tag:
			BAGS:
				out.append(_bags.size())
				for at in _bags.size():
					_encode_id(out, _bags[at])
					var ids: Array[StringName] = _stack_ids[at]
					var counts: PackedInt32Array = _stack_counts[at]
					_encode_u16(out, ids.size())
					for stack in ids.size():
						_encode_id(out, ids[stack])
						_encode_u16(out, counts[stack])
			STAFFS:
				out.append(_numbers.size())
				for at in _numbers.size():
					_encode_u16(out, _numbers[at])
					_encode_id(out, _staff_ids[at])
					var cards: Array[StringName] = _staff_cards[at]
					out.append(cards.size())
					for card: StringName in cards:
						_encode_id(out, card)
			HANDS:
				out.append(_hands.size())
				for number in _hands:
					_encode_u16(out, _NO_STAFF_BYTES if number == NO_STAFF else number)
			QUICK:
				var bound: int = 0
				for slot in QUICK_SLOTS:
					if _quick_ids[slot] != &"":
						bound += 1
				out.append(bound)
				for slot in QUICK_SLOTS:
					if _quick_ids[slot] != &"":
						out.append(slot)
						_encode_id(out, _quick_bags[slot])
						_encode_id(out, _quick_ids[slot])
			SIGILS:
				out.append(_sigil_numbers.size())
				for at in _sigil_numbers.size():
					_encode_u16(out, _sigil_numbers[at])
					var ids: Array[StringName] = _sigil_ids[at]
					out.append(ids.size())
					for id: StringName in ids:
						_encode_id(out, id)
			ROLLED:
				out.append(_rolled_numbers.size())
				for at in _rolled_numbers.size():
					_encode_u16(out, _rolled_numbers[at])
					var numbers: StaffNumbers = _rolled[at]
					out.append(numbers.slots)
					for field: StringName in _ROLLED_FLOATS:
						var place: int = out.size()
						out.resize(place + 8)
						out.encode_double(place, numbers.value_of(field))
					var text: PackedByteArray = numbers.name.to_ascii_buffer()
					out.append(text.size())
					out.append_array(text)
			LEVELS:
				var above: int = 0
				for levels: PackedInt32Array in _stack_levels:
					for level: int in levels:
						if level > CardLevels.FIRST:
							above += 1
				_encode_u16(out, above)
				for bag_at in _stack_levels.size():
					var levels: PackedInt32Array = _stack_levels[bag_at]
					for stack in levels.size():
						if levels[stack] > CardLevels.FIRST:
							out.append(bag_at)
							_encode_u16(out, stack)
							out.append(levels[stack])
				out.append(_level_numbers.size())
				for at in _level_numbers.size():
					_encode_u16(out, _level_numbers[at])
					var levels: PackedInt32Array = _staff_levels[at]
					out.append(levels.size())
					for level: int in levels:
						out.append(level)
			STARTER:
				_encode_id(out, _starter)
			DAMAGE:
				var dealt: int = 0
				for numbers: StaffNumbers in _rolled:
					if numbers.damage_mult != 1.0:
						dealt += 1
				out.append(dealt)
				for at in _rolled.size():
					var rolled: StaffNumbers = _rolled[at]
					if rolled.damage_mult != 1.0:
						_encode_u16(out, _rolled_numbers[at])
						var place: int = out.size()
						out.resize(place + 8)
						out.encode_double(place, rolled.damage_mult)
			WORN:
				out.append(_worn.size())
				for id: StringName in _worn:
					_encode_id(out, id)
			LENT:
				out.append(_lent_numbers.size())
				for at in _lent_numbers.size():
					_encode_u16(out, _lent_numbers[at])
					out.append(_lent_pegs[at])
		out.encode_u16(length_at, out.size() - length_at - 2)


## Read it from `bytes` at `at`: "" when it is one whole valid loadout (it then ends at `read_to`),
## else why not (and nothing is changed).
func decode_at(bytes: PackedByteArray, at: int) -> String:
	var read := PlayerLoadout.new()
	var problem: String = read._read(bytes, at)
	if problem != "":
		return problem
	_bags = read._bags
	_stack_ids = read._stack_ids
	_stack_counts = read._stack_counts
	_stack_levels = read._stack_levels
	_stacks = read._stacks
	_numbers = read._numbers
	_staff_ids = read._staff_ids
	_staff_cards = read._staff_cards
	_hands = read._hands
	_sigil_numbers = read._sigil_numbers
	_sigil_ids = read._sigil_ids
	_rolled_numbers = read._rolled_numbers
	_rolled = read._rolled
	_level_numbers = read._level_numbers
	_staff_levels = read._staff_levels
	_quick_bags = read._quick_bags
	_quick_ids = read._quick_ids
	_starter = read._starter
	_worn = read._worn
	_worn_said = read._worn_said
	_lent_numbers = read._lent_numbers
	_lent_pegs = read._lent_pegs
	_size = read._size
	read_to = read.read_to
	return ""


## Fill this fresh loadout from `bytes` at `at`, through the writers (so their limits are the
## decoder's): "" when it is whole and valid, else why not.
func _read(bytes: PackedByteArray, at: int) -> String:
	if at < 0 or at >= bytes.size():
		return "the loadout is cut short"
	var sections: int = bytes[at]
	if sections < FIRST_SECTIONS or sections > SECTIONS.size():
		return "%d sections, not %d to %d" % [sections, FIRST_SECTIONS, SECTIONS.size()]
	at += 1
	for tag in SECTIONS.slice(0, sections):
		if at + 3 > bytes.size():
			return "section %d is cut short" % tag
		if bytes[at] != tag:
			return "section %d where section %d belongs" % [bytes[at], tag] if SECTIONS.has(bytes[at]) else "a section it does not know (%d)" % bytes[at]
		var end: int = at + 3 + bytes.decode_u16(at + 1)
		if end > bytes.size():
			return "section %d is cut short" % tag
		at += 3
		var problem: String = ""
		match tag:
			BAGS:
				problem = _read_bags(bytes, at, end)
			STAFFS:
				problem = _read_staffs(bytes, at, end)
			HANDS:
				problem = _read_hands(bytes, at, end)
			QUICK:
				problem = _read_quick(bytes, at, end)
			SIGILS:
				problem = _read_sigils(bytes, at, end)
			ROLLED:
				problem = _read_rolled(bytes, at, end)
			LEVELS:
				problem = _read_levels(bytes, at, end)
			STARTER:
				problem = _read_starter(bytes, at, end)
			DAMAGE:
				problem = _read_damage(bytes, at, end)
			WORN:
				problem = _read_worn(bytes, at, end)
			LENT:
				problem = _read_lent(bytes, at, end)
		if problem != "":
			return problem
		if read_to != end:
			return "section %d: %d bytes left over" % [tag, end - read_to]
		at = end
	read_to = at
	return ""


## The BAGS section's payload, `bytes[at:end]`: "" when read (to `read_to`), else why not.
func _read_bags(bytes: PackedByteArray, at: int, end: int) -> String:
	if at >= end:
		return "the bags are cut short"
	var count: int = bytes[at]
	at += 1
	for bag_at in count:
		var bag: Array = _decode_id(bytes, at, end)
		if bag.is_empty() or (bag[1] as int) + 2 > end:
			return "bag %d is cut short or its name is not an id" % bag_at
		if _bags.has(bag[0]):
			return "the bag %s twice" % bag[0]
		at = bag[1]
		var stacks: int = bytes.decode_u16(at)
		at += 2
		if stacks < 1:
			return "the bag %s holds nothing" % bag[0]
		for stack in stacks:
			var id: Array = _decode_id(bytes, at, end)
			if id.is_empty() or (id[1] as int) + 2 > end:
				return "the bag %s is cut short or holds what is not an id" % bag[0]
			at = (id[1] as int) + 2
			if not add_stack(bag[0], id[0], bytes.decode_u16(at - 2)):
				return "the bag %s: %d of '%s' is past a limit" % [bag[0], bytes.decode_u16(at - 2), id[0]]
	read_to = at
	return ""


## The STAFFS section's payload, as `_read_bags`.
func _read_staffs(bytes: PackedByteArray, at: int, end: int) -> String:
	if at >= end:
		return "the staffs are cut short"
	var count: int = bytes[at]
	at += 1
	for staff in count:
		if at + 2 > end:
			return "staff %d is cut short" % staff
		var number: int = bytes.decode_u16(at)
		var id: Array = _decode_id(bytes, at + 2, end)
		if id.is_empty() or (id[1] as int) >= end:
			return "staff %d is cut short or is not an id" % staff
		at = id[1]
		var slots: int = bytes[at]
		at += 1
		var cards: Array[StringName] = []
		for slot in slots:
			var card: Array = _decode_id(bytes, at, end)
			if card.is_empty():
				return "staff %d is cut short or holds a card that is not an id" % staff
			cards.append(card[0])
			at = card[1]
		if not add_staff(number, id[0], cards):
			return "staff %d (number %d, '%s', %d cards) is past a limit or numbered twice" % [staff, number, id[0], slots]
	read_to = at
	return ""


## The SIGILS section's payload, as `_read_bags`: each staff it names must be one of its staffs.
func _read_sigils(bytes: PackedByteArray, at: int, end: int) -> String:
	if at >= end:
		return "the sigils are cut short"
	var count: int = bytes[at]
	at += 1
	for staff in count:
		if at + 3 > end:
			return "the sigils of staff %d are cut short" % staff
		var number: int = bytes.decode_u16(at)
		var many: int = bytes[at + 2]
		at += 3
		var ids: Array[StringName] = []
		for one in many:
			var id: Array = _decode_id(bytes, at, end)
			if id.is_empty():
				return "the sigils of staff %d are cut short or not ids" % number
			ids.append(id[0])
			at = id[1]
		if ids.is_empty() or not set_staff_sigils(number, ids):
			return "the sigils of staff %d are none, past a limit, given twice or of a staff it does not own" % number
	read_to = at
	return ""


## The ROLLED section's payload, as `_read_bags`: each staff it names must be one of its staffs, its
## numbers within a staff's ranges and its name letters and spaces (`StaffNumbers.problems`).
func _read_rolled(bytes: PackedByteArray, at: int, end: int) -> String:
	if at >= end:
		return "the rolled staffs are cut short"
	var count: int = bytes[at]
	at += 1
	for staff in count:
		if at + 2 + _ROLLED_BYTES > end:
			return "rolled staff %d is cut short" % staff
		var number: int = bytes.decode_u16(at)
		var numbers := StaffNumbers.new()
		numbers.slots = bytes[at + 2]
		var place: int = at + 3
		for field: StringName in _ROLLED_FLOATS:
			numbers.set(field, bytes.decode_double(place))
			place += 8
		var length: int = bytes[place]
		if length > StaffNumbers.MOST_NAME or place + 1 + length > end:
			return "the name of rolled staff %d is cut short or too long" % number
		var text: PackedByteArray = bytes.slice(place + 1, place + 1 + length)
		for byte in text:
			# Letters and spaces only, checked before it is read as text.
			if not ((byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte == 32):
				return "the name of rolled staff %d is not letters and spaces" % number
		numbers.name = text.get_string_from_ascii()
		at = place + 1 + length
		if not set_staff_rolled(number, numbers):
			return "the numbers of staff %d are out of range, given twice or of a staff it does not own" % number
	read_to = at
	return ""


## The LEVELS section's payload, as `_read_bags`: each stack it names must be one of its stacks, at the
## first level till then, each staff one of its staffs; every level above the first, at most TOP.
func _read_levels(bytes: PackedByteArray, at: int, end: int) -> String:
	if at + 2 > end:
		return "the levels are cut short"
	var stacks: int = bytes.decode_u16(at)
	at += 2
	for each in stacks:
		if at + _STACK_LEVEL_BYTES > end:
			return "stack level %d is cut short" % each
		var bag_at: int = bytes[at]
		var stack: int = bytes.decode_u16(at + 1)
		var level: int = bytes[at + 3]
		at += _STACK_LEVEL_BYTES
		if bag_at >= _stack_levels.size() or stack >= (_stack_levels[bag_at] as PackedInt32Array).size():
			return "stack level %d names a stack it does not hold" % each
		var levels: PackedInt32Array = _stack_levels[bag_at]
		if levels[stack] != CardLevels.FIRST or level <= CardLevels.FIRST or level > CardLevels.TOP:
			return "stack level %d is given twice or is %d" % [each, level]
		if _size + _STACK_LEVEL_BYTES > MAX_BYTES:
			return "stack level %d is past a limit" % each
		levels[stack] = level
		_stack_levels[bag_at] = levels
		_size += _STACK_LEVEL_BYTES
	if at >= end:
		return "the staffs' levels are cut short"
	var staffs: int = bytes[at]
	at += 1
	for each in staffs:
		if at + 3 > end:
			return "the levels of staff %d are cut short" % each
		var number: int = bytes.decode_u16(at)
		var many: int = bytes[at + 2]
		at += 3
		if at + many > end:
			return "the levels of staff %d are cut short" % number
		var levels := PackedInt32Array()
		for slot in many:
			levels.append(bytes[at + slot])
		at += many
		if not CardLevels.any_above(levels) or not set_staff_levels(number, levels):
			return "the levels of staff %d are none above the first, out of range, given twice or of a staff it does not own" % number
	read_to = at
	return ""


## The DAMAGE section's payload, as `_read_bags`: each staff it names must be one of its rolled staffs,
## named once, its factor not 1 and within a staff's range (`StaffNumbers.problems`). The ROLLED
## section read it as 1; it is made again with its factor (its numbers are never changed).
func _read_damage(bytes: PackedByteArray, at: int, end: int) -> String:
	if at >= end:
		return "the rolled staffs' damage is cut short"
	var count: int = bytes[at]
	at += 1
	if at + _DAMAGE_BYTES * count > end:
		return "the rolled staffs' damage is cut short"
	for staff in count:
		var number: int = bytes.decode_u16(at)
		var mult: float = bytes.decode_double(at + 2)
		at += _DAMAGE_BYTES
		var place: int = _rolled_numbers.find(number)
		var rolled: StaffNumbers = _rolled[place] if place >= 0 else null
		if rolled == null or rolled.damage_mult != 1.0 or mult == 1.0:
			return "the damage of staff %d is of no rolled staff, given twice or 1" % number
		var dealt: StaffNumbers = rolled.with_damage(mult)
		if not dealt.problems().is_empty() or _size + _DAMAGE_BYTES > MAX_BYTES:
			return "the damage of staff %d is out of range" % number
		_rolled[place] = dealt
		_size += _DAMAGE_BYTES
	read_to = at
	return ""


## The STARTER section's payload, as `_read_bags`.
func _read_starter(bytes: PackedByteArray, at: int, end: int) -> String:
	var id: Array = _decode_id(bytes, at, end)
	if id.is_empty() or not set_starter(id[0]):
		return "the Armory's pick is cut short or not an id"
	read_to = id[1]
	return ""


## The WORN section's payload, as `_read_bags`.
func _read_worn(bytes: PackedByteArray, at: int, end: int) -> String:
	if at >= end:
		return "the worn relics are cut short"
	var count: int = bytes[at]
	at += 1
	var ids: Array[StringName] = []
	for slot in count:
		var id: Array = _decode_id(bytes, at, end)
		if id.is_empty():
			return "relic slot %d is cut short or not an id" % slot
		ids.append(id[0])
		at = id[1]
	if not set_worn(ids):
		return "%d relic slots, or one past a limit" % count
	read_to = at
	return ""


## The LENT section's payload, as `_read_bags`.
func _read_lent(bytes: PackedByteArray, at: int, end: int) -> String:
	if at >= end or bytes[at] == 0 or at + 1 + bytes[at] * _LENT_BYTES > end:
		return "the lent staffs are cut short, or none"
	var count: int = bytes[at]
	at += 1
	for _staff in count:
		if not set_staff_peg(bytes.decode_u16(at), bytes[at + 2]):
			return "staff %d is none to lend, or lent twice" % bytes.decode_u16(at)
		at += _LENT_BYTES
	read_to = at
	return ""


## The HANDS section's payload, as `_read_bags`.
func _read_hands(bytes: PackedByteArray, at: int, end: int) -> String:
	if at >= end:
		return "the hands are cut short"
	var count: int = bytes[at]
	at += 1
	if at + 2 * count > end:
		return "the hands are cut short"
	var numbers := PackedInt32Array()
	for hand in count:
		var number: int = bytes.decode_u16(at + 2 * hand)
		numbers.append(NO_STAFF if number == _NO_STAFF_BYTES else number)
	if not set_hands(numbers):
		return "the hands %s hold a staff it does not own, or one twice" % numbers
	read_to = at + 2 * count
	return ""


## The QUICK section's payload, as `_read_bags`.
func _read_quick(bytes: PackedByteArray, at: int, end: int) -> String:
	if at >= end:
		return "the quick-use slots are cut short"
	var count: int = bytes[at]
	at += 1
	if count > QUICK_SLOTS:
		return "%d quick-use slots, more than %d" % [count, QUICK_SLOTS]
	var last: int = -1
	for each in count:
		if at >= end:
			return "quick-use binding %d is cut short" % each
		var slot: int = bytes[at]
		var bag: Array = _decode_id(bytes, at + 1, end)
		var id: Array = [] if bag.is_empty() else _decode_id(bytes, bag[1], end)
		if id.is_empty():
			return "quick-use binding %d is cut short or is not an id" % each
		# As the writer writes them: each slot once, in order, a name and an id, no item on two slots.
		if slot >= QUICK_SLOTS or slot <= last or not _is_name(bag[0]) or not _is_name(id[0]):
			return "quick-use slot %d is out of range or order, or not a name" % slot
		for other in QUICK_SLOTS:
			if _quick_ids[other] == id[0] and _quick_bags[other] == bag[0]:
				return "quick-use slots %d and %d hold one item" % [other, slot]
		if not set_quick(slot, bag[0], id[0]):
			return "quick-use slot %d is past a limit" % slot
		last = slot
		at = id[1]
	read_to = at
	return ""


# --- Inside -----------------------------------------------------------------------------

## True for a name: an id that is not empty.
static func _is_name(id: StringName) -> bool:
	return id != &"" and InputFrame.is_id(String(id))


static func _id_bytes(id: StringName) -> int:
	return 1 + String(id).length()


static func _encode_id(out: PackedByteArray, id: StringName) -> void:
	var text: PackedByteArray = String(id).to_ascii_buffer()
	out.append(text.size())
	out.append_array(text)


static func _encode_u16(out: PackedByteArray, value: int) -> void:
	var at: int = out.size()
	out.resize(at + 2)
	out.encode_u16(at, value)


## The id at `at` in `bytes[:end]` and where the next value starts, or [] when there is no valid
## id there (cut short, too long, or a byte that is not a letter, a digit or `_`).
static func _decode_id(bytes: PackedByteArray, at: int, end: int) -> Array:
	if at >= end:
		return []
	var length: int = bytes[at]
	if length > InputFrame.MAX_TEXT or at + 1 + length > end:
		return []
	var raw: PackedByteArray = bytes.slice(at + 1, at + 1 + length)
	for byte in raw:
		var ok: bool = (byte >= 97 and byte <= 122) or (byte >= 65 and byte <= 90) or (byte >= 48 and byte <= 57) or byte == 95
		if not ok:
			return []
	return [StringName(raw.get_string_from_ascii()), at + 1 + length]


func _to_string() -> String:
	var parts := PackedStringArray()
	for at in _bags.size():
		parts.append("%s %s x%s" % [_bags[at], _stack_ids[at], _stack_counts[at]])
	for at in _numbers.size():
		parts.append("staff %d %s %s" % [_numbers[at], _staff_ids[at], _staff_cards[at]])
	return "PlayerLoadout(%s, hands %s, quick %s %s, starter %s, worn %s)" % [", ".join(parts), _hands, _quick_bags, _quick_ids, _starter, _worn if _worn_said else "unsaid"]
