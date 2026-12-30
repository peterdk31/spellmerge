class_name GroundItem
extends RefCounted
## One item on the ground (items I6, docs/milestones/items.md, "The ground"): a row of the Items
## area (gameplay/items/items.gd). Its number (handed out once a run, never again), where it lies
## and its stack. Not a body: nothing hits, pushes or is blocked by it. State, walked and
## snapshotted member by member (core/sim/README.md); `new()` with no arguments makes a blank one.

## A saved run keeps (`RunKeep`): all but whose feet are on it.
const SAVED: Array[StringName] = [&"number", &"at", &"stack", &"title", &"walk_over"]
const ANEW: Array[StringName] = [&"waits_for"]

## Its number on the ground (`ground_item_changed`, `item_take_requested` name it).
var number: int = -1
## Where it lies, in room pixels.
var at: Vector2 = Vector2.ZERO
## What it is (one copy: no piles on the ground, owner 2026-11-13).
var stack: ItemStack = null
## The name it is shown by while it lies there: a premade staff's own (`StaffItem.shown_name`);
## empty: its content's.
var title: String = ""
## The actor it was dropped from, while that actor's feet have not yet left it (`PickupRule`'s
## WALK_REACH): it is not walked over by that actor till then, so a drop at the feet stays down.
## NO_ACTOR (-1) for none.
var waits_for: int = -1
## Taken by walking over it, as a coin is (`PickupRule.walks_over`), whatever its kind: a foe's walk-over
## drop (`walk_over_drop_requested`; meta progression MP6b, a Mending Drops potion).
var walk_over: bool = false


## A row numbered `of_number` holding `of_stack` at `where`, shown as `shown` (empty: its content's),
## taken by walking over it when `walked` (else as its kind is: `PickupRule.walks_over`).
static func make(of_number: int, where: Vector2, of_stack: ItemStack, shown: String = "", walked: bool = false) -> GroundItem:
	var made := GroundItem.new()
	made.number = of_number
	made.at = where
	made.stack = of_stack
	made.title = shown
	made.walk_over = walked
	return made


## A stack for a saved run to read into (`RunKeep`).
func saved_blank(_member: StringName) -> Object:
	return ItemStack.new()
