extends RefCounted
## Ranged builds as a person who plays well has them at each place of a run, for measuring a boss against one
## (far_fights.gd). grown_builds.gd's are what a bot may be held to; these are what a run gives somebody who merges: a
## wizard is given about 10 cards a place and a few levels on them (docs/milestones/chamber-runs.md, "The measures"), so
## by the third place a full rolled staff with its best cards merged, by the fifth the most of them.
##
##     Strong.hold(wizard, &"lance", 3, 4)   # as it stands at the third place's end, in a party of 4
##
## - **The staff** is a rolled one: its numbers by place (STAFFS), each within what the roll of that place's loot gives
##   (`tests/bots/test_far_fights.gd`).
## - **A sigil** from the third place on: a second staff that casts by itself every few seconds.
## - **Relics** that neither shield it nor hurt for it, so what it loses is the boss's doing: its own spells pass it
##   (the Hollow Mantle), and in a party its friends too (the Kindred Braid).
## It sets the hands at once, not by a command, so a run it is used in cannot be replayed.

const Builds := preload("res://bench/bots/bot_builds.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")

const PLACES: int = 5
## By place: slots, most mana, mana a second, cooldown, what its damage is multiplied by; and the tier it is of.
const STAFFS: Array[Array] = [
	[5, 120.0, 15.0, 0.5, 1.0, &"uncommon"],
	[6, 150.0, 18.0, 0.45, 1.1, &"uncommon"],
	[6, 180.0, 22.0, 0.4, 1.25, &"rare"],
	[7, 200.0, 25.0, 0.35, 1.4, &"very_rare"],
	[8, 220.0, 28.0, 0.3, 1.5, &"very_rare"],
]
## By build and place: the attack staff's cards and their levels.
const ATTACKS: Dictionary[StringName, Array] = {
	# One heavy fast shot, then three of them: far and straight.
	&"lance": [
		[[&"faster", &"overcharge", &"bigger", &"bolt"], [1, 1, 1, 1]],
		[[&"faster", &"overcharge", &"bigger", &"plus_two", &"bolt"], [1, 1, 1, 1, 2]],
		[[&"faster", &"overcharge", &"bigger", &"plus_two", &"bolt"], [2, 2, 1, 1, 2]],
		[[&"faster", &"overcharge", &"bigger", &"plus_two", &"pierce", &"bolt"], [2, 2, 2, 1, 1, 3]],
		[[&"faster", &"overcharge", &"overcharge", &"bigger", &"plus_two", &"pierce", &"bolt"], [2, 2, 1, 2, 2, 1, 3]],
	],
	# A fan that finds its way.
	&"seeker": [
		[[&"homing", &"faster", &"plus_two", &"bolt"], [1, 1, 1, 1]],
		[[&"homing", &"faster", &"overcharge", &"plus_two", &"bolt"], [1, 1, 1, 1, 2]],
		[[&"homing", &"faster", &"overcharge", &"plus_three", &"bolt"], [2, 1, 2, 1, 2]],
		[[&"homing", &"faster", &"overcharge", &"plus_three", &"bigger", &"bolt"], [2, 2, 2, 1, 1, 3]],
		[[&"homing", &"faster", &"overcharge", &"overcharge", &"plus_three", &"bigger", &"bolt"], [2, 2, 2, 1, 2, 1, 3]],
	],
}
## The second staff, that casts by itself from the third place on.
const BY_ITSELF: Array[StringName] = [&"homing", &"faster", &"bolt"]
const SIGIL: StringName = &"cast_every_beat"
const SIGIL_FROM: int = 3
const RELICS: Array[StringName] = [&"hollow_mantle"]
const PARTY_RELICS: Array[StringName] = [&"kindred_braid"]
## The hand it attacks with, as the bots' other builds do: the dash is on the first.
const HAND: int = 1


static func names() -> Array[StringName]:
	return ATTACKS.keys()


static func cards_of(build: StringName, place: int) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(ATTACKS[build][place - 1][0])
	return out


static func levels_of(build: StringName, place: int) -> PackedInt32Array:
	return PackedInt32Array(ATTACKS[build][place - 1][1])


## The numbers its attack staff was rolled at `place`.
static func numbers_at(place: int) -> StaffNumbers:
	var row: Array = STAFFS[place - 1]
	var made: StaffNumbers = StaffNumbers.new()
	made.slots = row[0]
	made.max_mana = row[1]
	made.mana_regen = row[2]
	made.cooldown = row[3]
	made.damage_mult = row[4]
	return made


## Puts `build` as it is at `place` (1 to PLACES) on `wizard`'s hands, with its relics, in a party of `players`.
static func hold(wizard: Actor, build: StringName, place: int, players: int) -> bool:
	if wizard == null or wizard.inventory == null or not ATTACKS.has(build):
		return false
	var registry: Node = wizard.get_tree().root.get_node("Registry")
	var heads: Array[StaffBase] = []
	for id: StringName in FlowScript.STARTER_HEADS:
		heads.append(Inventory.staff_content(registry, id))
	var staffs: Array[StaffBase] = [heads[0], numbers_at(place).applied_to(heads[1])]
	var cards: Array = [[&"dash"] as Array[StringName], cards_of(build, place)]
	var levels: Array = [PackedInt32Array(), levels_of(build, place)]
	var sigils: Array = [[], []]
	if place >= SIGIL_FROM:
		staffs.append(heads[0])
		cards.append(BY_ITSELF)
		levels.append(PackedInt32Array())
		sigils.append([registry.call("get_resource", &"sigils", SIGIL)])
	wizard.inventory.replace_hands(staffs, cards, levels, sigils)
	var relics: Array[StringName] = RELICS.duplicate()
	if players > 1:
		relics.append_array(PARTY_RELICS)
	wizard.inventory.give_relics(relics)
	for id: StringName in relics:
		if not wizard.inventory.worn_relics().has(id) and wizard.inventory.wear_relic(Inventory.NO_RELIC_SLOT, id) != Inventory.Refusal.NONE:
			return false
	return true
