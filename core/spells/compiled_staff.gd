class_name CompiledStaff
extends RefCounted
## A staff's cards compiled into its cycle (`Spells.compile_staff`, staffs A4): the casts it
## makes from its first card until its cycle ends. Reading is deterministic, so the cycle is
## computed once per build change. Read-only data for the spell runtime and the builder view.

## Made whole by the staff compiler and never changed after: the state walk hashes it once
## (core/sim/README.md).
const FROZEN: bool = true

## The staff the cards sit in, and the card ids by slot (`&""` for an empty slot).
var staff: StaffBase = null
var cards: Array[StringName] = []
## The cards' levels by slot, as long as `cards` (run loop RL6a; 1 for an empty slot).
var levels: PackedInt32Array = PackedInt32Array()
## Slot of each copy card (`CopyBase`) -> the ids of the cards it stands for, the one it became last
## (`WrittenRow.copies`). One with nothing to copy is in `wasted`.
var copies: Dictionary = {}
## Slot of each copy card whose own level adds nothing -> true (`WrittenRow.topped`).
var copies_topped: Dictionary = {}
## The casts of one cycle, in order; empty when the staff holds no card.
var casts: Array[CompiledCast] = []
## Every compiled spell of the cycle, payloads included; a spell's `node` is
## its index here (the tag of its shots carries it, staffs A5).
var nodes: Array[CompiledSpell] = []
## Slots whose card did nothing in any cast that read it -> true, for the builder to
## grey out. A card that is useful in one cast and wasted in another is not listed.
var wasted: Dictionary = {}
## The relics it was compiled with (run loop RL7a, `RelicBase`: their grafts and card changes), by id.
var relics: Array[StringName] = []

## A copy of another's spell (a staff whose sigil copies, `SigilBase.copies`; its Caster sets it once, as
## it is made): its casts are never told as its caster's last (`Spells.last_cast`), so no copy is copied.
var copied: bool = false


func is_empty() -> bool:
	return casts.is_empty()
