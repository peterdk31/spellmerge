extends RefCounted
## What the bots' starting builds (bot_builds.gd) have grown to by each boss of a run, for
## measuring a boss as strong as a person comes to it. A bot never puts a card it finds on a staff, so
## it meets the third boss with the hub's cards; a person does not. Each step is modest beside what a
## run gives by then (a healed pair going straight for the bosses found 7 to 10 cards a wizard before
## the first, 13 to 16 before the second; docs/milestones/third-place.md): only the attack staff grows,
## on the staff it began with (no rolled staff, no sigil, no relic), and no more than its first carrier
## is merged, and one modifier for the fourth boss. Every build is one its staff can hold and wastes no
## card (tests/bots/test_grown_builds.gd).
##
##     Grown.grow(wizard, bot.build, 2)   # as it stands at the second boss
##     Grown.grow(wizard, bot.build, 0)   # as the hub gives it: for a fight that starts without the hub
##
## It sets the staffs at once, not by a command, so a run it is used in cannot be replayed.

const Builds := preload("res://bench/bots/bot_builds.gd")

## The bosses it knows builds for: the three of a world run, and the fourth of a chamber run.
const STEPS: int = 4
## By build (its `name` in bot_builds.gd): the hand that attacks, and by step that staff's cards and
## their levels.
const ATTACKS: Dictionary = {
	"seeker": {"hand": 1, "steps": [
		[[&"homing", &"overcharge", &"bigger", &"bolt"], [1, 1, 1, 1]],
		[[&"homing", &"overcharge", &"bigger", &"plus_two", &"bolt"], [1, 1, 1, 1, 1]],
		[[&"homing", &"overcharge", &"bigger", &"plus_two", &"bolt"], [1, 1, 1, 1, 2]],
		[[&"homing", &"overcharge", &"bigger", &"plus_two", &"bolt"], [1, 2, 1, 1, 2]],
	]},
	"fan": {"hand": 1, "steps": [
		[[&"homing", &"overcharge", &"plus_two", &"bolt"], [1, 1, 1, 1]],
		[[&"homing", &"overcharge", &"plus_two", &"bigger", &"bolt"], [1, 1, 1, 1, 1]],
		[[&"homing", &"overcharge", &"plus_two", &"bigger", &"bolt"], [1, 1, 1, 1, 2]],
		[[&"homing", &"overcharge", &"plus_two", &"bigger", &"bolt"], [1, 2, 1, 1, 2]],
	]},
	"lance": {"hand": 1, "steps": [
		[[&"faster", &"overcharge", &"bigger", &"bolt"], [1, 1, 1, 1]],
		[[&"faster", &"overcharge", &"bigger", &"plus_two", &"bolt"], [1, 1, 1, 1, 1]],
		[[&"faster", &"overcharge", &"bigger", &"plus_two", &"bolt"], [1, 1, 1, 1, 2]],
		[[&"faster", &"overcharge", &"bigger", &"plus_two", &"bolt"], [1, 2, 1, 1, 2]],
	]},
	"beam": {"hand": 1, "steps": [
		[[&"overcharge", &"beam"], [1, 1]],
		[[&"overcharge", &"bigger", &"beam"], [1, 1, 1]],
		[[&"overcharge", &"bigger", &"beam"], [1, 1, 2]],
		[[&"overcharge", &"bigger", &"beam"], [2, 1, 2]],
	]},
	"mender": {"hand": 2, "steps": [
		[[&"overcharge", &"fire", &"bolt"], [1, 1, 1]],
		[[&"overcharge", &"bigger", &"fire", &"bolt"], [1, 1, 1, 1]],
		[[&"overcharge", &"bigger", &"fire", &"bolt"], [1, 1, 1, 2]],
		[[&"overcharge", &"bigger", &"fire", &"bolt"], [2, 1, 1, 2]],
	]},
}


## The hand of `build` (bot_builds.gd) that grows, or -1 for a build not known here.
static func hand_of(build: Dictionary) -> int:
	return int((ATTACKS.get(build.get("name", ""), {}) as Dictionary).get("hand", -1))


## The cards on that hand at `step` (0 as the hub gives them, 1 the first boss, STEPS the fourth).
static func cards_of(build: Dictionary, step: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if step <= 0:
		return Builds.cards_held(build, hand_of(build))
	if hand_of(build) >= 0:
		out.assign(_step_of(build, step)[0])
	return out


## Their levels, by slot (none: the first).
static func levels_of(build: Dictionary, step: int) -> PackedInt32Array:
	return PackedInt32Array(_step_of(build, step)[1]) if step > 0 and hand_of(build) >= 0 else PackedInt32Array()


## Put `build` on `wizard`'s hands as it is at `step`, in place of the staffs there: the two starter
## staffs with its cards, the premade staff it names, and the attack staff grown (every staff full of
## mana). False when the build is not known.
static func grow(wizard: Actor, build: Dictionary, step: int) -> bool:
	if hand_of(build) < 0 or wizard == null or wizard.inventory == null:
		return false
	var registry: Node = wizard.get_tree().root.get_node("Registry")
	var staffs: Array[StaffBase] = []
	var cards: Array = []
	var levels: Array = []
	for hand in Builds.held_hands(build):
		var grows: bool = hand == hand_of(build)
		staffs.append(Inventory.staff_content(registry, Builds.FlowScript.STARTER_HEADS[hand]) if hand < Builds.START_HANDS else Builds.premade_of(build).staff)
		cards.append(cards_of(build, step) if grows else Builds.cards_held(build, hand))
		levels.append(levels_of(build, step) if grows else PackedInt32Array())
	wizard.inventory.replace_hands(staffs, cards, levels)
	return true


static func _step_of(build: Dictionary, step: int) -> Array:
	return ((ATTACKS[build["name"]] as Dictionary)["steps"] as Array)[clampi(step, 1, STEPS) - 1]
