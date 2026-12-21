extends RefCounted
## A hub save with ordinary staffs, for the screenshots of the Equipment panel and its "before"
## (the dev hub's staffs have 20 slots and a million mana, `dev_hub.gd`): Curl, Star, Moon and Crystal
## staffs on RB, RT, LB and LT with a few cards; in the bag two rolled staffs (a Keen Crystal staff and a
## Swift Moon staff: the content staffs' base stats are all alike, so a comparison of two shows
## nothing), a handful of cards, four relics (two worn), three sigils (two on RB's staff), three potions
## on the quick slots, 137 coins and 2 keys.
##
##     flow.set(&"mode", &"hub")
##     flow.call("start_run", 0, EquipmentSave.party())
##     EquipmentSave.fill((flow.call("get_wizard", 0) as Actor).inventory, registry)

const RegistryScript := preload("res://core/registry/registry.gd")

const HAND_STAFFS: Array[StringName] = [&"curl", &"star", &"moon", &"crystal"]
const HAND_CARDS: Array = [[&"plus_two", &"bolt", &"fire"], [&"dash"], [&"beam", &"frost"], [&"lob", &"oil"]]
const BAG_CARDS: Dictionary = {&"bolt": 3, &"fire": 2, &"frost": 1, &"bounce": 2, &"homing": 1, &"chain": 1, &"pierce": 1, &"bigger": 1, &"orbit": 1, &"lightning": 2}
const RELICS: Array[StringName] = [&"ember_ward", &"rime_ward", &"spark_ward", &"echoing_bell"]


static func party() -> PartyLoadout:
	var out := PartyLoadout.new()
	for seat in 4:
		var loadout := PlayerLoadout.new()
		for id: StringName in BAG_CARDS:
			loadout.add_stack(&"cards", id, int(BAG_CARDS[id]))
		var hands := PackedInt32Array()
		for hand in 4:
			var cards: Array[StringName] = []
			cards.assign(HAND_CARDS[hand])
			loadout.add_staff(hand, HAND_STAFFS[hand], cards)
			hands.append(hand)
		loadout.set_hands(hands)
		out.put(seat, loadout)
	return out


static func fill(inventory: Inventory, registry: Node) -> void:
	inventory.registry = registry as RegistryScript
	# The hub's bag of every card (for trying them) left out: a handful of cards, as a run has.
	var cards_bag: StringName = ItemKinds.bag_of(ItemKinds.CARD)
	var held_ids: Array[StringName] = []
	for stack: ItemStack in inventory.stacks_in(cards_bag):
		if not held_ids.has(stack.id):
			held_ids.append(stack.id)
	for id: StringName in held_ids:
		inventory.take(cards_bag, id, inventory.count_of(cards_bag, id))
	for id: StringName in BAG_CARDS:
		inventory.add(ItemStack.of(ItemKinds.CARD, id, int(BAG_CARDS[id])))
	# Two rolled staffs in the bag (the content staffs' base stats are all alike, so a comparison of
	# them shows nothing): a Keen Crystal staff, more slots and mana but slower; a Swift Moon staff.
	var bag_staffs: Array = [
		[&"crystal", [&"bolt", &"plus_two", &"homing"], "Keen Crystal staff", {&"slots": 8, &"max_mana": 140.0, &"mana_regen": 14.0, &"cooldown": 0.25, &"spread": 5.0}],
		[&"moon", [&"chakram"], "Swift Moon staff", {&"slots": 5, &"cooldown": 0.1, &"max_mana": 80.0, &"damage_mult": 1.25}]]
	for made: Array in bag_staffs:
		var staff: StaffBase = registry.call("get_resource", &"wizard", made[0]) as StaffBase
		if staff != null:
			var cards: Array[StringName] = []
			cards.assign(made[1])
			var stack: ItemStack = ItemStack.of_staff(staff, cards)
			var numbers: StaffNumbers = StaffNumbers.of_base(staff)
			numbers.name = String(made[2])
			var changes: Dictionary = made[3]
			for field: StringName in changes:
				numbers.set(field, changes[field])
			stack.rolled = numbers
			inventory.add(stack)
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_when_hurt", 1))
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_on_kill", 1))
	inventory.add(ItemStack.of(ItemKinds.SIGIL, &"cast_after_move", 1))
	# Two sigils on RB's staff (three sockets: the two and a free one).
	inventory.put_sigil(inventory.hands()[0], &"cast_when_hurt")
	inventory.put_sigil(inventory.hands()[0], &"cast_on_kill")
	var relics: StringName = ItemKinds.bag_of(ItemKinds.RELIC)
	for id: StringName in inventory.worn_relics():
		if id != &"":
			inventory.take(relics, id, inventory.count_of(relics, id))
	for id: StringName in RELICS:
		inventory.add(ItemStack.of(ItemKinds.RELIC, id, 1))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"healing", 2))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"vigor", 1))
	inventory.add(ItemStack.of(ItemKinds.POTION, &"small_healing", 3))
	inventory.add(ItemStack.of(ItemKinds.COIN, ItemKinds.COIN, 137))
	inventory.add(ItemStack.of(&"key", &"key", 2))
