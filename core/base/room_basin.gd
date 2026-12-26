@tool
class_name RoomBasin
extends Resource
## What a fountain's pool lies in (`RoomBase.basin`): a place's own basin, as two pictures round the pool's middle,
## drawn by gameplay/feel/fountain_pool.gd in place of its cut stone. The healing liquid in it (its colour, rings,
## glow, and when it sinks) is every fountain's; a basin says only how deep it is and how far the liquid falls to dry.
## Rooms of one biome may share a file. Drawn only: nothing in the game reads it.
##
## Both are 2x art, as big as each other, their middle the pool's middle. A frame is at most 22 world units bigger than
## the pool on every side (`fountain_pool.gd`, SIDE): what lies further out is not drawn. A room is laid mirrored and its
## light stays in the upper left, so a basin that has a side (a way out for its water) is drawn once for each mirroring (`turns`).

## How many frames `turns` has: one for each way a room is laid (`PieceShape.MIRROR_X`, `MIRROR_Y`), side by side.
const TURNS: int = 4
## How far out from the pool `bed`'s blue tells (world units; tools/shore_pool_art.py's `POOL_REACH`).
const REACH: float = 24.0

## The basin with no liquid in it: its rim and its bared hollow, see-through where the floor shows.
@export var art: Texture2D = null
## Where the liquid stands, not a picture to look at: red, how deep the hollow is (0: never under the liquid, 1: `deep`);
## green, how much the liquid covers what is under it when it is over it; blue, how far from the pool a pixel is
## (0 to 1 over `REACH`; its way out is not the pool), for the glow round it; alpha,
## where it foams as it spills out (1: nowhere, lower: the more).
@export var bed: Texture2D = null
## Its deepest place, below the brim (world units; the liquid's edge draws in about as far as it sinks).
@export_range(4.0, 64.0, 0.5) var deep: float = 30.0
## How far the liquid has sunk once it is dry (world units): less than `deep`, so a puddle is left.
@export_range(1.0, 64.0, 0.5) var sinks: float = 20.0
## Whether `art` and `bed` hold a frame for each mirroring, side by side: as laid, across, down, both.
@export var turns: bool = false


## The size of one frame (world units).
func size() -> Vector2:
	return Vector2(art.get_size()) * 0.5 / Vector2(float(TURNS) if turns else 1.0, 1.0)


## What is wrong with it, one line each (empty when it is fine).
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	if art == null or bed == null:
		found.append("%s's basin has no picture or no bed" % owner)
	elif art.get_size() != bed.get_size():
		found.append("%s's basin: its bed is not as big as its picture" % owner)
	elif turns and int(art.get_size().x) % TURNS != 0:
		found.append("%s's basin: its picture is not %d frames side by side" % [owner, TURNS])
	if not (sinks > 0.0 and sinks < deep):
		found.append("%s's basin: it sinks to its floor or past it, so no puddle is left" % owner)
	return found
