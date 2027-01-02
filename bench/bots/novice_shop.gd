extends "res://bench/bots/bot_shop.gd"
## A beginner's shopping (bench/bots/novice.gd): as the other bot's, but when hurt a mending potion comes first, the one that
## mends most of those it can pay for, and it saves nothing for a merge later.

## Below this share of its health it wants to mend (it drinks below it too, out of a fight).
const HURT: float = 0.6


## A room's pool is told as its door is gone through, at times before the new wizard's first step (a new wizard stands behind
## every door of a chamber run), which forgets everything: what was shown is still to be seen. A new world forgets the pools
## itself (`fountain_changed`).
func reset() -> void:
	var areas: Dictionary[int, Rect2] = _pool_areas.duplicate()
	var left: Dictionary[int, float] = _pool_left.duplicate()
	super.reset()
	_pool_areas.assign(areas)
	_pool_left.assign(left)


func ware_wanted(wizard: Actor, items: Array[Dictionary], coins: int, fits: Dictionary, card_room: bool) -> int:
	var bag: StringName = ItemKinds.bag_of(ItemKinds.POTION)
	if wizard.health != null and wizard.health.health < wizard.health.max_health * HURT:
		var heals: Dictionary[StringName, float] = {}
		for item: Dictionary in items:
			var use: ItemUse = wizard.inventory.use_of(bag, item["id"]) if item["kind"] == ItemKinds.POTION else null
			if use != null and use.heal > 0.0 and not _given_up.has(_key_of(Kind.BUY, int(item["number"]), &"", CardLevels.FIRST)):
				heals[item["id"]] = use.heal
		var mend: int = pick_mend(items, coins, heals)
		if mend >= 0:
			return mend
	return pick_buy(items, coins, 0, fits, _bought_altars, _given_up, card_room)


## The index among `items` (each `price`, `kind`, `id`) of the potion that mends most (`heals`, by id) for `coins` or fewer, or
## -1; the first of two alike. Pure.
static func pick_mend(items: Array[Dictionary], coins: int, heals: Dictionary[StringName, float]) -> int:
	var best: int = -1
	for at in items.size():
		if items[at]["kind"] != ItemKinds.POTION or not heals.has(items[at]["id"]) or int(items[at]["price"]) > coins or int(items[at]["price"]) <= 0:
			continue
		if best < 0 or heals[items[at]["id"]] > heals[items[best]["id"]]:
			best = at
	return best
