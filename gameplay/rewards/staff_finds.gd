class_name StaffFinds
extends RefCounted
## The staffs that are found, not rolled (docs/milestones/wizard-boss.md, "What you get"): a content staff behind a
## deed (`StaffBase.deed`), which lies in chests only on a save that did the deed (the run's meta: the host's). A part
## of the Rewards area (gameplay/rewards/rewards.gd), which hands it each chest's offer once its staffs are rolled.
##
## - **As rare as a fabled staff:** a chest's staff rolled by the fabled rules is the find instead half the time
##   (SHARE), so it lies wherever such a one can. By its line, not its look: later in a run more staffs look fabled
##   (`StaffGrowth`), and it would lie in nearly every chest.
## - **At most once a run** (`lain`).
## - **Sure the first time:** while it never lay on that save (`ContentPool.is_new_find`), the run's first chest holds it,
##   in place of a staff there, else of its last choice.
##
## Each roll is under a purpose of its own, keyed by the seat and counted here, and is made only while a find may lie, so
## a run without one rolls as ever. State, walked and snapshotted member by member (core/sim/README.md).

const PURPOSE: StringName = &"staff_find"
const SHARE: float = 0.5
const FABLED: StringName = &"fabled"

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"lain", &"_rolls"]

## The finds that lay this run, and the rolls made.
var lain: Array[StringName] = []
var _rolls: int = 0


## Seat `seat`'s chest `offer`, rolled and not yet said, holds a find now if one falls to it: its id (empty: none).
func put_into(offer: RewardOffer, seat: int, pool: ContentPool, sim: Sim) -> StringName:
	if offer.size() == 0:
		return &""
	for find: StaffBase in pool.staff_finds():
		if lain.has(find.id):
			continue
		var choice: int = _first_place(offer) if pool.is_new_find(find.id) else _fabled_place(offer, seat, sim)
		if choice < 0:
			continue
		offer.replace(choice, ItemStack.of_staff(find))
		lain.append(find.id)
		return find.id
	return &""


## Where a sure find goes: the first rolled staff's place, else the last choice's.
static func _first_place(offer: RewardOffer) -> int:
	for choice in offer.size():
		if _is_rolled_staff(offer, choice):
			return choice
	return offer.size() - 1


## The first staff of a fabled line whose roll says it is the find instead (-1: none).
func _fabled_place(offer: RewardOffer, seat: int, sim: Sim) -> int:
	for choice in offer.size():
		if not _is_rolled_staff(offer, choice) or offer.ids[choice] != FABLED:
			continue
		var roll: float = sim.chance(PURPOSE, seat, _rolls)
		_rolls += 1
		if roll < SHARE:
			return choice
	return -1


static func _is_rolled_staff(offer: RewardOffer, choice: int) -> bool:
	var stack: ItemStack = offer.stack_of(choice)
	return stack != null and stack.kind == ItemKinds.STAFF and stack.rolled != null
