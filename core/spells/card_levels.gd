class_name CardLevels
extends RefCounted
## What a card's level does (docs/milestones/run-loop.md, RL6a, "Card levels and the Spellmerger"): a
## card at level 2 or 3 is compiled with its numbers scaled by its kind's row, never with another
## behaviour. **A level never changes what a card does, only how much.** One rule a kind (the owner's
## answer 4: a card's own override may come later); level 3 is the top.
##
## - **a carrier:** its damage (`CarrierCard.base_damage`) ×1.3 and ×1.6;
## - **a modifier:** its `behaviour_strength` ×1.25 and ×1.5 (a modifier of numbers only keeps them);
## - **an element:** its status strength and length (`status_strength`, `status_duration`) ×1.25 and ×1.5;
## - **a multicast:** its mana cost ×0.85 and ×0.7;
## - **a trigger:** the mana of the payload it fires ×0.85 and ×0.7 (a trigger costs none itself).
##
## The compiler (`StaffCompiler`) reads every card at its slot's level through `leveled`: the card itself
## at level 1, else a copy with those numbers scaled, so the rest of the compiler reads a level 2 bolt
## as it reads any bolt. Pure: a function of the card and the level, the same on every machine.
## A stack's level (`ItemStack.level`, a staff's slots' `ItemStack.levels`) is clamped here
## (`clamp_level`), so a level read off a save or the wire is always one of FIRST to TOP.
##
##     var damage: float = 10.0 * CardLevels.factor(CardLevels.DAMAGE, 2)   # 13.0

## The first level (every card as it drops) and the top.
const FIRST: int = 1
const TOP: int = 3
## The rows (`ROWS`): which number of a card a level scales.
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


## `card` as it is compiled at `level`: itself at the first level (or for null), else a copy with its
## kind's numbers scaled. A trigger's copy is itself: its level scales the mana of its payload, which
## the compiler does where it reads it (`payload_mana`).
static func leveled(card: SpellComponent, level: int) -> SpellComponent:
	var at: int = clamp_level(level)
	if card == null or at == FIRST or card is TriggerBase:
		return card
	var made: SpellComponent = card.duplicate() as SpellComponent
	if made is CarrierCard:
		(made as CarrierCard).base_damage *= factor(DAMAGE, at)
	elif made is ModifierBase:
		(made as ModifierBase).behaviour_strength *= factor(BEHAVIOUR, at)
	elif made is ElementBase:
		var element := made as ElementBase
		element.status_strength *= factor(STATUS, at)
		element.status_duration *= factor(STATUS, at)
	elif made is MulticastBase:
		(made as MulticastBase).mana_cost *= factor(MANA, at)
	return made


## The mana of a payload a trigger at `level` fires, `mana` at the first level.
static func payload_mana(mana: float, level: int) -> float:
	return mana * factor(MANA, level)
