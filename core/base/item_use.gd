class_name ItemUse
extends Resource
## What using an item does (the owner, 2026-11-20): the one place that says it. **An item is usable
## exactly when it has a use** (`ItemContent.use_of()`, `ItemKinds.usable`): only then is it used
## from the bag or bound to a d-pad arm. A use says what it does (its health gift, which the player
## controller applies through Combat: `health_gift_requested`; or a pocket world's portal opened
## where it is used, `opens_pocket`), whether it is `consumed` (one copy
## taken: a potion) or kept, and its `cooldown` (a kept active relic recharges for it, its passive
## stat changes staying with it). Read-only data; a potion's is made from its own numbers
## (`PotionBase`, `drink`), a relic's is its `active_use`. **A new kind of effect is a `UseEffect`** (a
## script of its own, named by `effect`), never a field here.
##
## **Kept by default** (the owner, 2026-11-20): `consumed` is false unless a use says otherwise, and
## this field's default is the one place that says so; a potion's drink says it is consumed
## (`drink`). A kept use recharges, so it needs a cooldown above 0 (`problems`); a relic's use is
## never consumed (`RelicBase.problems`). The recharge itself is the item's, not its holder's
## (`ItemStack.recharge_left`).
##
##     var drink := ItemUse.drink(30.0, 0.0)
##     if not drink.wasted_on(health, most): ...

## The health a use heals.
@export_range(0.0, 999.0) var heal: float = 0.0
## The most health a use adds (and as much health).
@export_range(0.0, 999.0) var more_most: float = 0.0
## Whether a use takes one copy (a potion), or keeps it (an active relic: the default).
@export var consumed: bool = false
## Seconds after a use before it can be used again (0: at once), counted down with the simulation's
## delta (the inventory's `step`).
@export_range(0.0, 600.0) var cooldown: float = 0.0
## Whether a use opens a pocket world's portal where its user stands (open-world OW13, a rift shard:
## the player controller's `pocket_open_requested`, which Flow answers).
@export var opens_pocket: bool = false
## What a use does to its user's body (a vanish, a hover: `UseEffect`), or null.
@export var effect: UseEffect = null


## A drink (a potion's use): heals `heals` and adds `adds` most health, consumed, with no cooldown.
static func drink(heals: float, adds: float) -> ItemUse:
	var made := ItemUse.new()
	made.heal = heals
	made.more_most = adds
	made.consumed = true
	return made


## A kept use (an active relic's): heals `heals` and adds `adds` most health, recharging for
## `every` seconds after each use.
static func kept(heals: float, adds: float, every: float) -> ItemUse:
	var made := ItemUse.new()
	made.heal = heals
	made.more_most = adds
	made.cooldown = every
	return made


## True when it does something at all.
func does_something() -> bool:
	return heal > 0.0 or more_most > 0.0 or opens_pocket or effect != null


## True when a use gives its user health (a heal or most health: Combat's `health_gift_requested`).
func gives_health() -> bool:
	return heal > 0.0 or more_most > 0.0


## True when a use of it does nothing for a body at `health` of `most`: it only heals, and the body
## is whole (so a use is refused, not wasted). A use that opens a pocket or has an effect is never wasted so.
func wasted_on(health: float, most: float) -> bool:
	return not opens_pocket and effect == null and more_most <= 0.0 and health >= most


## What is wrong with it, one line each, `owner_name` the item it is the use of (with how to fix it).
func problems(owner_name: String) -> PackedStringArray:
	var found := PackedStringArray()
	if not does_something():
		found.append("%s has a use that does nothing: give it a heal, more_most, opens_pocket or an effect, or remove the use so it is not usable." % owner_name)
	if cooldown < 0.0:
		found.append("%s has a use with a negative cooldown (%s): make it 0 or more." % [owner_name, cooldown])
	elif not consumed and cooldown <= 0.0:
		found.append("%s has a kept use (not consumed) with no cooldown, so it could be used every tick: give it a cooldown above 0 seconds." % owner_name)
	if effect != null:
		for problem in effect.problems():
			found.append("%s has a use whose effect is wrong: %s" % [owner_name, problem])
	return found
