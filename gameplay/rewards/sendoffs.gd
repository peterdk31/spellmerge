class_name Sendoffs
extends RefCounted
## The Sendoffs (kept staffs KS3, docs/milestones/kept-staffs.md): at a Sendoff's slingshot a player gives up one staff for
## the run and sends it home, to the save's rack. A part of the Rewards area (gameplay/rewards/rewards.gd), which calls it
## and says what changed; state like the area's, walked and snapshotted member by member; `new()` makes a blank one.
##
## - **The slings** (`set_sling`): one a room, set as the room opens (`special_room_opened`). Each takes one staff of each
##   seat (`has_sent`).
## - **The staff** (`send`): any staff its body holds, in hand or bag. Its cards go to the card bag; its name, numbers and
##   sigils go with it, as a `KeptStaff` the save hangs on the rack (`staff_sent_home`).
## - **A staff lent from the rack** (kept staffs KS4, `ItemStack.peg`) stays: it is home already.
## - **A full rack** (`rack`: the run's start's and what was sent since): the sender names the peg whose staff comes down
##   for it. A staff keeps its peg's number for the run, so two who send in one tick never take down another than they saw.
## - **Nobody leaves unarmed:** with no staff left in hand, the room gives a walking stick holding the cards of the staff
##   sent, as many as fit in their order and it can pay for, a card it can cast by itself first (`stick_cards`): one from
##   the bag when the staff had none, a new Bolt when there is none at all.
##
## It reads no node and says nothing.

## Why a staff was not sent (`staff_send_refused`).
const REFUSED_REACH: StringName = &"reach"
const REFUSED_SENT: StringName = &"sent"
const REFUSED_NO_STAFF: StringName = &"no_staff"
const REFUSED_FULL: StringName = &"full"
const REFUSED_HOME: StringName = &"home"
## The sling of who stands at none, and the peg of a staff for which none comes down.
const NONE: int = -1
const STICK: StaffBase = preload("res://content/wizard/staffs/walking_stick/walking_stick.tres")
const FIRST_CARD: StringName = &"bolt"

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"sling_rooms", &"sling_at", &"sling_seats", &"sent", &"down"]

## What a run gone on with in a new map keeps (`RunKeep.moving`): its slingshots are of the old one.
const MOVES: Array[StringName] = [&"sent", &"down"]

## The slings: each one's room, place (world pixels) and the seats that sent one there (a bit each), by the same index.
var sling_rooms: PackedInt32Array = PackedInt32Array()
var sling_at: PackedVector2Array = PackedVector2Array()
var sling_seats: PackedInt32Array = PackedInt32Array()
## What the run sent home, in order, and the peg of the one each took down (NONE: none).
var sent: Array[KeptStaff] = []
var down: PackedInt32Array = PackedInt32Array()


func saved_blank(_member: StringName) -> Object:
	return KeptStaff.new()


func saved_problem() -> String:
	return RunKeep.uneven(self, [[&"sling_rooms", &"sling_at", &"sling_seats"], [&"sent", &"down"]])


## The world went: every sling gone. What was sent stays sent.
func clear() -> void:
	sling_rooms.clear()
	sling_at.clear()
	sling_seats.clear()


func has_sling(room: int) -> bool:
	return sling_rooms.has(room)


## Room `room`'s slingshot stands at `at`; once a room.
func set_sling(room: int, at: Vector2) -> void:
	if has_sling(room):
		return
	sling_rooms.append(room)
	sling_at.append(at)
	sling_seats.append(0)


## The sling (its index) nearest `place` within `reach` pixels; NONE for none.
func sling_near(place: Vector2, reach: float) -> int:
	var found: int = NONE
	var best: float = reach * reach
	for at in sling_at.size():
		var gap: float = place.distance_squared_to(sling_at[at])
		if gap <= best and (found == NONE or gap < best):
			best = gap
			found = at
	return found


func has_sent(sling: int, seat: int) -> bool:
	return sling_seats[sling] & (1 << seat) != 0


## The rack as it hangs now, by peg: the run's start's (`meta`'s, 0 on), then every staff sent since.
func rack(meta: RunMeta) -> Dictionary[int, KeptStaff]:
	var out: Dictionary[int, KeptStaff] = {}
	for at in meta.rack.size():
		out[at] = meta.rack[at]
	for at in sent.size():
		out.erase(down[at])
		out[meta.rack.size() + at] = sent[at]
	return out


## Whether the rack `hung` (`rack`) has no hook left for one more sent home; those given have their own.
static func is_full(hung: Dictionary[int, KeptStaff]) -> bool:
	var sent_there: int = 0
	for peg: int in hung:
		if not hung[peg].is_given():
			sent_there += 1
	return sent_there >= RunMeta.MOST_SENT


## Why seat `seat` may not send staff `number` of `inventory` from sling `sling` (NONE: in reach of none), with `instead`
## the peg on `hung` (`rack`) of the one that comes down; `&""` when it may.
func refusal(seat: int, inventory: Inventory, sling: int, number: int, instead: int, hung: Dictionary[int, KeptStaff]) -> StringName:
	if sling == NONE or inventory == null:
		return REFUSED_REACH
	if has_sent(sling, seat):
		return REFUSED_SENT
	if not inventory.numbers().has(number):
		return REFUSED_NO_STAFF
	if inventory.staff(number).is_lent():
		return REFUSED_HOME
	if is_full(hung) and (not hung.has(instead) or hung[instead].is_given()):
		return REFUSED_FULL
	return &""


## Seat `seat` sends staff `number` of `inventory` home from sling `sling` (`refusal` said it may) in the run of seed
## `run_seed`. `casts` says whether a stick with a row of cards (ids, levels) casts, and can pay for all. Returns the
## staff as it hangs, or null when its hand would not let it go, nothing but its cards moved.
func send(seat: int, inventory: Inventory, sling: int, number: int, instead: int, hung: Dictionary[int, KeptStaff], run_seed: int, casts: Callable) -> KeptStaff:
	var stack: ItemStack = inventory.staff(number)
	var hand: int = inventory.hand_of(number)
	inventory.set_cards(number, [] as Array[StringName])
	if inventory.give_up(number) == null:
		return null
	var kept: KeptStaff = KeptStaff.of(stack, run_seed)
	var twins: int = sent.filter(func(other: KeptStaff) -> bool: return other.is_like(kept)).size()
	kept = KeptStaff.of(stack, run_seed, twins)
	sent.append(kept)
	down.append(instead if is_full(hung) else NONE)
	sling_seats[sling] |= 1 << seat
	if not _is_armed(inventory):
		_give_stick(inventory, maxi(hand, 0), stack, casts)
	return kept


static func _is_armed(inventory: Inventory) -> bool:
	for number: int in inventory.hands():
		if number != Inventory.NO_STAFF:
			return true
	return false


## The walking stick put on hand `hand`, holding the cards of `gone`, which lie in the bag now (but what a full bag dropped).
static func _give_stick(inventory: Inventory, hand: int, gone: ItemStack, casts: Callable) -> void:
	var bag: Array[ItemStack] = inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD))
	var cards: Array[StringName] = gone.cards.duplicate()
	for slot in cards.size():
		# One of each kind in the bag for each of them before it, or it is not there to take.
		var level: int = CardLevels.level_at(gone.levels, slot)
		var before: int = 0
		for other in slot:
			before += 1 if cards[other] == cards[slot] and CardLevels.level_at(gone.levels, other) == level else 0
		if cards[slot] != &"" and inventory.count_of(ItemKinds.bag_of(ItemKinds.CARD), cards[slot], level) <= before:
			cards[slot] = &""
	var row: Dictionary = stick_cards(cards, gone.levels, bag, casts)
	# A new Bolt comes with the stick, so a full bag has nothing to say about it.
	var own: Array[StringName] = []
	if row["new"]:
		own.append(FIRST_CARD)
	if inventory.put_on_hand(ItemStack.of_staff(STICK, own), hand):
		inventory.set_cards(inventory.hands()[hand], row["cards"], row["levels"])


## The walking stick's cards by slot: those of the staff that went (`cards` at `levels`), as `CardMove.plan` moves them,
## behind one that `casts` by itself: its own first such, else the bag's (`bag`), else a new one (`new`). The last ones stay
## behind while the row does not cast: the stick would stop for good at one it cannot pay for.
## {"cards": Array[StringName], "levels": PackedInt32Array, "new": bool}.
static func stick_cards(cards: Array[StringName], levels: PackedInt32Array, bag: Array[ItemStack], casts: Callable) -> Dictionary:
	var rest: Array[StringName] = cards.duplicate()
	var first: StringName = &""
	var first_level: int = CardLevels.FIRST
	for slot in rest.size():
		if rest[slot] != &"" and casts.call([rest[slot]] as Array[StringName], PackedInt32Array([CardLevels.level_at(levels, slot)])):
			first = rest[slot]
			first_level = CardLevels.level_at(levels, slot)
			rest[slot] = &""
			break
	if first == &"":
		for stack: ItemStack in bag:
			if casts.call([stack.id] as Array[StringName], PackedInt32Array([stack.level])):
				first = stack.id
				first_level = stack.level
				break
	var is_new: bool = first == &""
	var moved: Dictionary = CardMove.plan(rest, levels, [] as Array[StringName], PackedInt32Array(), STICK.slots - 1)
	var row: Array[StringName] = [FIRST_CARD if is_new else first]
	var row_levels := PackedInt32Array([first_level])
	row.append_array(moved["onto"])
	row_levels.append_array(moved["onto_levels"])
	while row.size() > 1 and not casts.call(row, row_levels):
		row.pop_back()
		row_levels.resize(row.size())
	return {"cards": row, "levels": row_levels, "new": is_new}
