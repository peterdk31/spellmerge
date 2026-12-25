class_name SaveSlotSummary
extends RefCounted
## What one save slot holds, for its card in the save picker (`SaveSlots.summary`): whether it is
## used, and the save's stats (`SaveFile`). The picker words it (hud/menus/save_picker).

var slot: int = SaveSlots.NONE
var used: bool = false
var runs: int = 0
var wins: int = 0
var best_rooms: int = 0
var best_place: String = ""
## The seconds it was played in all.
var playtime: float = 0.0
## When it was last played, in seconds of the Unix time (0: never).
var played_at: int = 0
## True for a save made fully unlocked (`SaveSlots.create_unlocked`): its card says "Unlocked".
var unlocked: bool = false
