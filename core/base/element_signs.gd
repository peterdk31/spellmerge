class_name ElementSigns
extends RefCounted
## The small signs of what a body resists and is weak to (docs/milestones/resistances.md, "How a player
## sees it"): an element's own (a flame, a snowflake, a bolt: a shape each, so none is told by colour
## alone), a shield (it resists) and arrows (its weak spot). One home for them: the damage numbers put an
## element's beside a weak spot's number (gameplay/feel/damage_number_drawer.gd), the boss's bar all of
## them after its name (hud/panels/boss/boss_bar.gd).
##
## Pictures, a row a string, a pixel a character: `X` the colour, `o` lighter, `.` nothing. Drawing data
## only; the simulation never reads it.

## The elements' signs (`picture_of`), SIZE pixels wide and high. (Not one dictionary: a constant's
## packed arrays stay plain Arrays inside one, and a script that reads them as packed reads wrong memory.)
const FIRE: PackedStringArray = ["...X...", "..XX...", "..XXX.X", ".XXoXXX", "XXoooXX", "XXoooXX", ".XXoXX."]
const FROST: PackedStringArray = ["...X...", ".X.X.X.", "..XoX..", "XXoooXX", "..XoX..", ".X.X.X.", "...X..."]
const LIGHTNING: PackedStringArray = ["...XXX.", "..XXX..", ".XXX...", "XXoXXX.", "..XXX..", ".XX....", "XX....."]
## It resists; its weak spot. MARK_WIDE pixels wide, as high as an element's.
const SHIELD: PackedStringArray = ["XXXXX", "XoooX", "XoooX", "XoooX", ".XoX.", "..X..", "....."]
const ARROWS: PackedStringArray = ["..X..", ".XXX.", "XX.XX", "..X..", ".XXX.", "XX.XX", "....."]
const SIZE: int = 7
const MARK_WIDE: int = 5
## From this share on a resistance shows two shields.
const MUCH: float = 0.5

## The pictures' characters, as code points (read with `unicode_at`: no string a pixel).
const NONE: int = 46
const LIGHT: int = 111


## The sign of `element` (`ActorStats.ELEMENTS`); empty for any other.
static func picture_of(element: StringName) -> PackedStringArray:
	match element:
		&"fire":
			return FIRE
		&"frost":
			return FROST
		&"lightning":
			return LIGHTNING
	return PackedStringArray()


## The picture beside the element's for a body that resists `share` of it (below 0: its weak spot).
static func mark_of(share: float) -> PackedStringArray:
	return ARROWS if share < 0.0 else SHIELD


## How many of them: two for MUCH and more.
static func marks_of(share: float) -> int:
	return 2 if share >= MUCH else 1
