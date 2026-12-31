extends RefCounted
## The sounds a spell card names, read from the registry once each (docs/milestones/sound.md,
## "Carrier sounds" and "Hits by carrier"): a carrier's `cast_sound`, `hit_sound` and `held_sound`,
## an infusion's `cast_hint`, `held_hint`, `hit_hint`, `status_hum` and `lent_chime`. Feel's cast sounds (`cast_sounds.gd`), its hits,
## its beam sounds (`beam_sounds.gd`) and its element sounds (`element_sounds.gd`) share one, so each card is read from the registry once in
## all; a card that is not of the kind a sound is asked of names none (`&""`).
##
## A sound once read is kept, by its card and what it is: nothing is allocated after a card's first.

## What a card's sound is for: which of its fields is read.
enum Use { CAST, HIT, HELD, STATUS, LENT }

## The registry folder the cards are in.
const SPELL_FOLDER: StringName = &"spells"

## The registry the cards are read from (anything with `get_resource(folder, id)`; null: every card
## names none). Setting it forgets what was read.
var registry: Object = null:
	set(value):
		registry = value
		for kept: Dictionary in _of + _of_foes:
			kept.clear()

## The sounds read so far, one dictionary a `Use` (a card's id to its sound), and a foe's.
var _of: Array[Dictionary] = [{}, {}, {}, {}, {}]
var _of_foes: Array[Dictionary] = [{}, {}, {}, {}, {}]


## The sound the card `card` names for `use`: a carrier's `cast_sound`, `hit_sound` or
## `held_sound`; an infusion's `cast_hint` (CAST), `held_hint` (HELD), `hit_hint` (HIT), `status_hum`
## (STATUS) or `lent_chime` (LENT); `&""` for none. `foe`: as a foe casts it (`CarrierCard.in_hands`).
func sound_of(card: StringName, use: Use, foe: bool = false) -> StringName:
	if card == &"":
		return &""
	var kept: Dictionary = _of_foes[use] if foe else _of[use]
	var known: Variant = kept.get(card)
	if known != null:
		return known as StringName
	var sound: StringName = &""
	if registry != null and registry.has_method(&"get_resource"):
		var resource: Resource = registry.call(&"get_resource", SPELL_FOLDER, card) as Resource
		if resource is CarrierCard:
			var carrier: CarrierCard = (resource as CarrierCard).in_hands(foe)
			match use:
				Use.CAST:
					sound = carrier.cast_sound
				Use.HIT:
					sound = carrier.hit_sound
				Use.HELD:
					sound = carrier.held_sound
		elif resource is ElementBase:
			var element: ElementBase = resource as ElementBase
			match use:
				Use.CAST:
					sound = element.cast_hint
				Use.HELD:
					sound = element.held_hint
				Use.HIT:
					sound = element.hit_hint
				Use.STATUS:
					sound = element.status_hum
				Use.LENT:
					sound = element.lent_chime
	kept[card] = sound
	return sound
