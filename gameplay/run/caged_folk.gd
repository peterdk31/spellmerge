class_name CagedFolk
extends RefCounted
## One folk in its cage in this run (`Run.cages`; `FolkCages`): the room it stands in, who waits in it, and whether its
## guards still keep it shut. State, and what a saved run keeps of it.

const SAVED: Array[StringName] = [&"room", &"folk", &"guarded"]

## The room, by its world-wide number.
var room: int = -1
var folk: StringName = &""
## While the room's fight is on, no spell opens the cage (a chamber run's; a world run's cage was never guarded).
var guarded: bool = false


static func of(in_room: int, id: StringName, shut: bool) -> CagedFolk:
	var made := CagedFolk.new()
	made.room = in_room
	made.folk = id
	made.guarded = shut
	return made


## What is wrong with what a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	return "a cage in no room, or of nobody" if room < 0 or folk == &"" else ""
