class_name BlueprintDrops
extends RefCounted
## The blueprints on the floor (docs/milestones/meta-progression.md, "Blueprints"; decision 6, answers
## 19, 23, 24; meta progression MP9): what bosses, mini bosses and, rarely, elites drop where they fall,
## by their drops' data (`MetaDrops.blueprints`, content/meta/drops, looked up in the run's pool). Each
## is the sheet of one card, relic or sigil the save has not found the blueprint of
## (`ContentPool.blueprints_unfound`), drawn in that thing's tier. A part of the Rewards area
## (gameplay/rewards/rewards.gd), which calls it from its handlers, rolls which (`Loot.blueprints`),
## finds the feet that take one and says what changed; state like the area's, walked and snapshotted
## member by member (core/sim/README.md); `new()` with no arguments makes a blank one. It reads no node
## and says nothing.
##
## - **Never twice a run** (`open_of`): an id laid this run (`given`, lying or taken) is never laid
##   again, so two sheets of one thing never lie at once and a taken one is not met again.
## - **Taken** (Rewards' step): the first standing seat (in order) whose driven body's feet come within
##   `REACH` takes it, for the save (`blueprint_taken`: Progression keeps it at once): shared, first
##   come, nobody waits. It takes no bag slot. What still lies as the party leaves a chamber comes along, as the
##   piles of Runedust do.
## - **Gone** with its world (a new world, a run's start: `clear`, the ids given kept for the run), and
##   **barred** from a dev run's tick on or once the run's outcome is reached (`bar`: nothing more lies;
##   the owner's answers 18 and 41, as the piles of Runedust).

## How near a standing wizard's feet must come to a blueprint to take it, in pixels: every walk-over
## pickup's (`PickupReach`, MP5d).
const REACH: float = PickupReach.WALK_OVER
## Where the blueprints of one drop lie round where the foe fell, in order (pixels): never on its pile
## of Runedust, which lies where it fell.
const SPREAD: PackedVector2Array = [Vector2(-14.0, -8.0), Vector2(14.0, -8.0), Vector2(0.0, 14.0), Vector2(-14.0, 10.0), Vector2(14.0, 10.0)]

## A saved run keeps (`RunKeep`): all of it.
const MOVES: Array[StringName] = [&"next", &"given", &"barred"]
const SAVED: Array[StringName] = [&"numbers", &"at", &"ids", &"tiers", &"next", &"given", &"barred"]

## The sheets lying: each one's number, where it lies, its item's id and tier, by the same index, in
## the order laid.
var numbers: PackedInt32Array = PackedInt32Array()
var at: PackedVector2Array = PackedVector2Array()
var ids: Array[StringName] = []
var tiers: PackedInt32Array = PackedInt32Array()
## The number the next sheet laid gets.
var next: int = 0
## The ids laid this run, lying or taken (never laid again).
var given: Array[StringName] = []
## Whether nothing more is laid (a dev run, or the run's outcome reached).
var barred: bool = false


## What is wrong with the lists a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return RunKeep.uneven(self, [[&"numbers", &"at", &"ids", &"tiers"]])


## The ids of `unfound` (the run's pool's blueprints not found, in id order) not laid this run, in order.
func open_of(unfound: Array[StringName]) -> Array[StringName]:
	if given.is_empty():
		return unfound.duplicate()
	var out: Array[StringName] = []
	for id: StringName in unfound:
		if not given.has(id):
			out.append(id)
	return out


## Lay the blueprint of `id` (tier `tier`) at `where`: its number (-1: none laid, barred or no id).
func lay(where: Vector2, id: StringName, tier: int) -> int:
	if barred or id == &"":
		return -1
	var number: int = next
	next += 1
	numbers.append(number)
	at.append(where)
	ids.append(id)
	tiers.append(tier)
	if not given.has(id):
		given.append(id)
	return number


## The sheet at index `index` taken: gone from the floor.
func take(index: int) -> void:
	numbers.remove_at(index)
	at.remove_at(index)
	ids.remove_at(index)
	tiers.remove_at(index)


## Every sheet lying gone (its world went); the area says each one gone first. The ids given stay.
func clear() -> void:
	numbers.clear()
	at.clear()
	ids.clear()
	tiers.clear()


## Nothing more is laid from now on (a dev run, the run's outcome); the area takes up what lies
## (`clear`, said first).
func bar() -> void:
	barred = true
