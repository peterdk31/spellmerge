extends RefCounted
## What the Inventory tab lists (the owner, 2026-12-07: "the inventory is just to view and drop
## items"): every bag (`ItemKinds.BAGS`) and, for the bag in focus, one row a thing held. Pure: it
## reads one seat's `InventoryMirror`, keeps nothing and draws nothing; `inventory_menu.gd` lays out
## and draws what it says and sends the drops.
##
## A row is `{"bag", "kind", "id", "number": a staff's (NONE: not a staff), "level": a card's,
## "count", "hand": the hand a staff is on or the hand whose staff holds a sigil (NONE: in the bag),
## "worn": how many copies of a relic its slots wear}`:
## - **Staffs:** every staff owned, the hands' first (marked with their hand), then the bag's.
## - **Cards:** a row a card at each level it is held at, with its count.
## - **Sigils:** the bag's, each with its count, then those on the hands' staffs (marked with the hand).
## - **Relics:** each with its count and how many are worn; **Potions** and **Currency:** each with its count.
##
## A row can be dropped (`drop_of`) where its kind can (`ItemKinds.can`, DROP or DROP_ONE) and it is in
## the bag: a staff (on a hand too, as before), one card of its level, one item; a sigil on a staff is
## taken off in Equipment first.

const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")

const NONE: int = -1
const HANDS: int = 4
const STAFFS: StringName = &"staffs"
const CARDS: StringName = &"cards"
const SIGILS: StringName = &"sigils"
const RELICS: StringName = &"relics"


## The bags, in the order shown.
static func bags() -> Array[StringName]:
	return ItemKinds.BAGS.duplicate()


## How many things bag `bag` holds as listed (its rows).
static func count_in(mirror: MirrorScript, bag: StringName) -> int:
	return rows(mirror, bag).size()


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


## Whether `row` can be dropped: its kind can, and (a sigil) it is in the bag.
static func can_drop(row: Dictionary) -> bool:
	if row.is_empty():
		return false
	if StringName(row["bag"]) == SIGILS and int(row["hand"]) != NONE:
		return false
	var kind: StringName = StringName(row["kind"])
	return ItemKinds.can(kind, ItemKinds.DROP) or ItemKinds.can(kind, ItemKinds.DROP_ONE) or kind == ItemKinds.STAFF or kind == ItemKinds.CARD


## `bag_drop_requested`'s fields for dropping `row` (one copy; a staff by its number; a card at its
## level): `{"bag", "id", "staff", "level"}`, or {} where it cannot be dropped.
static func drop_of(row: Dictionary) -> Dictionary:
	if not can_drop(row):
		return {}
	var card: bool = StringName(row["kind"]) == ItemKinds.CARD
	return {"bag": row["bag"], "id": row["id"], "staff": int(row["number"]), "level": int(row["level"]) if card else 0}


## A key naming `row`, so a list keeps its pick as it changes.
static func key_of(row: Dictionary) -> String:
	return "%s/%s/%d/%d/%d" % [row.get("bag", &""), row.get("id", &""), int(row.get("number", NONE)), int(row.get("level", 0)), int(row.get("hand", NONE))]


static func _row(bag: StringName, kind: StringName, id: StringName, number: int, level: int, count: int, hand: int) -> Dictionary:
	return {"bag": bag, "kind": kind, "id": id, "number": number, "level": level, "count": count, "hand": hand, "worn": 0}
