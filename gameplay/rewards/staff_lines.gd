class_name StaffLines
extends RefCounted
## Rolled staffs on reward lines (docs/milestones/run-loop.md, RL5b, "Rolled staffs"): a chest's or an
## altar's line of `kind = staff` whose `id` names a roll tier (`content/staff_rolls/<id>.tres`) gives a
## staff rolled by that tier's rules (`StaffRoll.roll`), not a content staff. Once a roll has picked its
## lines (`RewardRoll.fill`), `roll_into` rolls each such choice's staff with the caller's purpose and
## key (a chest's `staff_roll_chest` by seat, its reroll's `staff_roll_reroll` by seat, a shop's
## `staff_roll_shop` by room), counted on, so no source's roll shifts another's. A staff's price at an
## altar is its numbers' worth (`price_of`).
##
## Static only; it keeps nothing. Its callers (the area, `Altars`) keep the counts.

const RegistryScript := preload("res://core/registry/registry.gd")

## The run's chance's purposes of a chest's staffs, a chest's reroll's (apart, so a reroll never shifts
## the seat's later chests) and a shop's.
const CHEST_PURPOSE: StringName = &"staff_roll_chest"
const REROLL_PURPOSE: StringName = &"staff_roll_reroll"
const SHOP_PURPOSE: StringName = &"staff_roll_shop"
## A rolled staff's price at an altar, before a buyer's `price_scale`: from PRICE_LOW for a staff
## worth nothing (`StaffRoll.value` 0) to PRICE_HIGH for one best at everything (1), so a common staff
## (worth about half) costs about a rare card and a fabled
## one near twice that; each card on it adds its card's price (`Altars.card_price` by its complexity)
## and each sigil SIGIL_PRICE (a sigil's at an altar, `content/rewards/shelf.tres`).
const PRICE_LOW: int = 6
const PRICE_HIGH: int = 37
const SIGIL_PRICE: int = 15


## The rules of the roll tier a line of `kind` `id` names (a staff line whose id is a roll tier), or
## null for any other line (a content staff's included).
static func rules_of(kind: StringName, id: StringName, registry: RegistryScript) -> StaffRollRules:
	if kind != ItemKinds.STAFF or id == &"" or registry == null:
		return null
	return registry.get_resource(StaffRoll.FOLDER, id) as StaffRollRules


## Each choice of `offer` from `from` on that names a roll tier and holds no staff yet gets its staff,
## rolled with `sim` under `purpose` and `key`, the `counter`th roll on. Returns the counter after the
## last roll (`counter` when none was made). Its card and sigil are the run's pool's (`Sim.pool_of`), its numbers
## as good as the run's `place`th place rolls them (`StaffGrowth`).
static func roll_into(offer: RewardOffer, from: int, registry: RegistryScript, sim: Sim, purpose: StringName, key: int, counter: int, place: int = StaffGrowth.FIRST) -> int:
	if sim == null:
		return counter
	for choice in range(maxi(from, 0), offer.size()):
		if offer.stack_of(choice) != null:
			continue
		var rules: StaffRollRules = rules_of(offer.kinds[choice], offer.ids[choice], registry)
		if rules == null:
			continue
		var stack: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(sim, purpose, key, counter), sim.pool_of(registry), place)
		counter += 1
		offer.set_stack(choice, stack)
	return counter


## What the staff `numbers` is strongest at (`StaffRoll.strongest`, by every roll tier's words).
static func strongest(numbers: StaffNumbers, registry: RegistryScript) -> StringName:
	var rules: Array[StaffRollRules] = []
	if registry != null:
		rules.assign(registry.get_all(StaffRoll.FOLDER))
	return StaffRoll.strongest(numbers, rules)


## What a rolled staff `stack` costs at an altar before a buyer's `price_scale`: by its numbers' worth
## (`StaffRoll.value`), its cards' prices among `cards` and SIGIL_PRICE a sigil; 1 at least.
static func price_of(stack: ItemStack, cards: RewardCards) -> int:
	if stack == null or stack.staff == null:
		return 1
	var price: int = roundi(lerpf(float(PRICE_LOW), float(PRICE_HIGH), StaffRoll.value(stack.numbers())))
	for slot in stack.cards.size():
		var id: StringName = stack.cards[slot]
		var at: int = cards.ids.find(id) if cards != null and id != &"" else -1
		if at >= 0:
			price += Altars.card_price(cards.complexities[at], stack.level_at(slot))
	price += SIGIL_PRICE * stack.sigils.size()
	return maxi(price, 1)
