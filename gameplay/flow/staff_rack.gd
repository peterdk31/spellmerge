class_name StaffRack
extends RefCounted
## The hub's rack (kept staffs KS4, docs/milestones/kept-staffs.md): the staffs the save keeps (`RunMeta.rack`, a peg
## each), and who takes one along. Flow's state (it holds one, beside the Armory); its takers are hashed and snapshotted.
##
## - **The rack** is the hub's prop of ROLE (`PropBase.role`), read by what it is, never by id. Where it stands, what
##   hangs on it and who took what is told as it changes (`rack_told`); who stands at it is the hub's places'
##   (`PropBase.place`, PLACE).
## - **Taking one** (`take`, the command `rack_take_requested`): the wizard of a seat at the rack is lent the staff
##   (`KeptStaff.to_stack`, `ItemStack.peg`), exactly as it was left, in the place of the staff on its first hand, whose
##   cards move into it as Equipment's "Equip + move cards" does (`Inventory.equip_moving_cards`); that one goes to its
##   staff bag. One a seat, and a staff goes with one seat: taking another hangs the first back.
## - **Hanging it back** (`hang_back`, peg NONE): the last staff of the bag takes its hand and its cards again.
## - **In the hub it never leaves its taker** (`let_go`): dropped there it hangs on the rack again, its cards back in the
##   bag, so nobody has one twice. In a run it is dropped and given away as any other.
## - **The staff on the rack never leaves it:** the save knows nothing of a taking, so however the run ends it hangs there.
##   The next hub begins with none taken (`begin`), but for what a party that comes back from a run that never began holds.

const EventsScript := preload("res://core/events/events.gd")

## What the prop is to this (`PropBase.role`), and the hub place it keeps.
const ROLE: StringName = PropBase.ROLE_STAFF_RACK
const PLACE: StringName = PropBase.PLACE_STAFF_RACK
const SEATS: int = 4
## No peg, and nobody.
const NONE: int = -1
## Why a staff was not taken (`rack_refused`).
const REFUSED_REACH: StringName = &"reach"
const REFUSED_NO_STAFF: StringName = &"no_staff"
const REFUSED_TAKEN: StringName = &"taken"
const REFUSED_BUSY: StringName = &"busy"

## Not state: what was last told.
const DERIVED: Array[StringName] = [&"_told", &"_told_takers", &"_told_staffs", &"_told_at", &"_told_stands"]

## The staffs on it, a peg each: the save's as the hub or run began, and as they are grown since (`regrow`).
var staffs: Array[KeptStaff] = []
## By seat: the peg of the staff it took along (NONE: none).
var takes: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])
var _told: bool = false
var _told_takers: PackedInt32Array = PackedInt32Array()
var _told_staffs: Array[KeptStaff] = []
var _told_at: Vector2 = Vector2.ZERO
var _told_stands: bool = false


## The hub or a run begins with `party` (null: none) and the save's rack `hung`: a seat has taken what its loadout has of it.
func begin(party: PartyLoadout, hung: Array[KeptStaff]) -> void:
	staffs = hung.duplicate()
	takes.fill(NONE)
	for seat in SEATS:
		var loadout: PlayerLoadout = party.of(seat) if party != null else null
		if loadout == null:
			continue
		for number: int in loadout.staff_numbers():
			if loadout.staff_peg(number) != PlayerLoadout.NO_PEG:
				takes[seat] = loadout.staff_peg(number)
	tell_all()


## The seat that took the staff of peg `peg` (NONE: nobody).
func taker_of(peg: int) -> int:
	return takes.find(peg) if peg != NONE else NONE


## Seat `seat`'s wizard, holding `inventory` and standing `at_rack` or not, takes the staff of peg `peg` along (NONE:
## hangs its own back). `registry` finds its look. `&""` when done, else why not (nothing changed).
func take(seat: int, peg: int, at_rack: bool, inventory: Inventory, registry: Node) -> StringName:
	if not at_rack or inventory == null:
		return REFUSED_REACH
	if peg == NONE or takes[seat] == peg:
		return hang_back(seat, inventory)
	if peg < 0 or peg >= staffs.size():
		return REFUSED_NO_STAFF
	if taker_of(peg) != NONE:
		return REFUSED_TAKEN
	var base: StaffBase = Inventory.staff_content(registry, staffs[peg].id)
	if base == null:
		return REFUSED_NO_STAFF
	if takes[seat] != NONE:
		var refused: StringName = hang_back(seat, inventory)
		if refused != &"":
			return refused
	return lend(seat, peg, inventory, staffs[peg].to_stack(base, peg))


## `stack`, lent from peg `peg`, goes to seat `seat`'s `inventory`: on its first hand, holding that staff's cards.
func lend(seat: int, peg: int, inventory: Inventory, stack: ItemStack) -> StringName:
	if not inventory.add(stack):
		return REFUSED_BUSY
	var number: int = number_of(peg, inventory)
	if inventory.equip_moving_cards(number, _first_hand(inventory)) != Inventory.Refusal.NONE:
		inventory.give_up(number)
		return REFUSED_BUSY
	takes[seat] = peg
	return &""


## Seat `seat` hangs the staff it took back on the rack. `&""` when done.
func hang_back(seat: int, inventory: Inventory) -> StringName:
	if takes[seat] == NONE:
		return REFUSED_NO_STAFF
	var number: int = number_of(takes[seat], inventory)
	if number == Inventory.NO_STAFF:
		return REFUSED_NO_STAFF
	var hand: int = inventory.hand_of(number)
	var next: int = _last_in_bag(inventory)
	if hand != Inventory.NO_HAND and next != Inventory.NO_STAFF and inventory.equip_moving_cards(next, hand) != Inventory.Refusal.NONE:
		return REFUSED_BUSY
	inventory.set_cards(number, [] as Array[StringName])
	if inventory.give_up(number) == null:
		return REFUSED_BUSY
	takes[seat] = NONE
	return &""


## The staff of peg `peg` is `staff` from now on (kept staffs KS6): in the hands of who takes it along too, `inventory` (null:
## nobody does).
func regrow(peg: int, staff: KeptStaff, inventory: Inventory) -> void:
	if peg < 0 or peg >= staffs.size():
		return
	staffs[peg] = staff
	if inventory != null:
		inventory.renumber(number_of(peg, inventory), staff.numbers)


## Seat `seat` let `stack` go in the hub (`item_drop_requested`): a staff lent to it hangs on the rack again, and its cards
## go back to `inventory`.
func let_go(seat: int, stack: ItemStack, inventory: Inventory) -> void:
	if seat < 0 or seat >= SEATS or not stack.is_lent() or takes[seat] != stack.peg:
		return
	takes[seat] = NONE
	for slot in stack.cards.size():
		if stack.cards[slot] != &"":
			inventory.add(ItemStack.card(stack.cards[slot], 1, stack.level_at(slot)))


## Seat `seat` left the hub: what it took hangs on the rack again, whatever its hands were doing.
func leave(seat: int, inventory: Inventory) -> void:
	if takes[seat] != NONE and inventory != null:
		hang_back(seat, inventory)
	takes[seat] = NONE


## The number of the staff of peg `peg` in `inventory`, or Inventory.NO_STAFF.
static func number_of(peg: int, inventory: Inventory) -> int:
	for number: int in inventory.numbers():
		if inventory.staff(number).peg == peg:
			return number
	return Inventory.NO_STAFF


static func _first_hand(inventory: Inventory) -> int:
	var hands: PackedInt32Array = inventory.hands()
	for hand in hands.size():
		if hands[hand] != Inventory.NO_STAFF:
			return hand
	return 0


## The staff put in the bag last, but for a lent one.
static func _last_in_bag(inventory: Inventory) -> int:
	var found: int = Inventory.NO_STAFF
	for stack: ItemStack in inventory.stacks_in(ItemKinds.bag_of(ItemKinds.STAFF)):
		if not stack.is_lent():
			found = stack.number
	return found


## Everything is told again at the next count (a snapshot replaced the state, a hub begun).
func tell_all() -> void:
	_told = false


## Tell what changed of the rack among `contents` while `in_hub`; out of the hub it stands nowhere.
func count(in_hub: bool, contents: RoomContents, events: EventsScript) -> void:
	if events == null or (_told and not in_hub and not _told_stands):
		return
	var standing: Actor = contents.first_with_role(ROLE) if in_hub and contents != null else null
	var stands: bool = standing != null
	var at: Vector2 = standing.place() if stands else Vector2.ZERO
	if _told and stands == _told_stands and at == _told_at and takes == _told_takers and staffs == _told_staffs:
		return
	_told = true
	_told_stands = stands
	_told_at = at
	_told_takers = takes.duplicate()
	_told_staffs = staffs.duplicate()
	events.rack_told.emit(stands, at, _told_staffs, _told_takers)
