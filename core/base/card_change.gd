class_name CardChange
extends Resource
## A number a relic changes on the cards that match (docs/milestones/run-loop.md, "Relics": RL7a): the
## cards of these kinds (`kinds`) and these ids (`ids`), their number `number` set to, raised by or
## multiplied by `amount` (`how`, as a stat change's). The compiler applies it after a card's own numbers
## and its level (`StaffCompiler`, `CardLevels`), to a copy, so the card itself is never changed and a
## card it does not name is read as it is. Read-only content, shared like a card: a relic's list holds
## these (`RelicBase.card_changes`).
##
##     # Every carrier's damage ×1.2: kinds [&"carrier"], number &"base_damage", how TIMES, amount 1.2.

## The kinds of card it changes (`SpellComponent.kind`: carrier, element, modifier, trigger, multicast);
## empty: every kind.
@export var kinds: Array[StringName] = []
## The cards it changes, by id; empty: every card of its kinds.
@export var ids: Array[StringName] = []
## The number it changes: a card's number field (`base_damage`, `behaviour_strength`, `mana_cost`...).
@export var number: StringName = &""
## How `amount` changes it.
@export var how: StatChange.How = StatChange.How.TIMES
## The amount.
@export var amount: float = 1.0

## The kinds of card (`SpellComponent.kind`).
const KINDS: Array[StringName] = [&"carrier", &"element", &"modifier", &"trigger", &"multicast"]


## True when it changes `card`: one of its kinds and its ids, and the card has the number.
func applies_to(card: SpellComponent) -> bool:
	if card == null or (not kinds.is_empty() and not kinds.has(card.kind())):
		return false
	if not ids.is_empty() and not ids.has(card.id):
		return false
	return _numeric(card.get(number))


## `card` with its number changed, written into `card` (a copy the caller made; `applies_to` first).
## A whole number stays whole (rounded).
func apply(card: SpellComponent) -> void:
	var before: Variant = card.get(number)
	var after: float = StatChange.make(number, amount, how).changed(float(before))
	card.set(number, roundi(after) if before is int else after)


## What is wrong with it, one line each, named by `what`: no number, a kind no card has, a number no
## card of its kinds has, an amount that is not a number.
func problems(what: String) -> PackedStringArray:
	var found := PackedStringArray()
	if number == &"":
		found.append("%s: a card change names no number; set its number (a card's field, as base_damage)." % what)
	if not is_finite(amount):
		found.append("%s: the change of '%s' has an amount %s that is not a number." % [what, number, amount])
	var has: bool = false
	for kind: StringName in (kinds if not kinds.is_empty() else KINDS):
		var sample: SpellComponent = _sample(kind)
		if sample == null:
			found.append("%s: no kind of card is '%s' (carrier, element, modifier, trigger, multicast)." % [what, kind])
			continue
		has = has or _numeric(sample.get(number))
	if number != &"" and not has:
		found.append("%s: no card of its kinds has a number '%s'." % [what, number])
	return found


## A plain card of `kind`, null for no kind.
static func _sample(kind: StringName) -> SpellComponent:
	match kind:
		&"carrier":
			return CarrierCard.new()
		&"element":
			return ElementBase.new()
		&"modifier":
			return ModifierBase.new()
		&"trigger":
			return TriggerBase.new()
		&"multicast":
			return MulticastBase.new()
	return null


static func _numeric(value: Variant) -> bool:
	return value is float or value is int
