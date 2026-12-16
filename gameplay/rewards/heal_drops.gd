class_name HealDrops
extends RefCounted
## The foes' healing drops on the floor (docs/milestones/meta-progression.md, "Balance": the
## Runekeeper's Mending Drops; meta progression MP6): a small healing potion a foe drops where it falls,
## by the `heal_drop` run stat's chance (0 by default: none until the boon is built; `Loot.heals`). A
## part of the Rewards area (gameplay/rewards/rewards.gd), which lays them, finds the feet that take
## one and says what changed; state like the area's, walked and snapshotted member by member
## (core/sim/README.md); `new()` with no arguments makes a blank one. It reads no node and says nothing.
##
## - **Taken by walking over it** (`REACH`, every walk-over pickup's `PickupReach.WALK_OVER`): by the
##   first standing seat (in order) whose wizard is hurt and whose feet come within it, healed by
##   `MetaRules.heal_drop_health` (through Combat, `health_gift_requested`). A wizard at full health
##   walks over it and leaves it lying, for whoever needs it: shared, first come, nobody waits.
## - **Gone** with its world (a new world, a run's start: `clear`).

## How near a hurt standing wizard's feet must come to a drop to take it, in pixels: every walk-over
## pickup's (`PickupReach`, MP5d).
const REACH: float = PickupReach.WALK_OVER

## The drops lying: each one's number and where it lies, by the same index, in the order laid.
var numbers: PackedInt32Array = PackedInt32Array()
var at: PackedVector2Array = PackedVector2Array()
## The number the next drop laid gets.
var next: int = 0


## Lay a drop at `where`: its number.
func lay(where: Vector2) -> int:
	var number: int = next
	next += 1
	numbers.append(number)
	at.append(where)
	return number


## The drop at index `index` taken: gone from the floor.
func take(index: int) -> void:
	numbers.remove_at(index)
	at.remove_at(index)


## Every drop gone (its world went); the area says each one gone first.
func clear() -> void:
	numbers.clear()
	at.clear()
