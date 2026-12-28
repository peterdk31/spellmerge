class_name ItemUses
extends RefCounted
## Using an item a body holds: the one way, whoever drives the body (a player's press, an AI's plan;
## the owner, 2026-12-22: an enemy's relics are used as a wizard's are). What the use does is its data's
## (`ItemUse`); what cannot be used now is refused with the words a player is told, and nothing is spent.

const EventsScript := preload("res://core/events/events.gd")

const NO_ITEM: String = "You don't have that."
const NO_USE: String = "You can't use that."
const NOT_WORN: String = "Wear that relic to use it."
const NO_CHARGE: String = "That is still recharging."
const NO_NEED: String = "You are already at full health."


## Why `body` cannot use its item `id` of `bag` now, in words for its player; empty when it can.
static func refusal(body: Actor, bag: StringName, id: StringName) -> String:
	var inventory: Inventory = body.inventory
	if inventory == null or inventory.count_of(bag, id) < 1:
		return NO_ITEM
	var use: ItemUse = inventory.use_of(bag, id)
	if use == null:
		return NO_USE
	if not inventory.in_use(bag, id):
		# Only a worn relic does anything (the owner, 2026-12-07).
		return NOT_WORN
	if inventory.recharge_left(bag, id) > 0.0:
		return NO_CHARGE
	if body.is_gone() or body.is_polymorphed():
		return UseEffect.NOT_NOW
	var why: String = use.effect.refusal(body) if use.effect != null else ""
	if why != "":
		return why
	return NO_NEED if body.health == null or use.wasted_on(body.health.health, body.health.max_health) else ""


## `body` uses its item `id` of `bag`, which `refusal` had nothing against: one copy taken when the use
## is consumed (a potion), kept and recharging for its cooldown when not (an active relic).
static func use(body: Actor, bag: StringName, id: StringName, bus: EventsScript) -> void:
	var inventory: Inventory = body.inventory
	var use_data: ItemUse = inventory.use_of(bag, id)
	if bus == null or (use_data.consumed and not inventory.take(bag, id, 1)):
		return
	inventory.start_recharge(bag, id, use_data.cooldown)
	if use_data.gives_health():
		bus.health_gift_requested.emit(body.id, use_data.heal, use_data.more_most)
	if use_data.effect != null:
		use_data.effect.begin(body)
	if use_data.opens_pocket:
		# A rift shard (open-world OW13): Flow opens a pocket's portal where the body stands, or lays the
		# shard back down there and says why.
		bus.pocket_open_requested.emit(body.id, body.place(), ItemKinds.kind_in(bag, id), id)
