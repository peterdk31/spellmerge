class_name AIBehaviours
extends RefCounted
## Every behaviour an AI weighs (docs/milestones/M2-enemy-ai.md, "Behaviours"), one stateless
## copy each, shared by every AI. A new behaviour is one file in `behaviours/` and one line here.

const LIST: Array[Script] = [
	preload("res://gameplay/ai/behaviours/chase.gd"),
	preload("res://gameplay/ai/behaviours/position.gd"),
	preload("res://gameplay/ai/behaviours/fight.gd"),
	preload("res://gameplay/ai/behaviours/flank.gd"),
	preload("res://gameplay/ai/behaviours/close_in.gd"),
	preload("res://gameplay/ai/behaviours/dodge.gd"),
	preload("res://gameplay/ai/behaviours/guard.gd"),
	preload("res://gameplay/ai/behaviours/evade.gd"),
	preload("res://gameplay/ai/behaviours/open.gd"),
	preload("res://gameplay/ai/behaviours/heal_ally.gd"),
	preload("res://gameplay/ai/behaviours/pick_up.gd"),
	preload("res://gameplay/ai/behaviours/run_up.gd"),
	preload("res://gameplay/ai/behaviours/revive.gd"),
	preload("res://gameplay/ai/behaviours/hop.gd"),
	preload("res://gameplay/ai/behaviours/keep_by.gd"),
	preload("res://gameplay/ai/behaviours/keep_behind.gd"),
	preload("res://gameplay/ai/behaviours/break_out.gd"),
	preload("res://gameplay/ai/behaviours/across_bed.gd"),
	preload("res://gameplay/ai/behaviours/tend.gd"),
	preload("res://gameplay/ai/behaviours/put_out.gd"),
	preload("res://gameplay/ai/behaviours/stand_among.gd"),
]

## Not state: the behaviours made once (core/sim/README.md).
const DERIVED: Array[StringName] = [&"_all"]

static var _all: Array[AIBehaviour] = []


## The shared behaviours, made on first use.
static func all() -> Array[AIBehaviour]:
	if _all.is_empty():
		for script: Script in LIST:
			var made: AIBehaviour = script.new() as AIBehaviour
			made.index = _all.size()
			made.use_bit = StaffUses.bit(made.use())
			_all.append(made)
	return _all


## True when a cast of `sense` could ever do the job `use` (`StaffUses`), wherever its caster
## stands: what a behaviour asks of a cast before anything else. A staff whose data lists a use its
## first cast can never do is a mistake in the data (`use_problems`).
static func fits(use: StringName, sense: CastSense) -> bool:
	if sense == null or sense.empty:
		return false
	match use:
		StaffUses.FIGHT:
			return sense.harms()
		StaffUses.HOP:
			return sense.moves_caster and not sense.homing
		StaffUses.CLOSE_IN, StaffUses.DODGE, StaffUses.EVADE:
			return sense.moves_caster
		StaffUses.RUN_UP:
			return sense.moves_along and sense.harms()
		StaffUses.GUARD:
			return sense.blocks
		StaffUses.HEAL_ALLY:
			return sense.heals
		StaffUses.OPEN:
			return sense.spawns or sense.opens or sense.sustained
		StaffUses.TEND:
			return sense.reach > 0.0 and not sense.homing and not sense.elements.is_empty()
		StaffUses.PUT_OUT:
			return not sense.elements.is_empty() and (sense.reach > 0.0 or sense.close_reach > 0.0)
	return false


## What is wrong with a staff's list of uses for what it casts first (`sense`), one line each: a
## use that cast can never do (hopping with a staff that moves nobody). `EnemyBase.problems()`
## checks the names; this needs the compiled cast, so the enemies' test asks it for every enemy
## (tests/content/enemies/test_enemy_data.gd).
static func use_problems(uses: Array[StringName], sense: CastSense) -> PackedStringArray:
	var found := PackedStringArray()
	for use: StringName in uses:
		if StaffUses.ALL.has(use) and not fits(use, sense):
			found.append("It is for %s, but what it casts first can never do that." % use)
	return found
