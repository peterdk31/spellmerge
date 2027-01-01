extends RefCounted
## The builds that are measured against each other (build_fights.gd): the starter builds as the Armory gives them, and
## what a player makes of the cards of a run, at three points of a chamber run. At one point every build has as many
## cards and the same staff's numbers, so what differs is the cards.
##
##     Builds.hold(wizard, &"katana", 2)   # as it is at the first place's end
##
## It sets the hands at once, not by a command, so a run it is used in cannot be replayed.

const FlowScript := preload("res://gameplay/flow/flow.gd")

## The points: a run's start, the first place's end, the second's.
const STAGES: int = 3
## By stage: the attack staff's slots, most mana, mana a second, cooldown and damage factor (the second and the third
## are strong_builds.gd's of the first two places).
const STAFFS: Array[Array] = [
	[6, 100.0, 12.0, 0.35, 1.0],
	[6, 120.0, 15.0, 0.5, 1.0],
	[6, 150.0, 18.0, 0.45, 1.1],
]
## By build: whether it fights up close, and by stage its attack staff's cards (as many as every other's).
const GROWN: Dictionary[StringName, Dictionary] = {
	&"katana": {"close": true, "steps": [
		[&"faster_casting", &"overcharge", &"plus_two", &"katana"],
		[&"faster_casting", &"overcharge", &"fire", &"plus_two", &"katana"],
		[&"faster_casting", &"overcharge", &"overcharge", &"fire", &"plus_two", &"katana"],
	]},
	&"hammer": {"close": true, "steps": [
		[&"faster_casting", &"overcharge", &"plus_two", &"hammer"],
		[&"faster_casting", &"overcharge", &"fire", &"plus_two", &"hammer"],
		[&"faster_casting", &"overcharge", &"overcharge", &"fire", &"plus_two", &"hammer"],
	]},
	&"bare_hammer": {"close": true, "steps": [[&"hammer"], [&"hammer"]]},
	&"scythe": {"close": true, "steps": [
		[&"faster_casting", &"overcharge", &"plus_two", &"scythe"],
		[&"faster_casting", &"overcharge", &"fire", &"plus_two", &"scythe"],
		[&"faster_casting", &"overcharge", &"overcharge", &"fire", &"plus_two", &"scythe"],
	]},
	&"flail": {"close": true, "steps": [
		[&"faster_casting", &"overcharge", &"plus_two", &"flail"],
		[&"faster_casting", &"overcharge", &"fire", &"plus_two", &"flail"],
		[&"faster_casting", &"overcharge", &"overcharge", &"fire", &"plus_two", &"flail"],
	]},
	# The same with nothing that makes it faster, stronger or more.
	&"flail_plain": {"close": true, "steps": [
		[&"flail"],
		[&"flail"],
		[&"flail"],
	]},
	&"whip": {"close": true, "steps": [
		[&"faster_casting", &"overcharge", &"plus_two", &"whip"],
		[&"faster_casting", &"overcharge", &"fire", &"plus_two", &"whip"],
		[&"faster_casting", &"overcharge", &"overcharge", &"fire", &"plus_two", &"whip"],
	]},
	# The same with Spiral for its +2: waves down its lash.
	&"whip_waves": {"close": true, "steps": [
		[&"faster_casting", &"overcharge", &"spiral", &"whip"],
		[&"faster_casting", &"overcharge", &"fire", &"spiral", &"whip"],
		[&"faster_casting", &"overcharge", &"overcharge", &"fire", &"spiral", &"whip"],
	]},
	# The combo the owner named, its first bolt a swing.
	&"katana_burst": {"close": true, "steps": [
		[&"on_hit", &"katana", &"nova", &"bolt"],
		[&"on_hit", &"katana", &"overcharge", &"nova", &"bolt"],
		[&"on_hit", &"overcharge", &"katana", &"overcharge", &"nova", &"bolt"],
	]},
	# The combo the owner named (2026-12-30: "just way stronger").
	&"bolt_burst": {"close": false, "steps": [
		[&"on_hit", &"bolt", &"nova", &"bolt"],
		[&"on_hit", &"bolt", &"overcharge", &"nova", &"bolt"],
		[&"on_hit", &"overcharge", &"bolt", &"overcharge", &"nova", &"bolt"],
	]},
	&"lance": {"close": false, "steps": [
		[&"faster", &"overcharge", &"bigger", &"bolt"],
		[&"faster", &"overcharge", &"bigger", &"plus_two", &"bolt"],
		[&"faster", &"overcharge", &"overcharge", &"bigger", &"plus_two", &"bolt"],
	]},
	&"seeker": {"close": false, "steps": [
		[&"homing", &"faster", &"plus_two", &"bolt"],
		[&"homing", &"faster", &"overcharge", &"plus_two", &"bolt"],
		[&"homing", &"faster", &"overcharge", &"overcharge", &"plus_two", &"bolt"],
	]},
}
## The starter builds that are played from far away.
const FAR_STARTERS: Array[StringName] = [&"marksman", &"stormcaller"]
## The hand it attacks with; the dash is on the first, as in every starter build.
const HAND: int = 1


static func numbers_at(stage: int) -> StaffNumbers:
	var row: Array = STAFFS[stage - 1]
	var made: StaffNumbers = StaffNumbers.new()
	made.slots = row[0]
	made.max_mana = row[1]
	made.mana_regen = row[2]
	made.cooldown = row[3]
	made.damage_mult = row[4]
	return made


static func cards_of(build: StringName, stage: int) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign((GROWN[build]["steps"] as Array)[stage - 1])
	return out


## Whether somebody who plays `build` well keeps away from the foes and shoots.
static func keeps_far(build: StringName) -> bool:
	return FAR_STARTERS.has(build) or (GROWN.has(build) and not bool(GROWN[build]["close"]))


## Puts `build` as it is at `stage` (1 to STAGES) on `wizard`'s hands.
static func hold(wizard: Actor, build: StringName, stage: int) -> bool:
	if wizard == null or wizard.inventory == null or not GROWN.has(build):
		return false
	var registry: Node = wizard.get_tree().root.get_node("Registry")
	var heads: Array[StaffBase] = []
	for id: StringName in FlowScript.STARTER_HEADS:
		heads.append(Inventory.staff_content(registry, id))
	var staffs: Array[StaffBase] = [heads[0], numbers_at(stage).applied_to(heads[1])]
	wizard.inventory.replace_hands(staffs, [[&"dash"] as Array[StringName], cards_of(build, stage)])
	return true
