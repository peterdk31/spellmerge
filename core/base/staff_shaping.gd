class_name StaffShaping
extends RefCounted
## What the sigils on a staff make of every spell it casts (`SigilBase.shapes`, docs/milestones/kept-staffs.md, "One
## rule: a staff's power is a sigil"): the cards they add to each (`SigilBase.grafts`), and how much harder each empty
## slot makes them (`SigilBase.empty_slot_damage`) and what its strikes send flying (`SigilBase.edge`). Handed to the compiler beside the staff's own data, which knows
## nothing of it. Made by `of`; never changed after.
##
##     var shaping: StaffShaping = StaffShaping.of(sigils)   # null: none of them shapes a spell
##     spells.compile_staff(cards, staff, 1.0, -1, levels, relics, false, shaping)

## The sigils that shape its spells, in the order put on.
var sigils: Array[SigilBase] = []
## How many slots of the staff hold no card; -1: as many as the cards compiled leave. Told where those are not the
## staff's own (a copied spell, an element lent).
var empty_slots: int = -1
## What tells it from any other, for a cache of compiled staffs.
var key: String = ""


## What `on`, the sigils of one staff, make of its spells; null when none shapes any.
static func of(on: Array[SigilBase], empty: int = -1) -> StaffShaping:
	var made: StaffShaping = null
	for sigil: SigilBase in on:
		if sigil != null and sigil.shapes():
			if made == null:
				made = StaffShaping.new()
			made.sigils.append(sigil)
			made.key += "%s," % sigil.id
	if made != null:
		made.empty_slots = empty
		made.key += str(empty)
	return made


## The same sigils on other cards (a preview's): its empty slots are those cards'.
func on_other_cards() -> StaffShaping:
	return of(sigils)


## What every spell's damage is times, with `cards` in the staff's `slots`.
func damage(cards: Array[StringName], slots: int) -> float:
	var share: float = 0.0
	for sigil: SigilBase in sigils:
		share += sigil.empty_slot_damage
	return 1.0 + share * float(empty_slots if empty_slots >= 0 else empty_of(cards, slots))


## What the staff's strikes send flying, null for nothing (the first of its sigils that has one).
func edge() -> FlyingEdge:
	for sigil: SigilBase in sigils:
		if sigil.edge != null:
			return sigil.edge
	return null


## How many of the first `slots` slots hold none of `cards` (ids by slot).
static func empty_of(cards: Array[StringName], slots: int) -> int:
	var empty: int = slots
	for slot in mini(cards.size(), slots):
		if cards[slot] != &"":
			empty -= 1
	return empty
