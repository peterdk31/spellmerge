class_name CardLevels
extends RefCounted
## What a card's level does (docs/milestones/run-loop.md, RL6a and RL6c, "Card levels and the
## Spellmerger"): a card at level 2 or 3 is compiled with some of its numbers improved, never with
## another behaviour. **A level never changes what a card does, only how much.** Level 3 is the top.
##
## Which numbers, and how, are the card's level rules (`rules_of`): its own (`SpellComponent.levels`,
## `CardLevel`: a number, add or multiply, the amount at level 2 and at 3; the owner, 2026-12-03:
## per-card rules), else its kind's row (`ROWS`):
##
## - **a carrier:** its damage (`CarrierCard.base_damage`) ×1.3 and ×1.6;
## - **a modifier:** its `behaviour_strength` ×1.25 and ×1.5 (most modifiers have their own rules:
##   a count goes up by whole steps, a wait gets shorter, a cost smaller);
## - **an element:** its status strength and length (`status_strength`, `status_duration`) ×1.25 and ×1.5;
## - **a multicast:** its mana cost ×0.85 and ×0.7 (Burst's own rules: its share of the group's mana too);
## - **a trigger:** the mana of the payload it fires ×0.85 and ×0.7 (`payload_mana`; it costs none itself).
##   A trigger's own rules may also shorten its `wind_up` (the Timer's tick: 0.5, 0.3, 0.1 s; the owner,
##   2026-12-21), read where the compiler reads any trigger's wind-up.
##
## Every rule moves its number the way that number is better (`better`): `tests/core/test_card_level_
## rules.gd` fails for a card whose level 2 or 3 is not strictly better than the level below in some
## number (a whole count read whole: chain 2 ×1.25 is still 2 jumps) or is worse in any.
##
## The compiler (`StaffCompiler`) reads every card at its slot's level through `leveled`: the card itself
## at level 1, else a copy with its numbers improved, so the rest of the compiler reads a level 2 bolt
## as it reads any bolt. Pure: a function of the card and the level, the same on every machine.
## A stack's level (`ItemStack.level`, a staff's slots' `ItemStack.levels`) is clamped here
## (`clamp_level`), so a level read off a save or the wire is always one of FIRST to TOP.
##
##     var damage: float = 10.0 * CardLevels.factor(CardLevels.DAMAGE, 2)   # 13.0

## The first level (every card as it drops) and the top.
const FIRST: int = 1
const TOP: int = 3
## The kinds' rows (`ROWS`): which number of a card with no rules of its own a level scales.
const DAMAGE: int = 0
const BEHAVIOUR: int = 1
const STATUS: int = 2
const MANA: int = 3
## Each row's factor by level, FIRST to TOP, a row after another (`factor`: TOP numbers a row).
const ROWS: PackedFloat64Array = [
	1.0, 1.3, 1.6,
	1.0, 1.25, 1.5,
	1.0, 1.25, 1.5,
	1.0, 0.85, 0.7,
]
## The number a trigger's rule names for the mana of what it fires (a trigger costs none itself).
const PAYLOAD_MANA: StringName = &"payload_mana"

## Which way a number is better (`better`): up or down.
const UP: int = 1
const DOWN: int = -1
## Every number a level may improve: which way it is better, whether it counts whole (read whole:
## a count of jumps, shots, pierces), its word and its unit in the builder's line (`line`). A number
## not here is no better at any level (`better`: 0), so a rule on it fails the test.
## `behaviour_strength` means what its behaviour says (`STRENGTHS`); a timer's `wind_up` is its tick
## (`TICK`).
const NUMBERS: Dictionary = {
	&"base_damage": [UP, false, "damage", ""],
	&"turned_seconds": [UP, false, "sheep time", "s"],
	&"mana_cost": [DOWN, false, "mana", ""],
	&"mana_share": [DOWN, false, "mana per repeat", ""],
	&"wind_down": [DOWN, false, "delay", "s"],
	&"wind_up": [DOWN, false, "wind-up", "s"],
	&"status_strength": [UP, false, "effect", ""],
	&"status_duration": [UP, false, "effect time", ""],
	&"damage_scale": [UP, false, "damage", ""],
	&"behaviour_reach": [UP, false, "reach", ""],
	&"damage_mult": [UP, false, "damage", ""],
	&"speed_mult": [UP, false, "speed", ""],
	&"radius_mult": [UP, false, "size", ""],
	&"mana_mult": [DOWN, false, "mana", ""],
	&"mana_add": [DOWN, false, "mana", ""],
	&"stagger_mult": [UP, false, "stagger", ""],
	&"wind_up_mult": [DOWN, false, "wind-up", ""],
	&"wind_down_mult": [DOWN, false, "delay", ""],
	&"wind_down_add": [DOWN, false, "delay", "s"],
	&"wind_up_add": [DOWN, false, "charge", "s"],
	&"extra_pierce": [UP, true, "pierce", ""],
	&"shot_add": [UP, true, "shots", ""],
	&"spread_mult": [DOWN, false, "spread", ""],
	&"lifetime_mult": [UP, false, "duration", ""],
	&"lifetime_base": [UP, false, "circling time", "s"],
	&"reach_mult": [UP, false, "reach", ""],
	&"extra_draws": [UP, true, "spells", ""],
	&"repeats": [UP, true, "repeats", ""],
	&"repeat_interval": [DOWN, false, "time between", "s"],
	PAYLOAD_MANA: [DOWN, false, "spell's mana", ""],
	&"copy_levels": [UP, true, "copied level", ""],
}
## What a modifier's `behaviour_strength` is, by behaviour (`ModifierBase.Behaviour`), as `NUMBERS`
## has it. A behaviour that does not use its strength (it is 1: ghost, mirror, deflect...) is not here:
## its strength is no better at any level.
const STRENGTHS: Dictionary = {
	ModifierBase.Behaviour.HOMING: [DOWN, false, "turn", ""],
	ModifierBase.Behaviour.CHAIN: [UP, true, "jumps", ""],
	ModifierBase.Behaviour.SHIELD: [UP, true, "blocks", ""],
	ModifierBase.Behaviour.BLAST: [UP, false, "blast", ""],
	ModifierBase.Behaviour.RECOIL: [UP, false, "recoil", ""],
	ModifierBase.Behaviour.BOUNCE: [UP, true, "bounces", ""],
	ModifierBase.Behaviour.ECHO: [DOWN, false, "echo wait", "s"],
	ModifierBase.Behaviour.LINGER: [UP, false, "linger", ""],
	ModifierBase.Behaviour.HEAVY: [UP, false, "knockback", ""],
	ModifierBase.Behaviour.SIPHON: [UP, false, "mana back", ""],
	ModifierBase.Behaviour.STICKY: [UP, false, "stick", ""],
	ModifierBase.Behaviour.MAGNET: [UP, false, "pull", ""],
	ModifierBase.Behaviour.SPIRAL: [UP, false, "sway", ""],
	ModifierBase.Behaviour.GROWTH: [UP, false, "growth", ""],
	ModifierBase.Behaviour.ZAP: [UP, false, "zap chance", ""],
	ModifierBase.Behaviour.POSSESS: [UP, false, "possess", ""],
	ModifierBase.Behaviour.PENTA: [UP, true, "copies", ""],
	ModifierBase.Behaviour.NOVA: [UP, true, "copies", ""],
	ModifierBase.Behaviour.ORBIT: [UP, false, "turns", ""],
	ModifierBase.Behaviour.BARRIER: [UP, true, "blocks", ""],
	ModifierBase.Behaviour.SPILL: [UP, false, "spill", ""],
	ModifierBase.Behaviour.CURL: [UP, false, "curl", ""],
	ModifierBase.Behaviour.SECOND_LOOK: [DOWN, false, "stop", "s"],
	ModifierBase.Behaviour.REEL: [UP, false, "weight drawn", ""],
	ModifierBase.Behaviour.FENCE: [UP, true, "arcs", ""],
	ModifierBase.Behaviour.SECOND_CHANCE: [UP, false, "ghost time", "s"],
	ModifierBase.Behaviour.SNIP: [UP, false, "health it takes", ""],
	ModifierBase.Behaviour.OUTBREAK: [UP, true, "reach of its reactions", ""],
}
## A timer trigger's `wind_up` as `NUMBERS` has it: its tick, the wait between its fires.
const TICK: Array = [DOWN, false, "wait", "s"]
## Numbers of a card that are never a level's: what it is, not how much.
const NOT_NUMBERS: Array[StringName] = [&"complexity", &"rarity", &"event", &"mode", &"what", &"staff_pose"]


## `level` kept to a real level (FIRST to TOP).
static func clamp_level(level: int) -> int:
	return clampi(level, FIRST, TOP)


## Row `row`'s factor at `level` (clamped).
static func factor(row: int, level: int) -> float:
	return ROWS[row * TOP + clamp_level(level) - FIRST]


## The level of slot `slot` of `levels` (by slot; a slot past it, or an empty row: FIRST).
static func level_at(levels: PackedInt32Array, slot: int) -> int:
	return clamp_level(levels[slot]) if slot >= 0 and slot < levels.size() else FIRST


## True when `levels` lifts any slot above the first level (an empty row: none).
static func any_above(levels: PackedInt32Array) -> bool:
	for level: int in levels:
		if level > FIRST:
			return true
	return false


## What a level improves on `card`: its own rules (`SpellComponent.levels`), else its kind's row as
## rules. Empty for null.
static func rules_of(card: SpellComponent) -> Array[CardLevel]:
	var out: Array[CardLevel] = []
	if card == null:
		return out
	if not card.levels.is_empty():
		out.assign(card.levels)
		return out
	if card is CarrierCard:
		out.append(_row_rule(&"base_damage", DAMAGE))
	elif card is ModifierBase:
		out.append(_row_rule(&"behaviour_strength", BEHAVIOUR))
	elif card is ElementBase:
		out.append(_row_rule(&"status_strength", STATUS))
		out.append(_row_rule(&"status_duration", STATUS))
	elif card is MulticastBase:
		out.append(_row_rule(&"mana_cost", MANA))
	elif card is TriggerBase:
		out.append(_row_rule(PAYLOAD_MANA, MANA))
	return out


## `card` as it is compiled at `level`: itself at the first level (or for null, or when its rules
## name only its payload's mana), else a copy with the numbers its rules name improved. A whole
## number stays whole (rounded).
static func leveled(card: SpellComponent, level: int) -> SpellComponent:
	var at: int = clamp_level(level)
	if card == null or at == FIRST:
		return card
	var made: SpellComponent = null
	for rule: CardLevel in rules_of(card):
		if rule.number == PAYLOAD_MANA or not has_number(card, rule.number):
			continue
		if made == null:
			made = card.duplicate() as SpellComponent
		var before: Variant = made.get(rule.number)
		var after: float = rule.changed(float(before), at)
		made.set(rule.number, roundi(after) if before is int else after)
	return made if made != null else card


## The mana of a payload that `trigger` at `level` fires, `mana` at the first level (its rules on
## `PAYLOAD_MANA`).
static func payload_mana(trigger: SpellComponent, mana: float, level: int) -> float:
	var out: float = mana
	for rule: CardLevel in rules_of(trigger):
		if rule.number == PAYLOAD_MANA:
			out = rule.changed(out, level)
	return out


## Number `number` of `card` at `level`, as the game reads it: a whole count whole (`NUMBERS`), a
## trigger's payload mana as a factor (1 at the first level).
static func number_at(card: SpellComponent, number: StringName, level: int) -> float:
	var value: float
	if number == PAYLOAD_MANA:
		value = payload_mana(card, 1.0, level)
	else:
		value = float(leveled(card, level).get(number))
	var row: Array = _row_of(card, number)
	return floorf(value + 0.000001) if not row.is_empty() and bool(row[1]) else value


## Which way number `number` of `card` is better: UP, DOWN, or 0 when a level never makes it better
## (a number not in `NUMBERS`, a strength its behaviour does not use).
static func better(card: SpellComponent, number: StringName) -> int:
	var row: Array = _row_of(card, number)
	return int(row[0]) if not row.is_empty() else 0


## True when `card` has a number `number` a level may change: a number field of it that is not what it
## is (`NOT_NUMBERS`), or `PAYLOAD_MANA` on a trigger.
static func has_number(card: SpellComponent, number: StringName) -> bool:
	if card == null or number == &"" or NOT_NUMBERS.has(number):
		return false
	if number == PAYLOAD_MANA:
		return card is TriggerBase
	var value: Variant = card.get(number)
	return value is float or value is int


## What `card` at `level` does more, in words, for the builder (empty at the first level): "Level 3:
## jumps +2", "Level 2: turn x0.8, reach x1.25"; a factor (`*_mult`) as the factor it becomes ("Level 3:
## size x2" for bigger's 1.6 + 0.4).
static func line(card: SpellComponent, level: int) -> String:
	var at: int = clamp_level(level)
	if card == null or at == FIRST:
		return ""
	var parts := PackedStringArray()
	for rule: CardLevel in rules_of(card):
		var row: Array = _row_of(card, rule.number)
		var word: String = String(row[2]) if not row.is_empty() else String(rule.number).replace("_", " ")
		var unit: String = String(row[3]) if not row.is_empty() else ""
		var amount: float = rule.amount_at(at)
		if String(rule.number).ends_with("_mult"):
			# A factor of the carrier's reads as the factor it becomes ("size x2"), never as an amount
			# added to a factor ("size +0.4" would read as pixels).
			parts.append("%s x%s" % [word, _short(rule.changed(float(card.get(rule.number)), at))])
		elif rule.how == StatChange.How.ADD:
			parts.append("%s %s%s%s" % [word, "+" if amount >= 0.0 else "-", _short(absf(amount)), unit])
		else:
			parts.append("%s x%s" % [word, _short(amount)])
	return "Level %d: %s" % [at, ", ".join(parts)]


# --- Inside -----------------------------------------------------------------------------

static func _row_rule(number: StringName, row: int) -> CardLevel:
	return CardLevel.make(number, StatChange.How.TIMES, factor(row, 2), factor(row, 3))


## `NUMBERS`' row for `number` of `card` (a strength's by its behaviour), [] for none.
static func _row_of(card: SpellComponent, number: StringName) -> Array:
	if number == &"behaviour_strength":
		var modifier := card as ModifierBase
		return STRENGTHS.get(modifier.behaviour, []) if modifier != null else []
	var trigger := card as TriggerBase
	if number == &"wind_up" and trigger != null and trigger.event == TriggerBase.Event.TIMER:
		return TICK
	return NUMBERS.get(number, [])


## At most two decimals, no trailing zeros, the leading zero kept (as the builder's numbers).
static func _short(value: float) -> String:
	var text: String = "%.2f" % value
	return text.rstrip("0").rstrip(".")
