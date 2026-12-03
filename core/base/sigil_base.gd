class_name SigilBase
extends ItemContent
## A sigil (docs/milestones/staff-language.md, L4; the owner, 2026-11-25): an item put on a whole
## staff, not a card in it, that makes the staff cast by itself while its condition holds, along its
## holder's aim, at the staff's own cooldown and mana (its holder may still press it). Kept in the
## sigils bag (`ItemKinds.SIGIL`) until put on one of its holder's staffs in the inventory menu
## (`ItemStack.sigils`, at most `MOST_A_STAFF`, no two the same), and taken off again freely. An
## enemy's staff entry may name some too (`StaffCards.sigils`). One folder each, `content/sigils/<id>/`,
## found by the registry under `sigils`. It has no use from the bag: its point is its staff.

## What a sigil may wait for, by name (docs/milestones/run-loop.md, "Sigils found, and new
## conditions"): `hurt`, its holder's health below `amount` of its most (0.5: below half); `close`, a
## foe's hit shape within `amount` pixels of its holder's body; `kill`, for `amount` seconds after its
## holder killed a foe; `still`, its holder has not moved for `amount` seconds; `dash`, for `amount`
## seconds after a move its holder's spell made ended; `full`, its staff's pool full (`amount` unused);
## `drained`, its staff's pool below `amount` of its most; `beat`, once each `amount` seconds of its
## staff's own (since its last cast by itself, or since its sigils were put on or changed). A new condition is a name here, its amount's bounds in
## `AMOUNTS` and a line in `Caster.sigil_holds`, never a sigil's script.
const WHENS: Array[StringName] = [&"hurt", &"close", &"kill", &"still", &"dash", &"full", &"drained", &"beat"]
## Each condition's amount: above its first number and at most its second, and what it is.
const AMOUNTS: Dictionary = {
	&"hurt": [0.0, 1.0, "a health share"],
	&"close": [0.0, 512.0, "pixels"],
	&"kill": [0.0, 10.0, "seconds"],
	&"still": [0.0, 10.0, "seconds"],
	&"dash": [0.0, 10.0, "seconds"],
	&"full": [-INF, INF, "nothing"],
	&"drained": [0.0, 1.0, "a mana share"],
	&"beat": [0.05, 60.0, "seconds"],
}
## The most sigils one staff holds (the owner, 2026-11-25).
const MOST_A_STAFF: int = 3

## What it waits for (one of `WHENS`).
@export var when: StringName = &"hurt"
## Its condition's amount (`WHENS`): a share for `hurt` and `drained`, pixels for `close`, seconds for
## `kill`, `still`, `dash` and `beat`; unused for `full`.
@export var amount: float = 0.5
## Its rarity tier (`LootTier`: a sigil is uncommon or rare; docs/milestones/run-loop.md, "Rarity
## tiers"), what its look on the ground and in a chest shows.
@export_range(1, 2) var tier: int = 1
## Its words for the HUD and the builder, after "Casts by itself" ("when hurt").
@export var words: String = ""


## Its words for the HUD and the builder: `words`, else "when " and its condition.
func shown_words() -> String:
	return words if words != "" else "when %s" % when


## What is wrong with it, one line each: its item's, a condition it does not know, an amount that
## means nothing, a tier no sigil has.
func problems() -> PackedStringArray:
	var found: PackedStringArray = super.problems()
	if not WHENS.has(when):
		found.append("The sigil '%s' waits for '%s', which is no condition (%s)." % [id, when, ", ".join(WHENS)])
	else:
		var bounds: Array = AMOUNTS[when]
		if not (amount > float(bounds[0]) and amount <= float(bounds[1])):
			found.append("The sigil '%s' waits for '%s' with %s %s; it must be above %s and at most %s." % [id, when, bounds[2], amount, bounds[0], bounds[1]])
	if tier < 1 or tier > 2:
		found.append("The sigil '%s' has tier %d; a sigil is uncommon (1) or rare (2)." % [id, tier])
	return found
