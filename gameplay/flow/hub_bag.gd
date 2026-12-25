class_name HubBag
extends RefCounted
## The hub's bag for trying builds (meta progression MP9b, docs/milestones/meta-progression.md; the
## owner, 2026-12-16: "the hub's bag holds only the cards this save has unlocked, so unlocking a card
## also lets you try it in the hub"). Flow's state (it holds one): hashed and snapshotted.
##
## - **Lent, never given** (`lend_to`): each wizard in the hub is lent COPIES of every card the run's
##   pool holds (`Sim.pool_of`: the save's unlocks; every card with a meta of everything) beside the
##   build it wears (`Inventory.lend_cards`), as it is made there and each time it wears a build. A
##   lent copy is played and built with as any, but a wizard's loadout never carries it
##   (`Inventory.loadout`), so the run from the circle starts with what the build and the hub gave it,
##   never the hub's bag. Never in a run.
## - **Built at the table, there at once** (`card_built`): a card's blueprint built in the hub
##   (`meta_built`, Progression's, at the place command's tick: deterministic) is kept here (`built`) and
##   lent to every wizard in the hub at once; a wizard made in the hub later is lent it too, until the
##   hub begins again (`begin`), whose pool holds it from then on.

const RegistryScript := preload("res://core/registry/registry.gd")

## The copies of each card lent.
const COPIES: int = Inventory.DEV_COPIES
## The registry kind of what is lent.
const CARD: StringName = ItemKinds.CARD

## The cards built at the blueprint table since the hub began, in the order built (not in its pool,
## which was made as the hub began).
var built: Array[StringName] = []


## The hub (or a run) begins: nothing built since.
func begin() -> void:
	built.clear()


## Lend `inventory` (a wizard's in the hub) COPIES of every card of `pool` and of every card built
## since the hub began, in that order. Nothing for no inventory.
func lend_to(inventory: Inventory, pool: ContentPool) -> void:
	if inventory == null:
		return
	var counts: Dictionary = {}
	if pool != null:
		for id: StringName in pool.cards().ids:
			counts[id] = COPIES
	for id: StringName in built:
		counts[id] = COPIES
	inventory.lend_cards(counts)


## Entry `id` was built (`meta_built`): true, and it is kept in `built`, when it is a card of
## `content` that `pool` holds not and was not built before, so Flow lends it (`lend_card`) to every
## wizard in the hub; false for anything else (a hub entry, a relic, a sigil).
func card_built(id: StringName, content: RegistryScript, pool: ContentPool) -> bool:
	if content == null or built.has(id) or (pool != null and pool.allows(CARD, id)):
		return false
	if ItemKinds.content(CARD, id, content) == null:
		return false
	built.append(id)
	return true


## Lend `inventory` COPIES of card `id` (one built since the hub began). Nothing for no inventory.
static func lend_card(inventory: Inventory, id: StringName) -> void:
	if inventory != null:
		inventory.lend_cards({id: COPIES})


## `body`'s Inventory, set up or not yet (a wizard being made: among its children), or null.
static func inventory_of(body: Node) -> Inventory:
	var actor := body as Actor
	if actor == null:
		return null
	return actor.inventory if actor.is_set_up() else _inventory_among_children(actor)


## The Inventory among the children of a body not set up yet (a wizard being made, out of the tree).
static func _inventory_among_children(body: Node) -> Inventory:
	for child in body.get_children():
		if child is Inventory:
			return child as Inventory
	return null
