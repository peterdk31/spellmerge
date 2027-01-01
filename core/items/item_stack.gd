class_name ItemStack
extends RefCounted
## A stack (items I3, docs/milestones/items.md, "The model"): anything held or, later, lying on the
## ground. A kind (`ItemKinds`), an id (the content's own: `bolt` under the spells, `curl` under the
## wizard's staffs) and a count; for a staff also its `number` in its inventory, the staff itself
## (`staff`), its rolled numbers when it was rolled (`rolled`, run loop RL5a: read through `numbers()`),
## its cards by slot (with their levels, `levels`) and the mana it keeps while it is on no hand; for a
## card its level (`level`, run loop RL6a: two stacks of one card at different levels never join); and,
## for an item whose
## use is kept (an active relic), how long it still recharges (`recharge_left`).
##
## **The recharge travels with the item** (the owner, 2026-11-20): it is the stack's own, never its
## holder's. Whoever holds it counts it down with the simulation's delta (an inventory's `step`, the
## ground's: gameplay/items), so a relic dropped mid-recharge keeps recharging where it lies and
## whoever takes it takes it mid-recharge. A loadout carries none (a run's start begins ready); a
## rejoin gives it back (Flow's `LeftPlayers`).
##
## State, as any object a simulation script holds (core/sim/README.md): every member is walked and
## snapshotted, and `new()` with no arguments makes a blank one.
##
##     var cards := ItemStack.card(&"bolt", 20)
##     var staff := ItemStack.of_staff(curl, [&"bolt"] as Array[StringName])

## A staff of no rack.
const NO_PEG: int = -1
## A stack no inventory has numbered.
const NO_NUMBER: int = -1
## How finely a recharge is told (`step_recharge`): at each sixteenth of its cooldown and each whole
## second, so the HUD shows the simulation's own count (its shutter's rows, the seconds left) and never keeps
## a clock of its own.
const RECHARGE_STEPS: int = 16

## A saved run keeps (`RunKeep`): all but the staff itself, which is content, found again by its id
## (`find_content`).
const SAVED: Array[StringName] = [&"kind", &"id", &"count", &"number", &"cards", &"mana", &"level", &"levels", &"rolled", &"sigils", &"peg", &"recharge_left", &"recharge_whole"]
const ANEW: Array[StringName] = [&"staff"]

## Its kind (a row of `ItemKinds.RULES`) and its id.
var kind: StringName = &""
var id: StringName = &""
## How many copies: 1 for a kind that does not stack.
var count: int = 1
## A staff's number in its inventory (stable while it is there: the builder and the hands name it),
## NO_NUMBER for anything else.
var number: int = NO_NUMBER
## A staff's staff (content, never changed), its cards by slot (`&""` an empty slot, exactly
## `staff.slots` long) and the mana it keeps while on no hand (on a hand its pool is the Caster's).
var staff: StaffBase = null
var cards: Array[StringName] = []
var mana: float = 0.0
## A card's level (run loop RL6a, `CardLevels`: FIRST to TOP), 1 for anything but a card. Stacks join by
## (kind, id, level) (`joins`), never across levels.
var level: int = CardLevels.FIRST
## A staff's cards' levels by slot, beside `cards` (exactly as long: `fit_levels`; 1 for an empty slot,
## and for every slot of a staff made before levels, a premade one's or an old loadout's).
var levels: PackedInt32Array = PackedInt32Array()
## A rolled staff's numbers (run loop RL5a, `StaffRoll`): its slots and how it casts, and its name;
## null for a premade or content staff, whose numbers are its `staff`'s. Never changed after the roll
## (FROZEN), shared by its copies. Read a staff's numbers through `numbers()`, never `staff`'s fields.
var rolled: StaffNumbers = null
## A staff's sigils (staff-language L4): the ids of the sigils put on it, in the order put on (at most
## `SigilBase.MOST_A_STAFF`, no two the same). They go wherever the staff goes.
var sigils: Array[StringName] = []
## The peg of the save's rack a staff was taken along from (kept staffs KS4, `RunMeta.rack`), NO_PEG for any other. It is
## lent: whatever the run does to it, its own hangs there.
var peg: int = NO_PEG
## Not state: the staff `as_staff` made of `rolled` on `staff`, and what it was made of (made again
## when either is another).
var _as_staff: StaffBase = null
var _as_staff_of: StaffNumbers = null
var _as_staff_on: StaffBase = null
## Not state: a premade staff's numbers as `numbers()` read them, and the staff they were read off.
var _base_numbers: StaffNumbers = null
var _base_numbers_of: StaffBase = null
const DERIVED: Array[StringName] = [&"_as_staff", &"_as_staff_of", &"_as_staff_on", &"_base_numbers", &"_base_numbers_of"]
## Seconds before its use can be used again (0: ready), and the whole cooldown it recharges for
## (0: not recharging): `start_recharge`, `step_recharge`.
var recharge_left: float = 0.0
var recharge_whole: float = 0.0


## The rolled numbers for a saved run to read into (`RunKeep`).
func saved_blank(_member: StringName) -> Object:
	return StaffNumbers.new()


## A saved run gave its ids and numbers: a staff's content by its id in `registry`, and its slots fitted
## to it. False when it is a staff there is none of (or anything else left as it is, true).
func find_content(registry: Object) -> bool:
	if kind != ItemKinds.STAFF:
		return true
	staff = ItemKinds.content(kind, id, registry as ItemKinds.RegistryScript) as StaffBase
	if staff == null:
		return false
	cards = fit(cards)
	levels = fit_levels(levels)
	return true


## `copies` of the item `of_kind` `of_id` (a kind that stacks: one stack of them; a staff: use
## `of_staff`).
static func of(of_kind: StringName, of_id: StringName, copies: int = 1) -> ItemStack:
	var made := ItemStack.new()
	made.kind = of_kind
	made.id = of_id
	made.count = copies
	return made


## `count` copies of the card `card_id` at level `at_level` (clamped, `CardLevels`).
static func card(card_id: StringName, copies: int = 1, at_level: int = CardLevels.FIRST) -> ItemStack:
	var made := ItemStack.new()
	made.kind = ItemKinds.CARD
	made.id = card_id
	made.count = copies
	made.level = CardLevels.clamp_level(at_level)
	return made


## The staff `base` holding `with_cards` (cut or padded to its slots), its pool full.
static func of_staff(base: StaffBase, with_cards: Array[StringName] = []) -> ItemStack:
	var made := ItemStack.new()
	made.kind = ItemKinds.STAFF
	made.staff = base
	made.id = base.id if base != null else &""
	made.cards = made.fit(with_cards)
	made.levels = made.fit_levels(PackedInt32Array())
	made.mana = base.max_mana if base != null else 0.0
	return made


## The rolled staff `numbers` on the look `base` holding `with_cards`, its pool full (as `StaffRoll`
## makes one, and a loadout's rolled staff is made again).
static func of_rolled(base: StaffBase, numbers: StaffNumbers, with_cards: Array[StringName] = []) -> ItemStack:
	var made := ItemStack.of_staff(base)
	made.rolled = numbers
	made.cards = made.fit(with_cards)
	made.levels = made.fit_levels(PackedInt32Array())
	if numbers != null:
		made.mana = numbers.max_mana
	return made


## Whether it is a staff taken along from the rack (`peg`).
func is_lent() -> bool:
	return peg != NO_PEG


## How many slots it has (a staff's; 0 for anything else).
func slots() -> int:
	if rolled != null:
		return rolled.slots
	return staff.slots if staff != null else 0


## Its numbers (a staff's; run loop RL5a): the rolled ones, else its `staff`'s (read once and kept,
## so a view asking every tick allocates nothing). Never changed: read them only. Null for anything
## but a staff.
func numbers() -> StaffNumbers:
	if rolled != null:
		return rolled
	if staff == null:
		return null
	if _base_numbers == null or _base_numbers_of != staff:
		_base_numbers = StaffNumbers.of_base(staff)
		_base_numbers_of = staff
	return _base_numbers


## The staff as it casts and shows (a staff's): its `staff`, or for a rolled one a `StaffBase` made of
## its numbers and name on that look (`StaffNumbers.applied_to`), made once and kept. A Caster's hand,
## the builder's and the inventory's views, and an AI's guess of a build take this.
func as_staff() -> StaffBase:
	if rolled == null or staff == null:
		return staff
	if _as_staff == null or _as_staff_of != rolled or _as_staff_on != staff:
		_as_staff = rolled.applied_to(staff)
		_as_staff_of = rolled
		_as_staff_on = staff
	return _as_staff


## Its name as shown (a staff's): a rolled one's own, else its staff's; "" for anything else.
func shown_name() -> String:
	if rolled != null and rolled.name != "":
		return rolled.name
	return staff.shown_name() if staff != null else ""


## `row` cut or padded with empty slots to exactly `slots()` (a copy).
func fit(row: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = []
	for slot in slots():
		out.append(row[slot] if slot < row.size() else &"")
	return out


## `row` (levels by slot) cut or padded to exactly `slots()`, each clamped (`CardLevels`), an empty
## slot's 1 (a copy).
func fit_levels(row: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(slots())
	for slot in out.size():
		out[slot] = CardLevels.level_at(row, slot) if slot < cards.size() and cards[slot] != &"" else CardLevels.FIRST
	return out


## The level of the card in slot `slot` (a staff's; 1 for an empty slot or one past its slots).
func level_at(slot: int) -> int:
	return CardLevels.level_at(levels, slot) if slot >= 0 and slot < cards.size() and cards[slot] != &"" else CardLevels.FIRST


## True when `other` is the same item as it, so the two join into one stack where its kind stacks:
## the same kind, id and level (run loop RL6a: a level 2 bolt is never a level 1 one).
func joins(other: ItemStack) -> bool:
	return other != null and other.kind == kind and other.id == id and other.level == level


## How many of the card `card_id` its cards hold.
func holds_card(card_id: StringName) -> int:
	return cards.count(card_id)


## A copy of it (its cards too; the staff is content, shared).
func copy() -> ItemStack:
	var made := ItemStack.new()
	made.kind = kind
	made.id = id
	made.count = count
	made.level = level
	made.levels = levels.duplicate()
	made.number = number
	made.staff = staff
	made.rolled = rolled
	# The staff it casts as goes along (the same numbers, the same look), so a rolled staff moved
	# between hands keeps one compiled staff in the Caster's cache.
	made._as_staff = _as_staff
	made._as_staff_of = _as_staff_of
	made._as_staff_on = _as_staff_on
	made.cards = cards.duplicate()
	made.sigils = sigils.duplicate()
	made.peg = peg
	made.mana = mana
	made.recharge_left = recharge_left
	made.recharge_whole = recharge_whole
	return made


# --- Recharging -------------------------------------------------------------------------

## It recharges for `seconds` (its use's cooldown; nothing for 0 or less).
func start_recharge(seconds: float) -> void:
	if seconds <= 0.0:
		return
	recharge_left = seconds
	recharge_whole = seconds


## True while it recharges.
func is_recharging() -> bool:
	return recharge_left > 0.0


## Count its recharge down by `delta` (the simulation's). True when the step told changed
## (`recharge_step`): a sixteenth or a whole second passed, or it is ready again.
func step_recharge(delta: float) -> bool:
	if recharge_left <= 0.0:
		return false
	var before: int = recharge_step()
	var second: int = ceili(recharge_left)
	recharge_left -= delta
	if recharge_left <= 0.0:
		recharge_left = 0.0
		recharge_whole = 0.0
		return true
	return recharge_step() != before or ceili(recharge_left) != second


## Which of RECHARGE_STEPS steps of its cooldown are left (0: ready).
func recharge_step() -> int:
	if recharge_whole <= 0.0 or recharge_left <= 0.0:
		return 0
	return ceili(float(RECHARGE_STEPS) * recharge_left / recharge_whole - 0.000001)


## Take on the recharge of `other` (a stack of the same item joining it) when it has more left.
func join_recharge(other: ItemStack) -> void:
	if other.recharge_left > recharge_left:
		recharge_left = other.recharge_left
		recharge_whole = other.recharge_whole
