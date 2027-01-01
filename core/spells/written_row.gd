class_name WrittenRow
extends RefCounted
## A staff's row with its copy cards (`CopyBase`) written out: the cards `StaffCompiler` reads, each with its
## level and the slot it stands in (docs/milestones/copy-cards.md, "The reading rule"). A row with no copy card
## is the row itself.
##
## A copy of the last spell stands for a carrier and that carrier's own cards, never for another such copy,
## so what is written out holds no copy card: each slot holds at most one carrier, and reading it ends as
## reading any row does.

## What a card of the row is: one of the staff's own (or what a copy of one card became), or, of a copied
## spell, a card it brought along or its carrier. A slot's own card or a copy's carrier is the one told by
## the slot; a card brought along has none.
enum Part { OWN, ALONG, SPELL }

## The cards in the order they are read, null for an empty slot (an unknown card, a copy of nothing).
var cards: Array[SpellComponent] = []
## Their levels.
var levels: PackedInt32Array = PackedInt32Array()
## The slot each stands in.
var slots: PackedInt32Array = PackedInt32Array()
## What each is: a `Part`.
var parts: PackedByteArray = PackedByteArray()
## Slot of each copy card -> the ids of the cards it stands for (an Array[StringName]; the last is the one it
## became, a spell's its carrier).
var copies: Dictionary = {}
## Slot of each copy card that has nothing to copy -> true.
var empty_copies: Dictionary = {}
## Slot of each copy card above the first level whose level adds nothing, for all it copies is at the top level
## already -> true.
var topped: Dictionary = {}


## `row` (a staff's cards by slot, null for none) at `row_levels` (by slot, each a real level), written out.
static func of(row: Array[SpellComponent], row_levels: PackedInt32Array) -> WrittenRow:
	var out := WrittenRow.new()
	var stand: Array[SpellComponent] = row.duplicate()
	var at_level: PackedInt32Array = row_levels.duplicate()
	out._copy_before(stand, at_level)
	var last: PackedInt32Array = _last_spell(stand)
	for slot in stand.size():
		var copy := stand[slot] as CopyBase
		if copy == null:
			out._add(stand[slot], at_level[slot], slot, Part.OWN)
			if row[slot] is CopyBase and stand[slot] != null:
				out.copies[slot] = [stand[slot].id] as Array[StringName]
		elif last.is_empty():
			out._add(null, CardLevels.FIRST, slot, Part.OWN)
			out.empty_copies[slot] = true
		else:
			var ids: Array[StringName] = []
			for from: int in last:
				ids.append(stand[from].id)
				out._add(stand[from], _raised(at_level[from], copy, at_level[slot]), slot, Part.SPELL if from == last[last.size() - 1] else Part.ALONG)
			out.copies[slot] = ids
			var sources := PackedInt32Array()
			for from: int in last:
				sources.append(at_level[from])
			out._note_topped(slot, at_level[slot], sources)
	return out


## Each copy of the card before it in `stand` becomes that card, from the left, at its level raised.
func _copy_before(stand: Array[SpellComponent], at_level: PackedInt32Array) -> void:
	var before: int = -1
	for slot in stand.size():
		var copy := stand[slot] as CopyBase
		if copy != null and copy.what == CopyBase.What.CARD_BEFORE:
			stand[slot] = stand[before] if before >= 0 else null
			if before < 0:
				empty_copies[slot] = true
			else:
				_note_topped(slot, at_level[slot], [at_level[before]])
				at_level[slot] = _raised(at_level[before], copy, at_level[slot])
		if stand[slot] != null:
			before = slot


## The slots of the last spell of `stand`, in order: its own cards, then its carrier. Empty for no carrier.
static func _last_spell(stand: Array[SpellComponent]) -> PackedInt32Array:
	var out := PackedInt32Array()
	for slot in range(stand.size() - 1, -1, -1):
		var card: SpellComponent = stand[slot]
		if out.is_empty():
			if card is CarrierCard:
				out.append(slot)
		elif card is CarrierCard or card is CopyBase:
			break
		elif card is ModifierBase or card is ElementBase or card is TriggerBase:
			out.append(slot)
	out.reverse()
	return out


## Notes the copy card in `slot`, itself at `level`, as adding nothing by it when all of `sources`, the levels of
## the cards it copies, are the top one.
func _note_topped(slot: int, level: int, sources: PackedInt32Array) -> void:
	if level <= CardLevels.FIRST:
		return
	for source: int in sources:
		if source < CardLevels.TOP:
			return
	topped[slot] = true


## The level of a card at `level` as the copy card `copy`, itself at `copy_level`, copies it.
static func _raised(level: int, copy: CopyBase, copy_level: int) -> int:
	return CardLevels.clamp_level(level + (CardLevels.leveled(copy, copy_level) as CopyBase).copy_levels)


func _add(card: SpellComponent, level: int, slot: int, part: Part) -> void:
	cards.append(card)
	levels.append(level)
	slots.append(slot)
	parts.append(part)
