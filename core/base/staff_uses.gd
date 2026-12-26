class_name StaffUses
extends RefCounted
## What an enemy's staff may be for (the owner, 2026-12-01: "A list of uses per staff"): the names
## of the AI's behaviours that press a staff, declared once. An enemy's data lists them on a staff
## (`StaffCards.uses`), `EnemyBase.problems()` checks them, and each behaviour says its own
## (`AIBehaviour.use`), so no name is typed twice. A list only restricts: a behaviour presses a
## staff when the staff's list is empty or names it, and its own checks pass (gameplay/ai/README.md,
## "Uses"). No list: the AI decides.

## Cast at the target to hurt it (`fight.gd`; a revive's fire from beside a teammate too).
const FIGHT: StringName = &"fight"
## Get about by a move, for a body that does not walk (`hop.gd`).
const HOP: StringName = &"hop"
## Cast a move at a far target to close in (`close_in.gd`).
const CLOSE_IN: StringName = &"close_in"
## Walk to where a move that runs it along has its longest line, and cast it (`run_up.gd`).
const RUN_UP: StringName = &"run_up"
## Move out of a shot's way (`dodge.gd`).
const DODGE: StringName = &"dodge"
## Move off harmful floor, or away when hurt (`evade.gd`).
const EVADE: StringName = &"evade"
## Stop shots coming (`guard.gd`).
const GUARD: StringName = &"guard"
## Heal a hurt teammate (`heal_ally.gd`).
const HEAL_ALLY: StringName = &"heal_ally"
## Put out what stays: a body of its own, a way through, a cast that stays on (`open.gd`).
const OPEN: StringName = &"open"

## Throw what brings the floor's flowers back at a bed that lost them (`tend.gd`). Only a staff whose data
## names it is thrown so.
const TEND: StringName = &"tend"
## Put out the nearest light its cast's element can (`put_out.gd`). Only a staff whose data names it goes for one.
const PUT_OUT: StringName = &"put_out"

## Every use, in the order of their bits (`bit`).
const ALL: Array[StringName] = [FIGHT, HOP, CLOSE_IN, RUN_UP, DODGE, EVADE, GUARD, HEAL_ALLY, OPEN, TEND, PUT_OUT]


## The bits of the two uses the brain asks by itself (their places in `ALL`; a test checks them).
const FIGHT_BIT: int = 1 << 0
const HOP_BIT: int = 1 << 1


## The bit of `use` in a mask of uses (`mask`); 0 for a name that is no use.
static func bit(use: StringName) -> int:
	var at: int = ALL.find(use)
	return 1 << at if at >= 0 else 0


## The mask of the uses in `uses`: 0 for an empty list (any use).
static func mask(uses: Array[StringName]) -> int:
	var out: int = 0
	for use: StringName in uses:
		out |= bit(use)
	return out


## What is wrong with a list of uses, one line each: a name that is no use, a name twice.
static func problems(uses: Array[StringName]) -> PackedStringArray:
	var found := PackedStringArray()
	for at in uses.size():
		if not ALL.has(uses[at]):
			found.append("Its use '%s' is no use; one of %s." % [uses[at], ", ".join(PackedStringArray(ALL))])
		elif uses.find(uses[at]) != at:
			found.append("Its use '%s' is listed twice." % uses[at])
	return found
