class_name KeptStaff
extends RefCounted
## A staff kept between runs (kept staffs KS1, docs/milestones/kept-staffs.md): what the save's rack holds of
## one that was sent home, and what a run is told of it (`RunMeta.rack`). Its look by id, its numbers as they
## are now and as it was found, its sigils and what was spent on it; never its cards.
##
## **Made once:** every field is set as it is made (`of`, or read) and never changed after; a grown staff is a
## new one. The save keeps it as a record (`to_record`, `of_record`), a run's start as bytes (`RunMeta`).

## Never changed after it is made (core/sim/README.md, "Made once, or waiting").
const FROZEN: bool = true
## A saved run and the save keep (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"id", &"numbers", &"found", &"spent", &"sigils", &"run_seed", &"twin", &"wood", &"place_prices", &"rolls", &"burned"]
## The most that may have been spent on one.
const MAX_SPENT: int = (1 << 28) - 1
## The most `twin` may be, a byte.
const MAX_TWIN: int = 255
## The most `rolls` may be.
const MAX_ROLLS: int = (1 << 28) - 1

## Its staff's id (content: its look and how it casts).
var id: StringName = &""
## Its numbers and name now, and as it was found (null: it never grew).
var numbers: StaffNumbers = null
var found: StaffNumbers = null
## The Heartwood spent on it, which is given back when it is taken down.
var spent: int = 0
## Its sigils, in the order put on.
var sigils: Array[StringName] = []
## The seed of the run it was found in, and how many just like it that run had sent home before it (two of one
## premade staff are alike in all else): with its look and found numbers, what tells it from any other (`is_from`).
var run_seed: int = 0
var twin: int = 0
## What the wood remembers (docs/milestones/staffsmith.md, "The wood remembers"): the card of each place ever built into
## it, the open ones' first (`numbers.built_in`), then those of places taken out again. So a place built anew holds the
## card it held, and taking one out is no way to another card.
var wood: Array[StringName] = []
## What each open place cost, which taking it out gives back whatever it costs by then.
var place_prices: PackedInt32Array = PackedInt32Array()
## How many cards were drawn for it: which draw of its own is the next (`Staffsmith.drawn`).
var rolls: int = 0
## The Heartwood paid for other cards, which is never given back.
var burned: int = 0


## The staff `stack` sent home from the run of seed `from_run`, after `twins` just like it (`is_like`); null for what is
## no staff.
static func of(stack: ItemStack, from_run: int, twins: int = 0) -> KeptStaff:
	if stack == null or stack.staff == null:
		return null
	var made := KeptStaff.new()
	made.id = stack.staff.id
	made.numbers = stack.numbers()
	if not made.numbers.built_in.is_empty():
		# As it is found a staff has no place of the Staffsmith's: what another save paid for is not this one's.
		made.numbers = made.numbers.with_built_in([])
	made.sigils = stack.sigils.duplicate()
	made.run_seed = from_run
	made.twin = twins
	return made


## The staff `staff` as a boss's fall hangs it on the rack (`StaffBase.home_from`): of no run, so there is one of it.
static func given(staff: StaffBase) -> KeptStaff:
	return of(ItemStack.of_staff(staff), 0)


## Whether it was given so, not sent home: it has a hook of its own, and never comes down for another.
func is_given() -> bool:
	return run_seed == 0


## Its numbers as it was found.
func found_numbers() -> StaffNumbers:
	return found if found != null else numbers


## Whether it is the staff `other` was, whatever either became since: a run played again from before one was sent
## home has it twice, and this says so.
func is_from(other: KeptStaff) -> bool:
	return is_like(other) and other.twin == twin


## Whether it was found in the same run as `other` with the same look and numbers: the same one, or its twin.
func is_like(other: KeptStaff) -> bool:
	return other != null and other.run_seed == run_seed and other.id == id and other.found_numbers().same_as(found_numbers())


## It with `value` for its number `field`, `price` more spent on it (kept staffs KS6): a new one.
func grown(field: StringName, value: float, price: int) -> KeptStaff:
	var made: KeptStaff = _again()
	made.numbers = numbers.with_value(field, value)
	made.found = found_numbers()
	made.spent = spent + price
	made.place_prices = place_prices.duplicate()
	return made


## How many places for cards it has open.
func places() -> int:
	return numbers.built_in.size()


## The card the next place held when it was taken out; empty for one it never had.
func remembered() -> StringName:
	return wood[places()] if places() < wood.size() else &""


## It with one more place for a card, holding `card`, `price` more spent on it: a new one. A card the wood does not
## remember there was drawn.
func opened(card: StringName, price: int) -> KeptStaff:
	var at: int = places()
	var made: KeptStaff = _again()
	if at >= made.wood.size():
		made.wood.append(card)
		made.rolls += 1
	elif made.wood[at] != card:
		made.wood[at] = card
		made.rolls += 1
	made.place_prices = place_prices.duplicate()
	made.place_prices.append(price)
	return _holding(made, at + 1, spent + price)


## It with `card`, drawn, in place `at`, for a `price` that never comes back: a new one.
func redrawn(at: int, card: StringName, price: int) -> KeptStaff:
	var made: KeptStaff = _again()
	made.wood[at] = card
	made.rolls += 1
	made.burned += price
	made.place_prices = place_prices.duplicate()
	return _holding(made, places(), spent)


## It with its last place taken out, and what that cost given back: a new one.
func closed() -> KeptStaff:
	var made: KeptStaff = _again()
	made.place_prices = place_prices.slice(0, places() - 1)
	return _holding(made, places() - 1, spent - place_prices[-1])


## `made`, this staff's next, with its first `open` places open and `now` spent on it.
func _holding(made: KeptStaff, open: int, now: int) -> KeptStaff:
	made.numbers = numbers.with_built_in(made.wood.slice(0, open))
	made.found = found_numbers()
	made.spent = now
	return made


## All the Heartwood that ever went into it and is not back: what a change of it costs is the difference of two.
func paid() -> int:
	return spent + burned


## It as it was found, nothing spent on it: a new one. Its places are closed; the wood remembers their cards.
func as_found() -> KeptStaff:
	var made: KeptStaff = _again()
	made.numbers = found_numbers()
	return made


## It with what `staff`, the same one elsewhere, was grown to or undone: a new one that keeps its own sigils and the
## built-in cards `staff` has an empty place for (a run's has none its content does not know; the save's keeps them).
func grown_as(staff: KeptStaff) -> KeptStaff:
	var made: KeptStaff = _again()
	made.found = staff.found
	made.spent = staff.spent
	made.place_prices = staff.place_prices.duplicate()
	made.wood = staff.wood.duplicate()
	for at in mini(wood.size(), made.wood.size()):
		if made.wood[at] == &"":
			made.wood[at] = wood[at]
	made.numbers = staff.numbers.with_built_in(made.wood.slice(0, staff.places()))
	made.rolls = staff.rolls
	made.burned = staff.burned
	return made


## It with only these of its sigils, and its wood's cards as `of_wood` (as many): a new one (`RunMeta.known_in`).
func known(of_sigils: Array[StringName], of_wood: Array[StringName]) -> KeptStaff:
	var made: KeptStaff = _again()
	made.sigils = of_sigils
	made.wood = of_wood
	made.numbers = numbers.with_built_in(of_wood.slice(0, places()))
	made.found = found
	made.spent = spent
	made.place_prices = place_prices.duplicate()
	return made


## A new one of the same staff with the same sigils and wood, its numbers not set.
func _again() -> KeptStaff:
	var made := KeptStaff.new()
	made.id = id
	made.sigils = sigils.duplicate()
	made.run_seed = run_seed
	made.twin = twin
	made.wood = wood.duplicate()
	made.rolls = rolls
	made.burned = burned
	return made


func equals(other: KeptStaff) -> bool:
	return is_from(other) and other.numbers.same_as(numbers) and other.spent == spent and other.sigils == sigils and \
			other.wood == wood and other.place_prices == place_prices and other.rolls == rolls and other.burned == burned


## It as a run holds it, lent from peg `peg` of the rack, on the look `base` (its id's): exactly as it was left, its pool
## full and with no card.
func to_stack(base: StaffBase, peg: int) -> ItemStack:
	var made := ItemStack.of_rolled(base, numbers)
	made.sigils = sigils.duplicate()
	made.peg = peg
	return made


## It as plain values for the save (`RunKeep`, exact to the bit).
func to_record() -> Dictionary:
	return RunKeep.write(self)


## The staff a record says, its ids renamed by `renamed` (`SaveMeta.RENAMED`), or null for a record that is none.
static func of_record(record: Variant, renamed: Dictionary[StringName, StringName]) -> KeptStaff:
	var made := KeptStaff.new()
	if RunKeep.read(record, made, "staff") != "":
		return null
	made.id = renamed.get(made.id, made.id)
	for at in made.sigils.size():
		made.sigils[at] = renamed.get(made.sigils[at], made.sigils[at])
	for list: Array[StringName] in [made.wood, made.numbers.built_in]:
		for at in list.size():
			list[at] = renamed.get(list[at], list[at])
	return made


## A blank object for `RunKeep` to read a member into.
func saved_blank(_member: StringName) -> Object:
	return StaffNumbers.new()


## What is wrong with it, or "".
func saved_problem() -> String:
	if not RunKeep.is_id(String(id)):
		return "no staff's id"
	if numbers == null:
		return "a staff of no numbers"
	for held: StaffNumbers in [numbers, found]:
		if held != null and held.saved_problem() != "":
			return held.saved_problem()
	if spent < 0 or spent > MAX_SPENT:
		return "%d spent on it" % spent
	if twin < 0 or twin > MAX_TWIN:
		return "twin %d" % twin
	if rolls < 0 or rolls > MAX_ROLLS or burned < 0 or burned > MAX_SPENT:
		return "%d cards drawn for %d" % [rolls, burned]
	if wood.size() > StaffNumbers.MOST_BUILT_IN or wood.slice(0, places()) != numbers.built_in:
		return "a card in a place the wood does not remember"
	if not found_numbers().built_in.is_empty():
		return "a staff found with a place of the Staffsmith's"
	var placed: int = 0
	for price: int in place_prices:
		if price < 0 or price > MAX_SPENT:
			return "a place for %d" % price
		placed += price
	if place_prices.size() != places() or placed > spent:
		return "%d places for %d of %d spent" % [place_prices.size(), placed, spent]
	if wood.any(func(card: StringName) -> bool: return card != &"" and not RunKeep.is_id(String(card))):
		return "a built-in card that is none"
	if sigils.size() > SigilBase.MOST_A_STAFF:
		return "%d sigils" % sigils.size()
	for at in sigils.size():
		if not RunKeep.is_id(String(sigils[at])) or sigils.find(sigils[at]) != at:
			return "a sigil that is none, or twice"
	return ""


func _to_string() -> String:
	return "KeptStaff(%s, %s, spent %d, sigils %s, run %d, twin %d, wood %s, %d drawn for %d)" % [id, numbers, spent, sigils, run_seed, twin, wood, rolls, burned]
