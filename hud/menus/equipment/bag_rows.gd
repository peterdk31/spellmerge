extends RefCounted
## What the Equipment panel's bag shows (the owner's B3, 2026-12-21; before, the Inventory tab's rows,
## the owner, 2026-12-07: "the inventory is just to view and drop items"). Pure: it reads one seat's
## `InventoryMirror`, keeps nothing and draws nothing; `equipment_menu.gd` lays out and draws what it
## says and sends the requests.
##
## A row is `{"bag", "kind", "id", "number": a staff's (NONE: not a staff), "level": a card's,
## "count", "hand": the hand a staff is on or the hand whose staff holds a sigil (NONE: in the bag),
## "worn": how many copies of a relic its slots wear}`:
## - **`rows(mirror, bag)`**, everything held of one bag: Staffs, every staff owned, the hands' first
##   (marked with their hand), then the bag's; Cards, a row a card at each level it is held at, with
##   its count; Sigils, the bag's, then those on the hands' staffs (marked with the hand); Relics, each
##   with its count and how many are worn; Potions and Currency, each with its count.
## - **`cells(mirror)`**, the panel's bag: what is held and not worn, in the bags' order (`ItemKinds.BAGS`:
##   staffs, cards, relics, potions, sigils, currency; the bag stays sorted by kind, the orchestrator's
##   answer of 2026-12-21): the staffs off the hands, every card, a relic's copies not worn (`count`
##   less `worn`), the potions, the sigils not on a staff and the currency.
##
## A row can be dropped (`drop_of`) where its kind can (`ItemKinds.can`, DROP or DROP_ONE) and it is in
## the bag: a staff (on a hand too), one card of its level, one item; a sigil on a staff and a worn
## relic come off by their slot's Drop (`equipment_menu.gd`: a worn relic is dropped as one, and comes
## off; a sigil on a staff is taken off first).
##
## **What fits a slot** (`fits`): a cell is offered for a slot when `Slots.candidates` offers it there
## (one rule for the panel's highlight, its pick and its put-down).

const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const Slots := preload("res://hud/menus/equipment/equipment_slots.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const NONE: int = -1
const HANDS: int = 4
const STAFFS: StringName = &"staffs"
const CARDS: StringName = &"cards"
const SIGILS: StringName = &"sigils"
const RELICS: StringName = &"relics"


## The bags, in the order shown.
static func bags() -> Array[StringName]:
	return ItemKinds.BAGS.duplicate()


## Bag `bag`'s rows (see the top).
static func rows(mirror: MirrorScript, bag: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match bag:
		STAFFS:
			for number in mirror.staffs():
				var base: StaffBase = mirror.base_of(number)
				out.append(_row(bag, ItemKinds.STAFF, base.id if base != null else &"", number, CardLevels.FIRST, 1, mirror.hand_of(number)))
		CARDS:
			for id in mirror.ids_in(bag):
				for level in mirror.levels_of_id(bag, id):
					out.append(_row(bag, ItemKinds.CARD, id, NONE, level, mirror.count_of(bag, id, level), NONE))
		_:
			for id in mirror.ids_in(bag):
				var count: int = mirror.count_of(bag, id)
				if count <= 0:
					continue
				var made: Dictionary = _row(bag, ItemKinds.kind_in(bag, id), id, NONE, CardLevels.FIRST, count, NONE)
				if bag == RELICS:
					made["worn"] = mirror.worn_count(id)
				out.append(made)
			if bag == SIGILS:
				for hand in HANDS:
					for id in mirror.sigils_of(mirror.on_hand(hand)):
						out.append(_row(bag, ItemKinds.SIGIL, id, NONE, CardLevels.FIRST, 1, hand))
	return out


## The panel's bag (see the top): every row not worn, a relic's count its copies not worn.
static func cells(mirror: MirrorScript) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bag in bags():
		for row in rows(mirror, bag):
			if int(row["hand"]) != NONE:
				continue
			if bag == RELICS:
				var free: int = int(row["count"]) - int(row["worn"])
				if free <= 0:
					continue
				row["count"] = free
				row["worn"] = 0
			out.append(row)
	return out


## Whether bag cell `cell` goes in slot `at` (`Slots.candidates` offers it there): `choices` is that
## slot's candidates (the caller's, made once for every cell).
static func fits(cell: Dictionary, choices: Array[Dictionary]) -> bool:
	return choice_of(cell, choices) >= 0


## Which of `choices` (a slot's `Slots.candidates`) is bag cell `cell`, or NONE.
static func choice_of(cell: Dictionary, choices: Array[Dictionary]) -> int:
	if cell.is_empty():
		return NONE
	for at in choices.size():
		var choice: Dictionary = choices[at]
		match int(choice["what"]):
			Slots.What.STAFF:
				if int(choice.get("from_hand", NONE)) == NONE and int(choice["number"]) == int(cell["number"]) and int(cell["number"]) != NONE:
					return at
			Slots.What.ITEM:
				if StringName(choice["bag"]) == StringName(cell["bag"]) and StringName(choice["id"]) == StringName(cell["id"]):
					return at
	return NONE


## Whether `row` can be dropped from the bag: its kind can, it is in the bag (not a sigil on a staff),
## and (a relic) a copy is not worn.
static func can_drop(row: Dictionary) -> bool:
	if row.is_empty():
		return false
	if StringName(row["bag"]) == SIGILS and int(row["hand"]) != NONE:
		return false
	if int(row.get("worn", 0)) > 0:
		return false
	var kind: StringName = StringName(row["kind"])
	return ItemKinds.can(kind, ItemKinds.DROP) or ItemKinds.can(kind, ItemKinds.DROP_ONE)


## `bag_drop_requested`'s fields for dropping `row` (one copy; a staff by its number; a card at its
## level): `{"bag", "id", "staff", "level"}`, or {} where it cannot be dropped.
static func drop_of(row: Dictionary) -> Dictionary:
	if not can_drop(row):
		return {}
	var card: bool = StringName(row["kind"]) == ItemKinds.CARD
	return {"bag": row["bag"], "id": row["id"], "staff": int(row["number"]), "level": int(row["level"]) if card else 0}


## A key naming `row`, so the panel keeps its cursor on it as the bag changes.
static func key_of(row: Dictionary) -> String:
	return "%s/%s/%d/%d/%d" % [row.get("bag", &""), row.get("id", &""), int(row.get("number", NONE)), int(row.get("level", 0)), int(row.get("hand", NONE))]


static func _row(bag: StringName, kind: StringName, id: StringName, number: int, level: int, count: int, hand: int) -> Dictionary:
	return {"bag": bag, "kind": kind, "id": id, "number": number, "level": level, "count": count, "hand": hand, "worn": 0}
