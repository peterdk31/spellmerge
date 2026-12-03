class_name CardLevel
extends Resource
## One number a card's level improves (docs/milestones/run-loop.md, "Card levels and the Spellmerger",
## RL6c; the owner, 2026-12-03: per-card rules): the card's number `number` raised by (`how` ADD) or
## multiplied by (`how` TIMES) `at_two` at level 2 and `at_three` at level 3. A card's `levels` lists
## these (`SpellComponent.levels`); a card with none takes its kind's row (`CardLevels.rules_of`). **A
## level never changes what a card does, only how much**, so a rule names a number the card already
## has, and moves it the way that number is better (`CardLevels.better`, checked by
## `tests/core/test_card_level_rules.gd` for every card).
##
## `number` is a field of the card (`behaviour_strength`, `mana_mult`, `extra_pierce`...), or, on a
## trigger, `payload_mana` (`CardLevels.PAYLOAD_MANA`): a factor on the mana of what the trigger fires.
## A whole number stays whole (rounded), as a relic's change does (`CardChange`).
##
##     # Chain: one more jump a level: number &"behaviour_strength", how ADD, at_two 1, at_three 2.

## The number it improves: a number field of the card, or `payload_mana` on a trigger.
@export var number: StringName = &""
## How `at_two` and `at_three` change it: ADD (raised by, below 0 lowered) or TIMES (multiplied by).
@export var how: StatChange.How = StatChange.How.TIMES
## The amount at level 2.
@export var at_two: float = 1.0
## The amount at level 3.
@export var at_three: float = 1.0


## A rule: `of_number` changed `by` (ADD or TIMES) `two` at level 2 and `three` at level 3.
static func make(of_number: StringName, by: StatChange.How, two: float, three: float) -> CardLevel:
	var made := CardLevel.new()
	made.number = of_number
	made.how = by
	made.at_two = two
	made.at_three = three
	return made


## The amount at `level` (clamped: FIRST changes nothing).
func amount_at(level: int) -> float:
	match CardLevels.clamp_level(level):
		2:
			return at_two
		3:
			return at_three
	return 0.0 if how == StatChange.How.ADD else 1.0


## `value` as `level` changes it.
func changed(value: float, level: int) -> float:
	var amount: float = amount_at(level)
	return value + amount if how == StatChange.How.ADD else value * amount


## What is wrong with it on `card`, one line each: no number, a number the card does not have, a
## SET (a level improves a number, it never sets it), an amount that is not a number.
func problems(card: SpellComponent) -> PackedStringArray:
	var found := PackedStringArray()
	if number == &"":
		found.append("levels: a level rule names no number; set its number (a field of the card, as behaviour_strength).")
	elif not CardLevels.has_number(card, number):
		found.append("levels: the card has no number '%s' (a number field of the card, or payload_mana on a trigger)." % number)
	if how == StatChange.How.SET:
		found.append("levels: the rule of '%s' sets its number; a level raises it (ADD) or multiplies it (TIMES)." % number)
	if not is_finite(at_two) or not is_finite(at_three):
		found.append("levels: the rule of '%s' has an amount that is not a number." % number)
	return found
