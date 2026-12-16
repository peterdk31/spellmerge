class_name DeedCondition
extends Resource
## One condition of a deed (`DeedRule.conditions`; docs/milestones/meta-progression.md, "Deeds"): a
## run's `fact`, counted by Progression's run tally, must be at least `at_least` and at most
## `at_most` at the run's end. `id` narrows a fact that counts by id (`bosses_down` of `old_broom`).
##
##     bosses_down, id old_broom, at_least 1     # the Old Broom downed
##     seats_downed, at_most 0                   # no seat downed

## Means "no bound" for `at_least` and `at_most`.
const UNSET: int = -1

## The fact counted (`won`, `players`, `rooms`, `bosses_down`, ...: the run tally's own names, which
## the tally checks; a new fact is a counter there).
@export var fact: StringName = &""
## What the fact counts, for a fact counted by id; empty: all of it.
@export var id: StringName = &""
## The least the fact may be; UNSET: no least.
@export var at_least: int = UNSET
## The most the fact may be; UNSET: no most.
@export var at_most: int = UNSET


## What is wrong with the condition, one line each, named with `owner` (its deed, for people): no
## fact, no bound, a bound below 0, or a least above the most.
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	if fact == &"":
		found.append("%s has a condition with no fact." % owner)
	if at_least == UNSET and at_most == UNSET:
		found.append("%s has a condition on '%s' with neither at_least nor at_most." % [owner, fact])
	if (at_least != UNSET and at_least < 0) or (at_most != UNSET and at_most < 0):
		found.append("%s has a condition on '%s' with a bound below 0 (use %d for none)." % [owner, fact, UNSET])
	if at_least != UNSET and at_most != UNSET and at_least > at_most:
		found.append("%s has a condition on '%s' that can never hold (at_least %d > at_most %d)." % [owner, fact, at_least, at_most])
	return found
