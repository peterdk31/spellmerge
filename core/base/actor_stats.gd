class_name ActorStats
extends Resource
## An actor's stats (boss plan OB7, docs/milestones/boss-old-broom.md, "Actor stats"): read-only
## data shared like a card, named by an enemy (`EnemyBase.stats`), a boss's phase
## (`EnemyPhase.stats`), a prop (`PropBase.stats`) or a wizard's scene (its `Stats` component's
## `base`). The body copies the numbers into its own state as it enters play (the actor kit's
## `Stats`, gameplay/actor); what changes them later (a phase, and later relics and difficulty)
## changes the copy, never this resource. Every default leaves the game as it is.

## The elements a body resists or is weak to, one number each (the owner, 2026-12-28: "Fire, frost and
## lightning"; docs/milestones/resistances.md): it counts for the element's status and for its damage.
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"lightning"]
## How much of a resistance its damage feels, and the most of an element's damage any resistance takes
## away: half as much as of its status's time, and never more than a quarter, so nothing is ever proof
## against a staff of one element (the wizard, whom no frost slows, too). A weakness counts whole.
const DAMAGE_PART: float = 0.5
const MOST_DAMAGE_RESISTED: float = 0.25

## × the damage of the body's spell hits and what follows from them: heavy's slam, a burn its hit
## puts on. Not its contact damage (its own number) nor its heals.
@export_range(0.0, 10.0, 0.05, "or_greater") var power: float = 1.0
## The most one of its casts takes from one body, in points of health, however many of its shots hit (0: no limit):
## counted by its staff, over `HarmCaps.CAST_SECONDS` from the first hit (gameplay/combat).
@export_range(0.0, 1000.0, 1.0, "or_greater") var cast_at_most: float = 0.0
## The most that shots it turned back (`deflect`) take from one body, and what they set alight, over
## `HarmCaps.RETURNED_SECONDS` from the first hit (0: no limit).
@export_range(0.0, 1000.0, 1.0, "or_greater") var returned_at_most: float = 0.0
## What it casts itself does it no harm: nobody can lead it onto its own runes.
@export var spares_itself: bool = false
## A shove on the body (a spell's knockback, a pull) is divided by it. Above 0.
@export_range(0.05, 20.0, 0.05, "or_greater") var mass: float = 1.0
## × the size of the body's spells (a shot's radius, a pulse's ring, a blast, a swing's arc, a pool): the
## actor's counterpart of `bigger`'s radius, without its damage or speed. Above 0.
@export_range(0.05, 4.0, 0.05, "or_greater") var spell_scale: float = 1.0
## The three elements' resistances (-1 to 1; below 0 a weakness): the element's status (a burn; a chill
## and a freeze; a static charge) lasts (1 - share) as long, 1 never takes it, and the element's hits do
## `damage_times` their damage.
@export_range(-1.0, 1.0, 0.05) var resist_fire: float = 0.0
@export_range(-1.0, 1.0, 0.05) var resist_frost: float = 0.0
@export_range(-1.0, 1.0, 0.05) var resist_lightning: float = 0.0
## The other statuses' shares resisted (0 to 1), of their time alone: (1 - share) as long.
@export_range(0.0, 1.0, 0.05) var resist_gust: float = 0.0
@export_range(0.0, 1.0, 0.05) var resist_hex: float = 0.0
@export_range(0.0, 1.0, 0.05) var resist_soak: float = 0.0
## A possession of the body lasts (1 - share) as long.
@export_range(0.0, 1.0, 0.05) var resist_possess: float = 0.0


## How many times its damage an element's hit does to a body that resists `share` of the element: less
## by DAMAGE_PART of the share (at most MOST_DAMAGE_RESISTED), or more by the whole of a weakness.
static func damage_times(share: float) -> float:
	return 1.0 - (minf(share * DAMAGE_PART, MOST_DAMAGE_RESISTED) if share > 0.0 else share)


## The share of `status` resisted (0 to 1; below 0 a weakness, an element's alone): a burn is fire's, a
## chill and a freeze frost's, static lightning's; anything else 0.
func resist_of(status: StringName) -> float:
	match status:
		&"burn":
			return clampf(resist_fire, -1.0, 1.0)
		&"chill", &"freeze":
			return clampf(resist_frost, -1.0, 1.0)
		&"gust":
			return clampf(resist_gust, 0.0, 1.0)
		&"hex":
			return clampf(resist_hex, 0.0, 1.0)
		&"static":
			return clampf(resist_lightning, -1.0, 1.0)
		&"soak":
			return clampf(resist_soak, 0.0, 1.0)
		&"possess":
			return clampf(resist_possess, 0.0, 1.0)
	return 0.0


## What is wrong with the numbers, as lines for the content checks (empty when nothing is): a mass
## or spell scale of 0 or less, a power below 0, a share outside its range.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if not (power >= 0.0):
		out.append("power is below 0: set it to 0 or more (1 leaves the hits as they are)")
	if not (cast_at_most >= 0.0) or not (returned_at_most >= 0.0):
		out.append("cast_at_most or returned_at_most is below 0: points of health, or 0 for no limit")
	if not (mass > 0.0):
		out.append("mass is 0 or less: set it above 0 (1 leaves shoves as they are)")
	if not (spell_scale > 0.0):
		out.append("spell_scale is 0 or less: set it above 0 (1 leaves the spells' size as it is)")
	var elements: Dictionary[StringName, float] = {&"fire": resist_fire, &"frost": resist_frost, &"lightning": resist_lightning}
	for element: StringName in elements:
		if not (absf(elements[element]) <= 1.0):
			out.append("resist_%s is outside -1 to 1: a share of the element's time, below 0 a weakness" % element)
	var shares: Dictionary[StringName, float] = {&"gust": resist_gust, &"hex": resist_hex, &"soak": resist_soak, &"possess": resist_possess}
	for status: StringName in shares:
		if not (shares[status] >= 0.0 and shares[status] <= 1.0):
			out.append("resist_%s is outside 0 to 1: a share of the status's time" % status)
	return out
