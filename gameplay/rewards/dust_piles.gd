class_name DustPiles
extends RefCounted
## The piles of Runedust on the floor (docs/milestones/meta-progression.md, "Where it comes from", 2;
## meta progression MP5b): what bosses, mini bosses and, rarely, elites drop where they fall, by their
## drops' data (`MetaDrops`, content/meta/drops, looked up in the run's pool). A part of the Rewards
## area (gameplay/rewards/rewards.gd), which calls it from its handlers, finds the feet that take a
## pile and says what changed; state like the area's, walked and snapshotted member by member
## (core/sim/README.md); `new()` with no arguments makes a blank one. It reads no node and says nothing.
##
## - **Which drops** (`drops_of`): the foe's own by its enemy id (`ContentPool.drops_for`), else, for an
##   elite, its biomes' elites' (`elite_drops_for`, by its data's `biomes`). An add (a boss's waves)
##   drops none.
## - **How much** (`amount_of`): the drop's `dust` at the run's scale (`MetaRules.dropped_pile`, the
##   pacts' shares from the ruling's `dust` section: whole numbers, a floor). The party's, never scaled
##   by seats.
## - **At a death** (`MetaDrops.WHEN_DEATH`): laid where it fell, by its `chance` (the run's chance
##   under `PURPOSE`, keyed by the body and counted by `rolls`; a chance of 1 rolls nothing).
## - **At its room's clear** (`WHEN_ROOM_CLEAR`, a mini boss of several bodies): it waits on its home
##   room as it dies (`wait`, once a room and foe; with the blueprints its drops give, MP9, laid with
##   the pile, `BlueprintDrops`), each later body of the room's fight falling there
##   (`fell_in`) and the last piece of its burst (`burst_ended`, its line's last body, an add of no
##   room) moves where it lies; its room's clear makes it due (`clear_room`) and Rewards' step lays it
##   (`due`), so a burst's last piece paid in the same tick is where it lies: one pile, where its last
##   body fell.
## - **Taken** (Rewards' step): the first standing seat (in order) whose driven body's feet come within
##   `REACH` takes it whole (`take`), for the party: shared, first come, nobody waits. What
##   still lies as the party leaves a chamber comes along, for the first seat with a wizard (the owner, 2027-01-02).
## - **Gone** with its world (a new world, a run's start: `clear`); and **barred** from a dev run's
##   tick on (`bar`: the run offers no Runedust, the owner's answer 18): nothing more lies or waits.

## The run's chance's purpose for whether a drop of a chance below 1 drops.
const PURPOSE: StringName = &"dust_drop"
## How near a standing wizard's feet must come to a pile to take it, in pixels: every walk-over
## pickup's (`PickupReach`, MP5d).
const REACH: float = PickupReach.WALK_OVER

## A saved run keeps (`RunKeep`): all of it.
const MOVES: Array[StringName] = [&"next", &"rolls", &"barred"]
const SAVED: Array[StringName] = [&"numbers", &"at", &"amounts", &"next", &"wait_rooms", &"wait_ids", &"wait_due", &"wait_amounts", &"wait_at", &"wait_blueprints", &"rolls", &"barred"]

## The piles lying: each one's number, where it lies and how much, by the same index, in the order laid.
var numbers: PackedInt32Array = PackedInt32Array()
var at: PackedVector2Array = PackedVector2Array()
var amounts: PackedInt32Array = PackedInt32Array()
## The number the next pile laid gets.
var next: int = 0
## The drops waiting for their room's clear: the room, the foe's enemy id, the pile, where the last
## body fell and whether its room is cleared (due at the step), by the same index.
var wait_rooms: PackedInt32Array = PackedInt32Array()
var wait_ids: Array[StringName] = []
var wait_due: PackedByteArray = PackedByteArray()
var wait_amounts: PackedInt32Array = PackedInt32Array()
var wait_at: PackedVector2Array = PackedVector2Array()
## And how many blueprints each lays with its pile (MP9).
var wait_blueprints: PackedInt32Array = PackedInt32Array()
## The chance's rolls made (the counter of `PURPOSE`).
var rolls: int = 0
## Whether the run offers no Runedust (a dev run).
var barred: bool = false


## What is wrong with the lists a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return RunKeep.uneven(self, [[&"numbers", &"at", &"amounts"], [&"wait_rooms", &"wait_ids", &"wait_due", &"wait_amounts", &"wait_at", &"wait_blueprints"]])


## The drops of a dying foe of data `data` (an elite if `elite`) in `pool`; null for none.
static func drops_of(pool: ContentPool, data: EnemyBase, elite: bool) -> MetaDrops:
	if pool == null or data == null:
		return null
	var own: MetaDrops = pool.drops_for(data.id)
	if own != null:
		return own
	return pool.elite_drops_for(data.biomes) if elite else null


## The pile `drops` lays with the pacts' shares `shares_bp`, by `rules`.
static func amount_of(drops: MetaDrops, rules: MetaRules, shares_bp: int) -> int:
	if drops == null:
		return 0
	return MetaRules.dropped_pile(drops.dust, shares_bp) if rules != null else drops.dust


## Lay a pile of `amount` at `where`: its number (-1: none laid, barred or empty).
func lay(where: Vector2, amount: int) -> int:
	if barred or amount <= 0:
		return -1
	var number: int = next
	next += 1
	numbers.append(number)
	at.append(where)
	amounts.append(amount)
	return number


## The pile at index `index` taken: gone from the floor.
func take(index: int) -> void:
	numbers.remove_at(index)
	at.remove_at(index)
	amounts.remove_at(index)


## The drops of the foe `id` (its enemy id; a pile of `amount` and `blueprints` blueprints) wait for
## room `room`'s clear, lying where its body fell (`where`); once a room and foe (a second body of it
## moves where it lies).
func wait(room: int, id: StringName, amount: int, where: Vector2, blueprints: int = 0) -> void:
	if barred or (amount <= 0 and blueprints <= 0):
		return
	for i in wait_rooms.size():
		if wait_rooms[i] == room and wait_ids[i] == id:
			wait_at[i] = where
			return
	wait_rooms.append(room)
	wait_ids.append(id)
	wait_amounts.append(amount)
	wait_at.append(where)
	wait_due.append(0)
	wait_blueprints.append(maxi(blueprints, 0))


## Whether the drops of the foe `id` already wait for room `room`'s clear (a later body of it rolls
## nothing more).
func waits_for(room: int, id: StringName) -> bool:
	for i in wait_rooms.size():
		if wait_rooms[i] == room and wait_ids[i] == id:
			return true
	return false


## A body fell at `where` in room `room`: a pile waiting on that room lies there now (its last body).
func fell_in(room: int, where: Vector2) -> void:
	for i in wait_rooms.size():
		if wait_rooms[i] == room:
			wait_at[i] = where


## The last piece of the foe `id`'s burst fell at `where`: a pile waiting for that foe lies there now.
func burst_ended(id: StringName, where: Vector2) -> void:
	for i in wait_ids.size():
		if wait_ids[i] == id:
			wait_at[i] = where


## Room `room` was cleared: the piles waiting on it are due (laid at the next `due`).
func clear_room(room: int) -> void:
	for i in wait_rooms.size():
		if wait_rooms[i] == room:
			wait_due[i] = 1


## The piles due (their rooms cleared), as [where, amount, blueprints, room] rows, in the order they
## came; they wait no more. Empty, allocating nothing, when none is.
func due() -> Array[Array]:
	var found: Array[Array] = []
	if not wait_due.has(1):
		return found
	var i: int = 0
	while i < wait_rooms.size():
		if wait_due[i] == 1:
			found.append([wait_at[i], wait_amounts[i], wait_blueprints[i], wait_rooms[i]])
			wait_rooms.remove_at(i)
			wait_ids.remove_at(i)
			wait_amounts.remove_at(i)
			wait_at.remove_at(i)
			wait_due.remove_at(i)
			wait_blueprints.remove_at(i)
		else:
			i += 1
	return found


## Every pile and wait gone (its world went); the area says each lying one gone first.
func clear() -> void:
	numbers.clear()
	at.clear()
	amounts.clear()
	wait_rooms.clear()
	wait_ids.clear()
	wait_amounts.clear()
	wait_at.clear()
	wait_due.clear()
	wait_blueprints.clear()


## The run offers no Runedust from now on (a dev run): nothing more is laid or waits; the area takes
## up what lies (`clear`, said first).
func bar() -> void:
	barred = true
