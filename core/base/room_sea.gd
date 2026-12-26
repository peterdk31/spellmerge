@tool
class_name RoomSea
extends Resource
## How the sea looks along a room's shore (docs/milestones/third-place.md, "White noon, green cave";
## `RoomBase.sea`): the surf that breathes where the room's water begins (gameplay/feel/surf.gd, worked out from
## the room's own ground shape, so it fits any coast, mirrored or not), the waves its tide sends in
## (gameplay/feel/tides.gd) and the water they leave on the floor (`cover_flat.gdshader`'s clear water).
## Rooms of one biome share one file; a room without one keeps the water every other place has. Drawn only:
## nothing in the game reads it.

## The ground material (content/grounds) that is the sea: the surf runs along its edge.
@export var ground: StringName = &"shallows"
## The water from the shore out: the thin sheet on the sand, the clear shallows, the deep.
@export var thin: Color = Color("#bff5e6")
@export var shallow: Color = Color("#35c4bd")
@export var deep: Color = Color("#157f9e")
## The foam, and the dark line it carries before it that keeps it plain on pale sand.
@export var foam: Color = Color("#ffffff")
@export var rim: Color = Color("#4a3626")
## The sand the sea has just left, and the sky that lies in it.
@export var damp: Color = Color("#a97f4c")
@export var sky: Color = Color("#fff8e6")
## How far up the sand it is damp (px).
@export_range(0.0, 160.0, 1.0) var damp_reach: float = 84.0


## What is wrong with it, one line each (empty when it is fine).
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	if ground == &"":
		found.append("%s's sea names no ground" % owner)
	if not (damp_reach >= 0.0 and damp_reach <= 160.0):
		found.append("%s's sea: its damp_reach is not within 0 to 160 px" % owner)
	return found
