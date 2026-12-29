extends RefCounted
## The Equipment screen's slots and what may go in each (HUD redesign, the owner's of 2026-12-07:
## "an 'equipment' screen which should show all equipable slots and make it easy to equip/unequip
## things"). Pure: it reads one seat's `InventoryMirror` (and, for which items have a use, the
## registry), keeps nothing and draws nothing; `equipment_menu.gd` lays out and draws what it says
## and sends the requests.
##
## **The column's rows**, top to bottom (`rows`), each a list of slots stepped through left and right:
## the tab row; one row a hand (RB, RT, LB, LT: the hand, then its staff's sigil sockets: one a sigil
## on it and, while it has room, one empty); the relic slots (the run's, `worn_relics`); the four
## quick slots (the d-pad's arms). A slot is `{"kind": Kind, "at": hand, relic slot or arm, "socket":
## a sigil's place on its staff}`.
##
## **A slot's candidates** (`candidates`), what its list offers from the bag: "Empty" first (it
## unequips what the slot holds; offered only while it holds something), then a hand's bag staffs
## (each with its tally against the hand's staff: how many base stats are better and worse,
## `StaffBaseStats`) and then the staffs on the other hands (`from_hand`: its hand; one chosen swaps the
## two hands), a socket's sigils not on that staff, a relic slot's relics with a copy not worn, a
## quick slot's usable items not bound to it (potions, and active relics it wears: one not worn does
## nothing, so it is on no arm; the owner's bug of 2026-12-29). A candidate is `{"what":
## What, "number": a staff's, "bag", "id", "count", "better", "worse"}`, and a staff's `from_hand`
## (NONE: in the bag).

const MirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const StatsScript := preload("res://hud/widgets/staff_base_stats.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const NONE: int = -1
const HANDS: int = 4
const ARMS: int = 4
## What a slot is.
enum Kind { TABS, HAND, SIGIL, RELIC, QUICK }
## What a candidate is: the slot emptied, a staff, or an item of a bag (a sigil, a relic, a potion).
enum What { EMPTY, STAFF, ITEM }
## The requests a choice asks for (`requests_for`), each one of the HUD's commands:
## `staff_hand_requested`, `sigil_put_requested`, `sigil_take_requested`, `relic_wear_requested`,
## `relic_off_requested`, `quick_bind_requested`.
enum Ask { HAND, SIGIL_PUT, SIGIL_TAKE, RELIC_WEAR, RELIC_OFF, QUICK_BIND }
## The bags read.
const STAFFS: StringName = &"staffs"
const SIGILS: StringName = &"sigils"
const RELICS: StringName = &"relics"
const POTIONS: StringName = &"potions"
## The bags a quick slot's items come from, in order.
const QUICK_BAGS: Array[StringName] = [POTIONS, RELICS]


## The column's rows (see the top): each an Array of slots. A hand with no staff has no sockets; the
## relic row is left out while no relic slot is told.
static func rows(mirror: MirrorScript) -> Array[Array]:
	var out: Array[Array] = [[slot(Kind.TABS, 0)]]
	for hand in HANDS:
		var row: Array = [slot(Kind.HAND, hand)]
		var number: int = mirror.on_hand(hand)
		if number != NONE and not mirror.plan_of(number).is_empty():
			var on: int = mirror.sigils_of(number).size()
			for socket in mini(on + 1, SigilBase.MOST_A_STAFF):
				row.append(slot(Kind.SIGIL, hand, socket))
		out.append(row)
	var relics: Array = []
	for at in mirror.worn_relics().size():
		relics.append(slot(Kind.RELIC, at))
	if not relics.is_empty():
		out.append(relics)
	var quick: Array = []
	for arm in ARMS:
		quick.append(slot(Kind.QUICK, arm))
	out.append(quick)
	return out


static func slot(kind: Kind, at: int, socket: int = 0) -> Dictionary:
	return {"kind": kind, "at": at, "socket": socket}


## What `slot` holds: for a hand its staff's number (NONE: empty), for a socket the sigil's id, a
## relic slot the relic's, a quick slot the item's (`&""`: empty).
static func held(mirror: MirrorScript, at_slot: Dictionary) -> Variant:
	var at: int = int(at_slot.get("at", 0))
	match int(at_slot.get("kind", Kind.TABS)):
		Kind.HAND:
			var number: int = mirror.on_hand(at)
			return number if not mirror.plan_of(number).is_empty() else NONE
		Kind.SIGIL:
			var sigils: Array[StringName] = mirror.sigils_of(mirror.on_hand(at))
			var socket: int = int(at_slot.get("socket", 0))
			return sigils[socket] if socket < sigils.size() else &""
		Kind.RELIC:
			var worn: Array[StringName] = mirror.worn_relics()
			return worn[at] if at < worn.size() else &""
		Kind.QUICK:
			return mirror.quick_id(at)
	return null


## Whether `slot` holds anything (so X and "Empty" take it off).
static func is_filled(mirror: MirrorScript, at_slot: Dictionary) -> bool:
	var what: Variant = held(mirror, at_slot)
	if what is int:
		return int(what) != NONE
	return what is StringName and what != &""


## Whether `slot` opens a list (the tab row does not).
static func has_list(at_slot: Dictionary) -> bool:
	return int(at_slot.get("kind", Kind.TABS)) != Kind.TABS


## The bag a quick slot's bound item is in (`&""`: none bound).
static func quick_bag(mirror: MirrorScript, arm: int) -> StringName:
	var id: StringName = mirror.quick_id(arm)
	for bag in QUICK_BAGS:
		if id != &"" and mirror.quick_slot_of(bag, id) == arm:
			return bag
	return &""


## `slot`'s candidates (see the top). `registry` says which items have a use (a quick slot's: none
## without it).
static func candidates(mirror: MirrorScript, at_slot: Dictionary, registry: RegistryScript) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not has_list(at_slot):
		return out
	if is_filled(mirror, at_slot):
		out.append({"what": What.EMPTY, "number": NONE, "bag": &"", "id": &"", "count": 0, "better": 0, "worse": 0})
	var at: int = int(at_slot["at"])
	match int(at_slot["kind"]):
		Kind.HAND:
			var against: Dictionary = StatsScript.of_plan(mirror.plan_of(mirror.on_hand(at)))
			# The bag's staffs, then those on the other hands (the owner, 2026-12-07: "offer swaps"):
			# one of those put on this hand changes places with this hand's.
			for on_hands: bool in [false, true]:
				for number in mirror.staffs():
					var from_hand: int = mirror.hand_of(number)
					if (from_hand != NONE) != on_hands or from_hand == at:
						continue
					var made: Dictionary = {"what": What.STAFF, "number": number, "bag": STAFFS, "id": _staff_id(mirror, number), "count": 1, "better": 0, "worse": 0, "from_hand": from_hand}
					tally(made, StatsScript.of_plan(mirror.plan_of(number)), against)
					out.append(made)
		Kind.SIGIL:
			var number: int = mirror.on_hand(at)
			var on: Array[StringName] = mirror.sigils_of(number)
			for id in mirror.ids_in(SIGILS):
				var count: int = mirror.count_of(SIGILS, id)
				if count > 0 and not on.has(id):
					out.append(_item(SIGILS, id, count))
		Kind.RELIC:
			var worn: StringName = held(mirror, at_slot)
			for id in mirror.ids_in(RELICS):
				var free: int = mirror.count_of(RELICS, id) - mirror.worn_count(id)
				if free > 0 and id != worn:
					out.append(_item(RELICS, id, free))
		Kind.QUICK:
			var bound: StringName = mirror.quick_id(at)
			for bag in QUICK_BAGS:
				for id in mirror.ids_in(bag):
					var count: int = mirror.worn_count(id) if bag == RELICS else mirror.count_of(bag, id)
					if count > 0 and id != bound and registry != null and ItemKinds.usable(bag, id, registry):
						out.append(_item(bag, id, count))
	return out


## `candidate`'s tally against `against` (a staff's base stats, `StaffBaseStats`; empty: nothing to
## compare, none counted): how many of its base stats are better and how many worse, as the popover
## shows them (the owner, 2026-12-21: the two always agree).
static func tally(candidate: Dictionary, stats: Dictionary, against: Dictionary) -> void:
	var counted: Dictionary = StatsScript.tally(StatsScript.compare(stats, against))
	candidate["better"] = int(counted["better"])
	candidate["worse"] = int(counted["worse"])


## The requests that put `candidate` in `slot` (What.EMPTY: take off what it holds), in order, each
## `{"ask": Ask, "staff", "hand", "slot", "bag", "id"}` (the fields its command takes): a hand
## `HAND` (the staff on it, or none, to hand -1: into the bag; a staff from another hand: the two
## change places, as the simulation does it); a socket `SIGIL_TAKE` of the one there
## first, then `SIGIL_PUT` (a swap); a relic slot `RELIC_WEAR` naming the slot (what it wore goes back
## into the bag: a swap when every slot is full) or `RELIC_OFF`; a quick slot `QUICK_BIND` (`&""`
## lets the arm go). None where there is nothing to do.
static func requests_for(mirror: MirrorScript, at_slot: Dictionary, candidate: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at: int = int(at_slot.get("at", 0))
	var empty: bool = int(candidate.get("what", What.EMPTY)) == What.EMPTY
	var holds: Variant = held(mirror, at_slot)
	match int(at_slot.get("kind", Kind.TABS)):
		Kind.HAND:
			var number: int = int(holds) if empty else int(candidate.get("number", NONE))
			if number != NONE:
				out.append(_ask(Ask.HAND, {"staff": number, "hand": NONE if empty else at}))
		Kind.SIGIL:
			var number: int = mirror.on_hand(at)
			if number == NONE:
				return out
			if StringName(holds) != &"":
				out.append(_ask(Ask.SIGIL_TAKE, {"staff": number, "id": StringName(holds)}))
			if not empty:
				out.append(_ask(Ask.SIGIL_PUT, {"staff": number, "id": StringName(candidate["id"])}))
		Kind.RELIC:
			if empty:
				if StringName(holds) != &"":
					out.append(_ask(Ask.RELIC_OFF, {"slot": at}))
			else:
				out.append(_ask(Ask.RELIC_WEAR, {"slot": at, "id": StringName(candidate["id"])}))
		Kind.QUICK:
			if empty:
				if StringName(holds) != &"":
					out.append(_ask(Ask.QUICK_BIND, {"slot": at, "bag": quick_bag(mirror, at), "id": &""}))
			else:
				out.append(_ask(Ask.QUICK_BIND, {"slot": at, "bag": StringName(candidate["bag"]), "id": StringName(candidate["id"])}))
	return out


## A key naming `candidate` (its staff, or its bag and id), so a list keeps its pick as it changes.
static func key_of(candidate: Dictionary) -> String:
	return "%d/%d/%s/%s" % [int(candidate.get("what", What.EMPTY)), int(candidate.get("number", NONE)), candidate.get("bag", &""), candidate.get("id", &"")]


static func _ask(ask: Ask, fields: Dictionary) -> Dictionary:
	var made: Dictionary = {"ask": ask, "staff": NONE, "hand": NONE, "slot": NONE, "bag": &"", "id": &""}
	made.merge(fields, true)
	return made


## The relic slots there may be at most (`SessionRules.MOST_RELIC_SLOTS`): the ones past the run's are
## shown locked ("unlock in the hub").
static func most_relic_slots() -> int:
	return SessionRules.MOST_RELIC_SLOTS


static func _item(bag: StringName, id: StringName, count: int) -> Dictionary:
	return {"what": What.ITEM, "number": NONE, "bag": bag, "id": id, "count": count, "better": 0, "worse": 0}


static func _staff_id(mirror: MirrorScript, number: int) -> StringName:
	var base: StaffBase = mirror.base_of(number)
	return base.id if base != null else &""
