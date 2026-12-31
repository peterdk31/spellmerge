class_name DevGifts
extends RefCounted
## The developer menu's gifts (the owner, 2026-12-09: "a developer menu that I can use to give myself
## items, staffs and every other thing"): what the command `dev_give_requested(player, kind, id, level)`
## gives, as a stack (`stack_for`), and the count of the staffs it rolled (state: the Rewards area holds
## one, so a gift's roll is hashed and snapshotted as every other).
##
## - **A kind of `ItemKinds`** (`ItemKinds.RULES`): its content `id` (a card at `level`, clamped to the
##   card levels; a staff its content's or a premade one's with its cards, `ItemKinds.premade_of`), one
##   copy, or `COIN_GIFT` coins at once. An id its kind has no content of gives nothing.
## - **`ROLLED`**: a staff rolled by the roll tier `id` (`content/staff_rolls/<id>.tres`, `StaffRoll.roll`)
##   with the run's chance under `PURPOSE`, keyed by the seat and counted on (`rolls`), so no other
##   source's roll shifts.
##
## Where a stack goes is the Rewards area's (`Inventory.give_or_drop`: the bag, or the wizard's feet
## when the bag is full). Pure but for `rolls`.

const RegistryScript := preload("res://core/registry/registry.gd")

## The kind of a gift rolled by a roll tier (not a kind of `ItemKinds`: a rolled staff is a staff).
const ROLLED: StringName = &"staff_roll"
## The run's chance's purpose of a rolled gift.
const PURPOSE: StringName = &"staff_roll_dev"
## How many coins one gift of coins is.
const COIN_GIFT: int = 50
const SEATS: int = 4

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"rolls"]

## By seat: how many staffs its gifts rolled.
var rolls: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])


## What is wrong with the lists a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	if rolls.size() != SEATS:
		return "not one for each player"
	return ""


## The stack `kind` `id` (a card at `level`) for seat `seat`, rolled with `sim` where it is `ROLLED`, in the run's `place`th place;
## null when there is no such content (and then nothing is counted).
func stack_for(seat: int, kind: StringName, id: StringName, level: int, registry: RegistryScript, sim: Sim, place: int = StaffGrowth.FIRST) -> ItemStack:
	if registry == null or id == &"" or seat < 0 or seat >= SEATS:
		return null
	if kind == ROLLED:
		var rules := registry.get_resource(StaffRoll.FOLDER, id) as StaffRollRules
		if rules == null or sim == null:
			return null
		var rolled: ItemStack = StaffRoll.roll(rules, StaffRoll.dice_of(sim, PURPOSE, seat, rolls[seat]), null, place)
		rolls[seat] += 1
		return rolled
	if kind == ItemKinds.STAFF:
		return _staff_of(id, registry)
	if not ItemKinds.has(kind) or ItemKinds.content(kind, id, registry) == null:
		return null
	if kind == ItemKinds.CARD:
		return ItemStack.card(id, 1, CardLevels.clamp_level(level))
	return ItemStack.of(kind, id, COIN_GIFT if kind == ItemKinds.COIN else 1)


## The staff `id`: a premade one with its cards (`ItemKinds.premade_of`), else its content's, empty.
static func _staff_of(id: StringName, registry: RegistryScript) -> ItemStack:
	for folder: StringName in ItemKinds.premade_of(ItemKinds.STAFF):
		var premade: Resource = registry.get_resource(folder, id)
		if premade != null and ItemKinds.kind_of(premade) == ItemKinds.STAFF:
			return ItemKinds.stack_of(premade)
	var base := ItemKinds.content(ItemKinds.STAFF, id, registry) as StaffBase
	return ItemStack.of_staff(base) if base != null else null
