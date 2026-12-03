extends RefCounted
## The sound of loot landing or a chest bursting open, by its tier (docs/milestones/run-loop.md, RL1,
## "How it lands, by tier"): a soft tick, a light chime, a rising sting, a big sting heard from any
## view of this machine, and a fanfare-like sting with the music ducked under it (`LootLooks.SOUNDS`,
## each a recipe in audio/sfx/<id>/ baked by tools/sound.py). Played through Audio (`Audio.play`),
## whose ears leave the lower tiers silent in a room nobody of this machine is in; very rare and up
## play in the middle of the picture, heard from any view. One tier's sound plays once a frame at most
## (a handful landing together is one), and the duck takes the most asked for, never stacking, so 4
## views with many drops stay readable.
##
## Feel owns one, and adds the flash and the shake (the settings hold: `Feel.flash_enabled`,
## `Feel.shake_enabled`). View only; it allocates nothing as it plays.

const AudioScript := preload("res://core/audio/audio.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")

## The Audio service the sounds play on (null: silent).
var audio: AudioScript = null

## By tier, the frame its sound last played in (-1: never).
var _played: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1, -1])


## Something of `tier` landed or burst open at `at` (world pixels) in drawn frame `frame`: its sound
## plays, unless that tier's already played this frame. The voice used, or -1 (none: played already,
## no Audio, or where nobody of this machine hears, which does not use up the frame).
func land(tier: int, at: Vector2, frame: int) -> int:
	var at_tier: int = LootLooksScript.tier_of(tier)
	if audio == null or _played[at_tier] == frame:
		return -1
	var where: Vector2 = Vector2.INF if at_tier >= LootLooksScript.HEARD_EVERYWHERE_FROM else at
	var voice: int = audio.play(LootLooksScript.SOUNDS[at_tier], where)
	if voice < 0:
		return -1
	_played[at_tier] = frame
	if at_tier >= LootLooksScript.DUCK_FROM:
		audio.duck(LootLooksScript.DUCK_DB, LootLooksScript.DUCK_SECONDS)
	return voice
