class_name ChainPrice
extends RefCounted
## What a long chain costs (docs/milestones/wizard-boss.md, "What you get"): every card pays its mana once,
## however often a trigger casts it, so a chain of rings casts hundreds of spells for the price of three. The
## first FREE spells a cast's triggers let go are in its cards' price; each more costs EACH mana.
##
## One rule for every staff, worked out as it is compiled (`StaffCompiler`), from the cards alone: how many
## spells the triggers let go if every shot lands (or ends) once. Static only; it keeps nothing.

## The spells a cast's triggers may let go for its cards' price alone.
const FREE: int = 64
## The mana each one past those costs.
const EACH: float = 0.1
## A trigger that fires again and again while its spell lasts (a timer, on near) counts as often as it can,
## at most this many times.
const REPEATS_MOST: int = 8
const REPEATING: Array[int] = [TriggerBase.Event.TIMER, TriggerBase.Event.NEAR]
## Past this many a count stops growing: no staff pays for it.
const MOST: int = 1000000


## The mana a cast that lets `count` spells go pays on top of its cards'.
static func mana_for(count: int) -> float:
	return EACH * float(maxi(count - FREE, 0))


## A cast's chain in the builder's words, "+118 mana: 1,248 spells"; empty for one its cards pay for.
static func words(count: int, chain_mana: float) -> String:
	if chain_mana <= 0.0:
		return ""
	return "+%d mana: %s spells" % [roundi(chain_mana), _grouped(count)]


## What a cast of `mana` says that no full pool of `pool` pays for; empty for one it does.
static func too_dear(mana: float, pool: float) -> String:
	return "Needs %s mana, holds %s!" % [_grouped(ceili(mana)), _grouped(roundi(pool))] if mana > pool else ""


## `count` with a comma between its thousands.
static func _grouped(count: int) -> String:
	var digits: String = str(count)
	var out: String = ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(-3)
	return digits + out


## How many spells the triggers of one cast of `group` let go in all. What a relic grafted is free, as its
## cards are (`StaffCompiler`, "A relic's cards").
static func count(group: CompiledGroup) -> int:
	if group == null:
		return 0
	var many: int = 0
	for spell: CompiledSpell in group.spells:
		many = mini(many + _fired(spell), MOST)
		if spell.edge != null:
			# A strike's flying edge fires for itself.
			many = mini(many + _fired(spell.edge), MOST)
	return mini(many * maxi(group.repeats, 1), MOST)


## How many spells the triggers of one cast of `spell` let go.
static func _fired(spell: CompiledSpell) -> int:
	var many: int = 0
	for trigger: CompiledSpell.Trigger in spell.triggers:
		if trigger.relic == &"":
			many = mini(many + _times(spell, trigger) * _let_go(trigger.payload), MOST)
	return many


## `group`'s own spells and all that their triggers let go.
static func _let_go(group: CompiledGroup) -> int:
	if group == null:
		return 0
	var many: int = 0
	for spell: CompiledSpell in group.spells:
		many += spell.at_once()
	return mini(many * maxi(group.repeats, 1) + count(group), MOST)


## How often `trigger` fires for one cast of `spell`: once for each of its shots (each wisp of a swarm fires for
## itself), over and over for one that repeats. `on cast` fires once a cast, however many shots it is, and for each echo.
static func _times(spell: CompiledSpell, trigger: CompiledSpell.Trigger) -> int:
	if trigger.event == TriggerBase.Event.CAST:
		return 1 + (spell.echoes if spell.echo_hit != null else 0)
	var shots: int = maxi(spell.shots, 1) * spell.copies()
	if not REPEATING.has(trigger.event) or trigger.interval <= 0.0:
		return shots
	return shots * clampi(floori(spell.lifetime / trigger.interval), 1, REPEATS_MOST)
