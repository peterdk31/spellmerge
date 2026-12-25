class_name DarkHallsSetting
extends RefCounted
## The "Brighter dark halls" setting (docs/milestones/wizards-castle.md, "Your light"): whether a hall that
## starts black (`RoomBase.dark_hall`) is drawn black, or dim, so that the whole of it shows faintly. A
## choice of each machine's own, for a screen in a bright room or eyes that want it: only the picture
## changes, and nothing in the simulation reads it or the dark. Its numbers live in core, so the pause
## menu that sets it (hud) and feel that uses it (gameplay) read the same ones and neither reads the
## other.

## Black unless asked.
const DEFAULT_DIM: bool = false
## The least light a dark hall is drawn with where nothing lights it, while it is dim.
const DIM_AMBIENT: float = 0.2


## The light where nothing lights `room`, the setting eased `share` of the way to dim (0 black, 1 dim).
static func ambient_of(room: RoomBase, share: float) -> float:
	return lerpf(room.ambient, maxf(room.ambient, DIM_AMBIENT), share) if room.dark_hall else room.ambient
