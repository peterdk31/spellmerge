class_name IsleGifts
extends RefCounted
## What an island across a gap gives (docs/milestones/across-the-void.md; `isle_gifts_due`, Flow's
## `Isles`): a part of the Rewards area (gameplay/rewards/rewards.gd), which hands it the tables, the
## cards and the odds, keeps the offers and says what changed.
##
## - **Chests** (`roll_chest`): one a seat, once a room (`mark`), a tier richer than its room's would be
##   (its table's `RewardTable.richer`). Each lies `across` (`RewardOffer.across`) till the bridge is up:
##   opened only by a body that crossed to it (`may_open`), an ordinary chest once the bridge rose, and
##   lost, never waiting, when the party leaves for good without (a chamber run).
## - **Pedestals** (`roll_pedestals`): one relic and one staff, the same for the party, first come.
##
## Every roll is under purposes of its own, keyed and counted by the seat and the room alone, so an
## island never shifts another roll, whatever order the party visits the rooms in. State: which seats
## had which room's chest.

const RegistryScript := preload("res://core/registry/registry.gd")
const CHEST_PURPOSE: StringName = &"isle_chest"
const CHEST_CARD_PURPOSE: StringName = &"isle_chest_card"
const CHEST_TIER_PURPOSE: StringName = &"isle_chest_tier"
const CHEST_STAFF_PURPOSE: StringName = &"isle_chest_staff"
const PEDESTAL_PURPOSE: StringName = &"isle_pedestal"
const PEDESTAL_CARD_PURPOSE: StringName = &"isle_pedestal_card"
const PEDESTAL_STAFF_PURPOSE: StringName = &"isle_pedestal_staff"
## What the pedestals hold, in order.
const PEDESTALS: Array[StringName] = [ItemKinds.RELIC, ItemKinds.STAFF]

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"rooms", &"seats"]

## The rooms whose chests were given, and to which seats (a bit a seat), by the same index.
var rooms: PackedInt32Array = PackedInt32Array()
var seats: PackedInt32Array = PackedInt32Array()


## What is wrong with the lists a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return RunKeep.uneven(self, [[&"rooms", &"seats"]])


func clear() -> void:
	rooms.clear()
	seats.clear()


## Seat `seat` gets room `room`'s chest: false when it had it.
func mark(room: int, seat: int) -> bool:
	var at: int = rooms.find(room)
	if at < 0:
		at = rooms.size()
		rooms.append(room)
		seats.append(0)
	if seats[at] & (1 << seat) != 0:
		return false
	seats[at] |= 1 << seat
	return true


## `offer` filled as seat `seat`'s chest of room `room`: `count` choices from `table` by `odds`,
## its staffs the run's `place`th place's.
static func roll_chest(offer: RewardOffer, table: RewardTable, count: int, sim: Sim, seat: int, room: int, cards: RewardCards, odds: ChestOdds, registry: RegistryScript, place: int) -> void:
	RewardRoll.fill(offer, table, count, sim, seat, room, cards, CHEST_PURPOSE, CHEST_CARD_PURPOSE, [], odds)
	StaffLines.roll_into(offer, 0, registry, sim, CHEST_STAFF_PURPOSE, seat, room * RewardRoll.MOST, place)


## What room `room`'s pedestals hold, one choice each in PEDESTALS' order (fewer when `table` has no line
## of a kind).
static func roll_pedestals(table: RewardTable, sim: Sim, room: int, cards: RewardCards, registry: RegistryScript, place: int) -> RewardOffer:
	var all := RewardOffer.new()
	for at in PEDESTALS.size():
		var one := RewardOffer.new()
		RewardRoll.fill(one, table, 1, sim, room, at, cards, PEDESTAL_PURPOSE, PEDESTAL_CARD_PURPOSE, [], null, PEDESTALS[at])
		if one.size() == 0 or one.kinds[0] != PEDESTALS[at]:
			continue
		StaffLines.roll_into(one, 0, registry, sim, PEDESTAL_STAFF_PURPOSE, room, at, place)
		all.add(one.kinds[0], one.ids[0], one.counts[0])
		all.set_stack(all.size() - 1, one.stack_of(0))
	return all


## Whether a body whose feet are at `feet` may open `offer`: any chest but one across a gap, which it
## must be within `reach` of.
static func may_open(offer: RewardOffer, feet: Vector2, reach: float) -> bool:
	return not offer.across or feet.distance_to(offer.at) <= reach
