class_name ShadeLight
extends Resource
## The low light a room's standing things throw long shades away from (`RoomBase.shade_light`): the
## shades' look, and where the light stands. Rooms of one biome share a file beside them. The light is one of:
##
## - **a sky's** (`way`, `away`): `way`'s sideways part is mirrored with the room, never its other, so what
##   shines from the north does in every mirroring, as the rim does; with `stays` neither is (a moon that stands over
##   all the rooms alike); `away` 0: endlessly far, so every shade falls the same way, else they fan out from it;
## - **a point's**: a `Marker2D` of the group GROUP in the room's scene, where it burns (a bank of candles).
##   It is mirrored across with the room, never up and down: it stays in the north. With one or more (at most MOST), `way` and `away` are not used, and each
##   thing throws a shade away from each, the nearer light's the darker.
## - **its flames'** (`flames`): each light in the room that burns over a foot (`LightSpot.FOOT`: a prop's lit look, a
##   fire of its scene), as strong as it burns now and no farther than it shines, so shades turn as candles go out and
##   are lit. `way`, `away` and the markers are not used; at most MOST places burn.
##
## What throws one says so itself (`PropStateLook.casts`, or a sprite of the scene in the group
## `CastShade.GROUP`). Feel keeps them (gameplay/feel/lit_shades.gd). View only: nothing in the game reads it.

## The group of the markers where a room's point lights burn.
const GROUP: StringName = &"shade_light"
## The most point lights a room has.
const MOST: int = 16
## How far off a sky's light stands when it is endlessly far (px).
const ENDLESS: float = 100000.0

## The shades' colour; its alpha is how dark they are at a thing's foot.
@export var colour: Color = Color8(6, 10, 30, 130)
## How long a shade is for each pixel its thing is high.
@export_range(0.1, 16.0, 0.05) var long: float = 1.6
## The share of its darkness gone at its far end (0: as dark all along; 1: none left there).
@export_range(0.0, 1.0, 0.01) var fade: float = 0.0
## How wide the sides of a ground box's shade blur, for each pixel along it (0: crisp all along). A shade of
## a thing's own shape is always crisp.
@export_range(0.0, 0.5, 0.005) var soft: float = 0.0
## The way a sky's shades fall in the room as its scene has it.
@export var way: Vector2 = Vector2(0.0, 1.0)
## How far off a sky's light stands from the room's middle (px; 0: endlessly far).
@export_range(0.0, 8000.0, 10.0) var away: float = 0.0
## Whether a sky's light stays where it is however a room is mirrored: one sky over rooms whose baked light and
## pictures are never flipped.
@export var stays: bool = false
## Whether the room's flames are its lights (above).
@export var flames: bool = false
## Whether a wizard's or foe's shade is as dark as a thing's, all along it (a clear moon); else a little paler, and
## paler toward its end.
@export var bodies_alike: bool = false
## Whether on the web, too, each wizard and foe is told apart by a number its sprites carry, so shades lie right on
## bodies that stand in one another. It costs a draw call wherever a foe is drawn between two things; without it each
## sprite looks for the body it stands on, a few pixels off in such a crowd. (The desktop always tells them apart.)
@export var numbers_on_web: bool = true


## Where a sky's light stands for a thing at `foot` in the room `box`, mirrored `across` or not.
func sky_at(foot: Vector2, box: Rect2, across: bool = false) -> Vector2:
	var back: Vector2 = -(way * Vector2(-1.0, 1.0) if across and not stays else way).normalized()
	return foot + back * ENDLESS if away <= 0.0 else box.get_center() + back * away


## What is wrong with it, one line each after `owner` (empty when it is fine).
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	if not (long > 0.0 and long <= 16.0):
		found.append("%s's shade_light: long is %s; above 0, at most 16." % [owner, long])
	if not (fade >= 0.0 and fade <= 1.0) or not (soft >= 0.0 and soft <= 0.5):
		found.append("%s's shade_light: fade is 0 to 1 and soft 0 to 0.5 (%s, %s)." % [owner, fade, soft])
	if not way.is_finite() or way.is_zero_approx():
		found.append("%s's shade_light: way is %s; a direction." % [owner, way])
	if not (away >= 0.0):
		found.append("%s's shade_light: away is %s; 0 (endlessly far) or more." % [owner, away])
	return found
