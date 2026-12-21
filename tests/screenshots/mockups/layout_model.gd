extends RefCounted
## MOCKUP ONLY (the owner, 2026-12-21: "can we then remove (and therefore simplify) the inventory
## screens?"; three layouts to choose from). Not wired to input and never shipped: what the mockup
## screens (`layout_view.gd`) show of one seat, read from the HUD's own sources so the pictures show
## the real save: the seat's `InventoryMirror`, `ItemCardData` (a staff's preview and base stats),
## `ItemLooks`, and the Equipment screen's and Inventory's pure rules (`equipment_slots.gd`,
## `inventory_rows.gd`). Pure: it keeps nothing but a cache of looks and draws nothing.

const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const ItemCardDataScript := preload("res://hud/widgets/item_card_data.gd")
const ItemPopoverData := preload("res://hud/widgets/item_popover_data.gd")
const ItemStatsScript := preload("res://hud/widgets/item_stats.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const Slots := preload("res://hud/menus/equipment/equipment_slots.gd")
const Rows := preload("res://hud/menus/inventory/inventory_rows.gd")

const NONE: int = -1
const ALL: StringName = &"all"
const CURRENCY: StringName = &"currency"
const VS_SWAP: String = "swaps out %s"
const VS_FREE: String = "into an empty slot"

var seat: int = 0
var mirror: MirrorScript = null
var card_data: ItemCardDataScript = null
var _looks: Dictionary = {}


func _init(of_seat: int, of_mirror: MirrorScript, of_card_data: ItemCardDataScript) -> void:
	seat = of_seat
	mirror = of_mirror
	card_data = of_card_data


func registry() -> RegistryScript:
	return card_data.registry as RegistryScript if card_data != null else null


func spells() -> SpellsScript:
	return card_data.spells if card_data != null else null


# --- Looks ------------------------------------------------------------------------------

func look(bag: StringName, id: StringName) -> Dictionary:
	var key: String = "%s/%s" % [bag, id]
	if not _looks.has(key):
		_looks[key] = ItemLooks.of(ItemKinds.kind_in(bag, id), id, registry(), spells())
	return _looks[key]


func icon(bag: StringName, id: StringName) -> Texture2D:
	var seen: Dictionary = look(bag, id)
	var small: Texture2D = seen.get("icon_small") as Texture2D
	return small if small != null else seen.get("icon") as Texture2D


# --- What is worn -----------------------------------------------------------------------

## Hand `hand`'s row: its staff's number, head, name, numbers' line, cards' and sigils' icons.
func hand_row(hand: int) -> Dictionary:
	var number: int = mirror.on_hand(hand)
	if number == NONE or mirror.plan_of(number).is_empty():
		return {"number": NONE, "head": null, "name": "Empty slot", "numbers": "No staff", "cards": [], "sigils": []}
	var plan: Dictionary = mirror.plan_of(number)
	var base: StaffBase = mirror.base_of(number)
	var subject: Dictionary = card_data.subject_of_staff(seat, number)
	var sigils: Array = []
	for id in mirror.sigils_of(number):
		sigils.append(icon(Slots.SIGILS, id))
	return {"number": number, "head": base.head if base != null else null, "name": String(subject.get("name", "")),
		"numbers": numbers_line(plan), "cards": subject.get("card_icons", []) as Array, "sigils": sigils}


func numbers_line(plan: Dictionary) -> String:
	var numbers: Dictionary = ItemStatsScript.numbers_of_plan(plan)
	if numbers.is_empty():
		return ""
	return "DMG %s  DLY %ss  MANA %s" % [ItemStatsScript.shown(float(numbers[&"damage"]), 1), ItemStatsScript.shown(float(numbers[&"delay"]), 2), ItemStatsScript.shown(float(numbers[&"mana"]), 0)]


## The relic slots: each worn relic's icon (null: an empty slot), and the most there may be.
func relics() -> Array:
	var out: Array = []
	for id in mirror.worn_relics():
		out.append(icon(Slots.RELICS, id) if id != &"" else null)
	return out


func most_relics() -> int:
	return maxi(Slots.most_relic_slots(), mirror.worn_relics().size())


## Quick slot `arm`: its item's icon, name and count.
func quick(arm: int) -> Dictionary:
	var id: StringName = mirror.quick_id(arm)
	if id == &"":
		return {"icon": null, "name": "Empty", "count": 0}
	var bag: StringName = Slots.quick_bag(mirror, arm)
	return {"icon": icon(bag, id), "name": String(look(bag, id)["name"]), "count": mirror.count_of(bag, id)}


func coins() -> int:
	return mirror.count_of(CURRENCY, ItemKinds.COIN)


func keys() -> int:
	return mirror.count_of(CURRENCY, &"key")


# --- The bag ------------------------------------------------------------------------------

## What the bag holds that is not worn (a staff off the hands, a relic's spare copies, every card,
## sigil in the bag, potion and currency), `filter` a bag (ALL: every bag), each an Inventory row
## (`inventory_rows.gd`) with its `name`, `icon` and `head`.
func bag_items(filter: StringName = ALL) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bag in Rows.bags():
		if filter != ALL and filter != bag:
			continue
		for row in Rows.rows(mirror, bag):
			if int(row["hand"]) != NONE:
				continue
			if bag == Slots.RELICS:
				row["count"] = int(row["count"]) - int(row["worn"])
				if int(row["count"]) <= 0:
					continue
			out.append(_named(row))
	return out


## Every bag's rows as the Inventory lists them (the worn and those on a hand too), by bag.
func inventory_rows(bag: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row in Rows.rows(mirror, bag):
		out.append(_named(row))
	return out


## What does not fit a slot: the cards and the currency.
func loose_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = bag_items(&"cards")
	out.append_array(bag_items(CURRENCY))
	return out


func _named(row: Dictionary) -> Dictionary:
	var made: Dictionary = row.duplicate()
	if int(row["number"]) != NONE:
		var base: StaffBase = mirror.base_of(int(row["number"]))
		made["head"] = base.head if base != null else null
		made["icon"] = null
		made["name"] = String(card_data.subject_of_staff(seat, int(row["number"])).get("name", ""))
	else:
		made["head"] = null
		made["icon"] = icon(StringName(row["bag"]), StringName(row["id"]))
		made["name"] = String(look(StringName(row["bag"]), StringName(row["id"]))["name"])
	return made


# --- A slot's choices and the popover ------------------------------------------------------

## Slot `at`'s choices (`Slots.candidates`), each with its `name`, `icon` and `head`.
func candidates(at: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cand in Slots.candidates(mirror, at, registry()):
		var made: Dictionary = cand.duplicate()
		made["head"] = null
		made["icon"] = null
		match int(cand["what"]):
			Slots.What.EMPTY:
				made["name"] = "Empty: unequip"
			Slots.What.STAFF:
				var base: StaffBase = mirror.base_of(int(cand["number"]))
				made["head"] = base.head if base != null else null
				made["name"] = String(card_data.subject_of_staff(seat, int(cand["number"])).get("name", ""))
			_:
				made["icon"] = icon(StringName(cand["bag"]), StringName(cand["id"]))
				made["name"] = String(look(StringName(cand["bag"]), StringName(cand["id"]))["name"])
		out.append(made)
	return out


## The popover's data (no actions) for choice `cand` of slot `at`.
func popover_of_choice(at: Dictionary, cand: Dictionary) -> Dictionary:
	if int(cand["what"]) == Slots.What.STAFF:
		var staff: Dictionary = card_data.subject_of_staff(seat, int(cand["number"]))
		return ItemPopoverData.of_item(staff, card_data.against_of(seat, staff, int(at["at"])), "", seat)
	if int(cand["what"]) == Slots.What.EMPTY:
		return {"title": "Empty", "seat": seat}
	var item: Dictionary = card_data.subject_of(seat, {"kind": ItemKinds.kind_in(StringName(cand["bag"]), StringName(cand["id"])), "id": cand["id"], "count": cand["count"]})
	return ItemPopoverData.of_item(item, {}, _swap_words(at), seat)


## The popover's data (no actions) for bag row `row`: a staff compared with hand `hand`'s, a relic
## saying what it swaps out in relic slot `slot`.
func popover_of_row(row: Dictionary, hand: int = 0, slot: int = NONE) -> Dictionary:
	if int(row["number"]) != NONE:
		var staff: Dictionary = card_data.subject_of_staff(seat, int(row["number"]))
		return ItemPopoverData.of_item(staff, card_data.against_of(seat, staff, hand), "", seat)
	var item: Dictionary = card_data.subject_of(seat, {"kind": row["kind"], "id": row["id"], "count": row["count"], "level": row.get("level", CardLevels.FIRST)})
	var note: String = ""
	if StringName(row["bag"]) == Slots.RELICS and slot != NONE:
		note = _swap_words(Slots.slot(Slots.Kind.RELIC, slot))
	return ItemPopoverData.of_item(item, {}, note, seat)


## The popover's data (no actions) for what slot `at` holds ({} for an empty slot).
func popover_of_held(at: Dictionary) -> Dictionary:
	var held: Variant = Slots.held(mirror, at)
	if int(at["kind"]) == Slots.Kind.HAND:
		return ItemPopoverData.of_item(card_data.subject_of_staff(seat, int(held)), {}, "", seat) if int(held) != NONE else {}
	if not (held is StringName) or held == &"":
		return {}
	var bag: StringName = Slots.SIGILS
	match int(at["kind"]):
		Slots.Kind.RELIC:
			bag = Slots.RELICS
		Slots.Kind.QUICK:
			bag = Slots.quick_bag(mirror, int(at["at"]))
	var item: Dictionary = card_data.subject_of(seat, {"kind": ItemKinds.kind_in(bag, StringName(held)), "id": held})
	return ItemPopoverData.of_item(item, {}, "", seat)


func _swap_words(at: Dictionary) -> String:
	var held: Variant = Slots.held(mirror, at)
	if held is StringName and held != &"":
		var bag: StringName = Slots.RELICS if int(at["kind"]) == Slots.Kind.RELIC else Slots.quick_bag(mirror, int(at["at"]))
		if int(at["kind"]) == Slots.Kind.SIGIL:
			bag = Slots.SIGILS
		return VS_SWAP % String(look(bag, StringName(held))["name"])
	return VS_FREE
