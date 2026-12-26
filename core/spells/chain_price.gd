class_name ChainPrice
extends RefCounted
## What a long chain costs (docs/milestones/wizard-boss.md, "What you get"): every card pays its mana once,
## however often a trigger casts it, so a chain of rings casts hundreds of spells for the price of three. The
## first FREE spells a cast's triggers let go are in its cards' price; each more costs EACH mana.
##
## One rule for every staff, worked out as it is compiled (`StaffCompiler`), from the cards alone: how many
## spells the triggers let go if every shot lands (or ends) once. Static only; it keeps nothing.

## The spells a cast's triggers may let go for its cards' price alone.
static var free: int = 64
## The mana each one past those costs.
static var each: float = 0.5
## A trigger that fires again and again while its spell lasts (a timer, on near) counts as often as it can,
## at most this many times.
const REPEATS_MOST: int = 8
const REPEATING: Array[int] = [TriggerBase.Event.TIMER, TriggerBase.Event.NEAR]
## Past this many a count stops growing: no staff pays for it.
const MOST: int = 1000000


## The mana a cast that lets `count` spells go pays on top of its cards'.
static func mana_for(count: int) -> float:
	return each * float(maxi(count - free, 0))


## How many spells the triggers of one cast of `group` let go in all. What a relic grafted is free, as its
## cards are (`StaffCompiler`, "A relic's cards").
static func count(group: CompiledGroup) -> int:
	if group == null:
		return 0
	var many: int = 0
	for spell: CompiledSpell in group.spells:
		for trigger: CompiledSpell.Trigger in spell.triggers:
			if trigger.relic == &"":
				many = mini(many + spell.at_once() * _times(spell, trigger) * _let_go(trigger.payload), MOST)
	return mini(many * maxi(group.repeats, 1), MOST)


## `group`'s own spells and all that their triggers let go.
static func _let_go(group: CompiledGroup) -> int:
	if group == null:
		return 0
	var many: int = 0
	for spell: CompiledSpell in group.spells:
		many += spell.at_once()
	return mini(many * maxi(group.repeats, 1) + count(group), MOST)


## How often `trigger` fires while one `spell` lasts.
static func _times(spell: CompiledSpell, trigger: CompiledSpell.Trigger) -> int:
	if not REPEATING.has(trigger.event) or trigger.interval <= 0.0:
		return 1
	return clampi(floori(spell.lifetime / trigger.interval), 1, REPEATS_MOST)
