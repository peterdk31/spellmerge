class_name KeptWizard
extends RefCounted
## One player's wizard as a saved run keeps it (run saves RS2, docs/milestones/run-saves.md): what it
## holds, each staff's mana, what still recharges, its health. Made from what a player leaving a run is
## kept by (`PlayerLoadout`, `Inventory.staff_mana`, `Inventory.recharges`) and turned back into the same,
## so a continued wizard is seated as a rejoining one is. Ids and numbers only.

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"stack_bags", &"stack_ids", &"stack_counts", &"stack_levels", &"staffs", &"hands", &"worn", &"worn_said", &"quick_bags", &"quick_ids", &"starter", &"recharge_bags", &"recharge_ids", &"recharge_left", &"recharge_whole", &"health", &"max_health", &"down"]
## A continued run starts without it: whom a wizard was kept for is not known then, so it is anybody's.
const ANEW: Array[StringName] = [&"is_kept"]

## What it holds that is counted (cards, relics, potions, coins...), a row each, in its bags' order.
var stack_bags: Array[StringName] = []
var stack_ids: Array[StringName] = []
var stack_counts: PackedInt32Array = PackedInt32Array()
var stack_levels: PackedInt32Array = PackedInt32Array()
## Its staffs, each with its number, cards, sigils, rolled numbers and mana, and the numbers of those in
## its hands.
var staffs: Array[ItemStack] = []
var hands: PackedInt32Array = PackedInt32Array()
## The relics in its slots (`PlayerLoadout.worn`), if it said any.
var worn: Array[StringName] = []
var worn_said: bool = false
## What its quick-use slots hold, by slot.
var quick_bags: Array[StringName] = []
var quick_ids: Array[StringName] = []
## The starter build it began with.
var starter: StringName = &""
## What still recharges, a row each.
var recharge_bags: Array[StringName] = []
var recharge_ids: Array[StringName] = []
var recharge_left: PackedFloat64Array = PackedFloat64Array()
var recharge_whole: PackedFloat64Array = PackedFloat64Array()
## Its health, and whether it was down. `max_health` 0: neither was kept.
var health: float = 0.0
var max_health: float = 0.0
var down: bool = false
## It waits for its own player, whose machine was lost, and nobody else may pick it (Flow's `WizardJoins`).
var is_kept: bool = false


## A wizard holding `loadout`, its staffs' `mana` by number and its `recharges` ([bag, id, left, whole]
## each).
static func of(loadout: PlayerLoadout, mana: Dictionary, recharges: Array) -> KeptWizard:
	var made := KeptWizard.new()
	for bag: StringName in loadout.bags():
		var ids: Array[StringName] = loadout.stack_ids(bag)
		var counts: PackedInt32Array = loadout.stack_counts(bag)
		var levels: PackedInt32Array = loadout.stack_levels(bag)
		for at in ids.size():
			made.stack_bags.append(bag)
			made.stack_ids.append(ids[at])
			made.stack_counts.append(counts[at])
			made.stack_levels.append(CardLevels.level_at(levels, at))
	for number: int in loadout.staff_numbers():
		var staff := ItemStack.new()
		staff.kind = ItemKinds.STAFF
		staff.id = loadout.staff_id(number)
		staff.number = number
		staff.cards = loadout.staff_cards(number)
		staff.levels = loadout.staff_levels(number)
		staff.sigils = loadout.staff_sigils(number)
		staff.rolled = loadout.staff_rolled(number)
		staff.peg = loadout.staff_peg(number)
		staff.mana = float(mana.get(number, 0.0))
		made.staffs.append(staff)
	made.hands = loadout.hands()
	made.worn_said = loadout.worn_said()
	made.worn = loadout.worn()
	for slot in PlayerLoadout.QUICK_SLOTS:
		made.quick_bags.append(loadout.quick_bag(slot))
		made.quick_ids.append(loadout.quick_id(slot))
	made.starter = loadout.starter()
	for entry: Array in recharges:
		made.recharge_bags.append(StringName(entry[0]))
		made.recharge_ids.append(StringName(entry[1]))
		made.recharge_left.append(float(entry[2]))
		made.recharge_whole.append(float(entry[3]))
	return made


## All it holds as this build has it (`KnownItems`): a thing renamed under its new name, one that is gone left
## out.
func settle(registry: KnownItems.RegistryScript) -> void:
	for at in stack_ids.size():
		stack_ids[at] = KnownItems.id_in(stack_bags[at], stack_ids[at], registry)
	for at in range(stack_ids.size() - 1, -1, -1):
		var same: int = _same_stack(at)
		if stack_ids[at] == &"" or same >= 0:
			if same >= 0:
				stack_counts[same] = clampi(stack_counts[same] + stack_counts[at], 1, PlayerLoadout.MAX_COPIES)
			stack_bags.remove_at(at)
			stack_ids.remove_at(at)
			stack_counts.remove_at(at)
			stack_levels.remove_at(at)
	for at in range(staffs.size() - 1, -1, -1):
		if not KnownItems.settle(staffs[at], registry):
			if hands.has(staffs[at].number):
				hands[hands.find(staffs[at].number)] = PlayerLoadout.NO_STAFF
			staffs.remove_at(at)
	for slot in worn.size():
		worn[slot] = KnownItems.id_of(ItemKinds.RELIC, worn[slot], registry)
	for slot in quick_ids.size():
		quick_ids[slot] = KnownItems.id_in(quick_bags[slot], quick_ids[slot], registry)
	for at in range(recharge_ids.size() - 1, -1, -1):
		recharge_ids[at] = KnownItems.id_in(recharge_bags[at], recharge_ids[at], registry)
		if recharge_ids[at] == &"":
			recharge_bags.remove_at(at)
			recharge_ids.remove_at(at)
			recharge_left.remove_at(at)
			recharge_whole.remove_at(at)


## A stack before `at` of the same thing (two of its cards are one now), when they stack; else -1.
func _same_stack(at: int) -> int:
	if stack_ids[at] == &"" or not ItemKinds.stacks(ItemKinds.kind_in(stack_bags[at], stack_ids[at])):
		return -1
	for before in at:
		if stack_bags[before] == stack_bags[at] and stack_ids[before] == stack_ids[at] and stack_levels[before] == stack_levels[at]:
			return before
	return -1


## What it holds, as a wizard is seated with it. What a loadout does not take is left out.
func loadout() -> PlayerLoadout:
	var made := PlayerLoadout.new()
	for staff: ItemStack in staffs:
		if made.add_staff(staff.number, staff.id, staff.cards):
			made.set_staff_levels(staff.number, staff.levels)
			made.set_staff_sigils(staff.number, staff.sigils)
			if staff.rolled != null:
				made.set_staff_rolled(staff.number, staff.rolled)
	made.set_hands(hands)
	if worn_said:
		made.set_worn(worn)
	for staff: ItemStack in staffs:
		if staff.is_lent():
			made.set_staff_peg(staff.number, staff.peg)
	for at in stack_ids.size():
		made.add_stack(stack_bags[at], stack_ids[at], stack_counts[at], stack_levels[at])
	for slot in quick_ids.size():
		if quick_ids[slot] != &"":
			made.set_quick(slot, quick_bags[slot], quick_ids[slot])
	made.set_starter(starter)
	return made


## Its staffs, those in its hands first.
func staffs_in_order() -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for number: int in hands:
		for staff: ItemStack in staffs:
			if staff.number == number and not out.has(staff):
				out.append(staff)
	for staff: ItemStack in staffs:
		if not out.has(staff):
			out.append(staff)
	return out


## Each staff's mana by its number (`Inventory.set_staff_mana`).
func mana() -> Dictionary:
	var out: Dictionary = {}
	for staff: ItemStack in staffs:
		out[staff.number] = staff.mana
	return out


## What still recharges (`Inventory.set_recharges`).
func recharges() -> Array:
	var out: Array = []
	for at in recharge_ids.size():
		out.append([recharge_bags[at], recharge_ids[at], recharge_left[at], recharge_whole[at]])
	return out


## A staff for a saved run to read into (`RunKeep`).
func saved_blank(_member: StringName) -> Object:
	return ItemStack.new()


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	if staffs.has(null) or quick_ids.size() > PlayerLoadout.QUICK_SLOTS or max_health < 0.0 or health < 0.0:
		return "a staff that is none, quick slots past the last, or health below none"
	return RunKeep.uneven(self, [
		[&"stack_bags", &"stack_ids", &"stack_counts", &"stack_levels"],
		[&"quick_bags", &"quick_ids"],
		[&"recharge_bags", &"recharge_ids", &"recharge_left", &"recharge_whole"],
	])
