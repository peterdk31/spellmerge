class_name StaffRollRules
extends Resource
## The rules of one roll tier of staffs (run loop RL5a, docs/milestones/run-loop.md, "Rolled staffs"):
## `content/staff_rolls/<id>.tres`, found by the registry under `staff_rolls` (`StaffRoll.FOLDER`).
## `StaffRoll.roll` reads them and nothing else besides its dice.
##
## - **Each number's range** (`ranges`: a `StaffNumbers` field to Vector2(worst, best) in its own
##   units, so a cooldown's is (long, short)): a rolled number lies between the two, at its quality
##   (0 at the worst end, 1 at the best). Within `StaffRoll.SCALE` (`problems`), but for a kind with `own_ranges`.
## - **The budget** trades the numbers off, so no staff is best at everything: the qualities, each
##   counted by its `weights` entry, add up to the roll's spend, a share of the whole between
##   `spend_low` and `spend_high` (`spend_ease` bends it: above 1, a high spend is rare). More slots
##   buy a longer cooldown: one number high leaves less for the rest.
## - **What may be on it:** `card_chance` of one card of `cards` in its first slot, `sigil_chance` of
##   one sigil of `sigils`.
## - **Its look:** one of `heads` (content staffs of `content/wizard/staffs/`: its head, cues, draw and
##   face; its numbers are the roll's).
## - **Its name:** `words` (a field to the word for a staff whose best number it is: "Quick" for
##   the cooldown) before its head's name: "Quick Curl staff".

## Unique name, the file's name: a roll tier (`common`, `rare`, ...).
@export var id: StringName = &""
## By `StaffNumbers` field: Vector2(worst, best). A field left out keeps its head's number.
@export var ranges: Dictionary = {}
## Its ranges are its own wherever it is found: they may pass `StaffRoll.SCALE` (never `StaffBase.ranges()`) and do not
## grow with the place (`StaffGrowth`). For a kind of staff that is unlike the others (the Wellspring).
@export var own_ranges: bool = false
## The place of the run from which a boss may leave one of these among the staffs to pick from (0: never), and the
## chance of it for each player's pick (`BossStaffs`).
@export_range(0, 5) var boss_from: int = 0
@export_range(0.0, 1.0) var boss_chance: float = 0.0
## By field (its name as a String): what a step of its quality costs of the spend (1 when left out).
@export var weights: Dictionary = {}
## The spend, as a share of the whole (every quality at its best): from `spend_low` to `spend_high`,
## its die raised to `spend_ease` first.
@export_range(0.0, 1.0) var spend_low: float = 0.2
@export_range(0.0, 1.0) var spend_high: float = 0.8
@export_range(0.25, 8.0) var spend_ease: float = 1.0
## The chance of a card on it (one of `cards`, in its first slot) and of a sigil (one of `sigils`).
@export_range(0.0, 1.0) var card_chance: float = 0.0
@export var cards: Array[StringName] = []
@export_range(0.0, 1.0) var sigil_chance: float = 0.0
@export var sigils: Array[StringName] = []
## The heads it may take (one of them, evenly).
@export var heads: Array[StaffBase] = []
## By field: the word a staff whose best number it is gets before its head's name.
@export var words: Dictionary = {}


## One line a problem, each with its fix; empty when it rolls: a head, ranges within
## `StaffRoll.SCALE` that name real fields, weights above 0, a spend that fits, words that are names.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if heads.is_empty() or heads.has(null):
		out.append("%s: no heads, or an empty one: list content staffs in heads" % id)
	if (boss_from > 0) != (boss_chance > 0.0):
		out.append("%s: boss_from %d with a boss_chance of %s: a boss leaves it with both, or never with neither" % [id, boss_from, boss_chance])
	var limits: Dictionary = StaffBase.new().ranges()
	for field: Variant in ranges:
		var name := StringName(str(field))
		if not StaffRoll.SCALE.has(name):
			out.append("%s: ranges names '%s', no number a staff rolls (StaffNumbers.FIELDS)" % [id, name])
			continue
		if not ranges[field] is Vector2:
			out.append("%s: the range of %s is not a Vector2(worst, best)" % [id, name])
			continue
		var span: Vector2 = ranges[field]
		var scale: Vector2 = StaffRoll.SCALE[name]
		var most: Vector2 = limits[String(name)] if own_ranges else scale
		if not (StaffRoll.within(span.x, most) and StaffRoll.within(span.y, most)):
			out.append("%s: the range of %s %s passes the scale %s: keep it within %s" % [id, name, span, most, "StaffBase.ranges()" if own_ranges else "StaffRoll.SCALE"])
		elif (span.y - span.x) * (scale.y - scale.x) < 0.0:
			out.append("%s: the range of %s %s runs best to worst: write it Vector2(worst, best)" % [id, name, span])
	for field: Variant in weights:
		if not ranges.has(field) or float(weights[field]) <= 0.0:
			out.append("%s: the weight of %s is for no range, or not above 0" % [id, field])
	if spend_low > spend_high:
		out.append("%s: spend_low %s is above spend_high %s" % [id, spend_low, spend_high])
	if card_chance > 0.0 and cards.is_empty():
		out.append("%s: a card_chance with no cards to put on: list them in cards" % id)
	if sigil_chance > 0.0 and sigils.is_empty():
		out.append("%s: a sigil_chance with no sigils to put on: list them in sigils" % id)
	for field: Variant in words:
		if not StaffNumbers.is_name(str(words[field])):
			out.append("%s: the word for %s is not letters" % [id, field])
	return out


## What a step of `field`'s quality costs (1 when not listed). The keys are the fields' names as
## Strings, as a `.tres` writes them.
func weight_of(field: StringName) -> float:
	return float(weights.get(String(field), 1.0))


## A rolled field's range, Vector2(worst, best) (its scale's for a field it does not roll).
func range_of(field: StringName) -> Vector2:
	return ranges.get(String(field), StaffRoll.SCALE[field]) as Vector2


## A rolled field's range in the run's `place`th place: grown by it (`StaffRoll.GROWTH`), or its own everywhere
## (`own_ranges`).
func range_at(field: StringName, place: int) -> Vector2:
	var own: Vector2 = range_of(field)
	return own if own_ranges else StaffRoll.GROWTH.range_at(field, place, own)


## Whether `field` is rolled (has a range here).
func rolls(field: StringName) -> bool:
	return ranges.has(String(field))
