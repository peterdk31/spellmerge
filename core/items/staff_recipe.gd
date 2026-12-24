class_name StaffRecipe
extends Resource
## A named idea for a staff's build (`content/staff_recipes/<id>.tres`, found by the registry under
## `staff_recipes`): the cards that make the idea, in staff order, some of them a choice, some left open.
## `StaffBuilder` fills one for an elite's rolled staff (gameplay/run/elite_staffs.gd) and keeps the filled
## build only when every card of it works (`BuildCheck`).
##
## Each entry of `slots` is one card, written as one of:
## - a card's id (`"nova"`), or several to draw one of (`"bolt rocket"`);
## - `"any_element"` or `"any_modifier"`: an open slot, any card of that kind that does something there. It
##   stays empty where none does.

## The registry folder of the recipes.
const FOLDER: StringName = &"staff_recipes"

## What a build is for, so that an elite's staffs go together (`EliteStaffs.PLANS`): `pattern`, shots to
## read and walk through; `aimed`, sent at one wizard; `ground`, what lies or stands on the floor;
## `close`, for a foe near by.
const PATTERN: StringName = &"pattern"
const AIMED: StringName = &"aimed"
const GROUND: StringName = &"ground"
const CLOSE: StringName = &"close"
const ROLES: Array[StringName] = [PATTERN, AIMED, GROUND, CLOSE]

## Who can play it: a body that keeps its range (`far`), one that goes in to strike (`near`).
const FAR: StringName = &"far"
const NEAR: StringName = &"near"
const STYLES: Array[StringName] = [FAR, NEAR]

## An open slot's word, and the kind of card (`SpellComponent.kind`) it takes.
const OPEN: Dictionary[StringName, StringName] = {&"any_element": &"element", &"any_modifier": &"modifier"}

## The file's name.
@export var id: StringName = &""
## The idea in a line, for whoever tunes it.
@export_multiline var idea: String = ""
@export var role: StringName = AIMED
@export var suits: Array[StringName] = [FAR, NEAR]
## The least roll tier it is for (`LootTier`: 0 common to 4 fabled).
@export_range(0, 4) var least_tier: int = 0
## How often it is drawn against the others that fit.
@export_range(0.01, 100.0) var weight: float = 1.0
## How far off a foe every cast of the filled build must serve (pixels), so that no card drawn turns a shot
## for afar into one that stays at the caster's feet; 0: anywhere.
@export_range(0.0, 400.0) var least_reach: float = 0.0
@export var slots: PackedStringArray = PackedStringArray()


## The words of slot `at`: card ids to draw one of, or one word of OPEN.
func words(at: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for word: String in slots[at].split(" ", false):
		out.append(StringName(word))
	return out


## The kind of card open slot `at` takes; `&""` for one that names its cards.
func open_kind(at: int) -> StringName:
	return OPEN.get(StringName(slots[at].strip_edges()), &"")


## How many cards it has at the least: its open slots left empty.
func least_cards() -> int:
	var count: int = 0
	for at in slots.size():
		if open_kind(at) == &"":
			count += 1
	return count


## One line a problem, with its fix; empty when all is well. `known`: every card's id.
func problems(known: Array[StringName]) -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"" or idea == "":
		out.append("%s: give it an id and an idea" % id)
	if not ROLES.has(role):
		out.append("%s: the role '%s' is none of %s" % [id, role, ROLES])
	if suits.is_empty():
		out.append("%s: it suits nobody: name %s or %s" % [id, FAR, NEAR])
	for style: StringName in suits:
		if not STYLES.has(style):
			out.append("%s: it suits '%s', none of %s" % [id, style, STYLES])
	if least_cards() == 0:
		out.append("%s: no slot names a card" % id)
	for at in slots.size():
		if open_kind(at) != &"":
			continue
		if words(at).is_empty():
			out.append("%s: slot %d is empty: name a card or an open slot %s" % [id, at, OPEN.keys()])
		for word: StringName in words(at):
			if not known.has(word):
				out.append("%s: slot %d names '%s', no card" % [id, at, word])
	return out
