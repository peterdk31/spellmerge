class_name RoomWeather
extends Resource
## A storm over a room under the open sky (`RoomBase.weather`; the castle's roof: docs/milestones/
## boss-lightning-rod.md): its rain, the wet slates it falls on, the puddles it keeps full, and the clouds past its
## walls. Drawn only, by gameplay/feel/storm_weather.gd: nobody is wet by it, and no puddle here is a pool of water.
##
## Rooms of one biome may share a file beside them.

## The most puddles a room has.
const PUDDLES_MOST: int = 8
## The most skylights a room has.
const SKYLIGHTS_MOST: int = 4
## Two far lightnings are never nearer each other (s).
const FAR_LEAST: float = 2.0

## Drops on their way at once, over the whole room and a little round it.
@export_range(0, 2000) var drops: int = 700
## The floor's box inside the walls, and the walls' own outer edge (room px): past that is the sky.
@export var floor_box: Rect2 = Rect2()
@export var walls_box: Rect2 = Rect2()
## A slate's size (px; zero: the floor is left as it is drawn), its rows counted from the room's corner.
@export var slate: Vector2 = Vector2.ZERO
## The puddles: each its middle (x, y) and half its size (z, w), room px.
@export var puddles: Array[Vector4] = []
## Windows let into the slates, a warm room under each: its middle (x, y) and half its size (z, w), room px. Flat: one
## walks over them.
@export var skylights: Array[Vector4] = []
## Seconds between two far lightnings that light the clouds from inside (the least, the most; zero: none).
@export var far_every: Vector2 = Vector2(6.0, 15.0)


## Everything wrong with it (for the content's tests).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if not floor_box.has_area() or not walls_box.encloses(floor_box):
		found.append("weather: its floor_box lies inside its walls_box")
	if puddles.size() > PUDDLES_MOST:
		found.append("weather: %d puddles, at most %d" % [puddles.size(), PUDDLES_MOST])
	for puddle: Vector4 in puddles:
		if puddle.z <= 0.0 or puddle.w <= 0.0 or not floor_box.has_point(Vector2(puddle.x, puddle.y)):
			found.append("weather: the puddle %s lies on the floor and has a size" % puddle)
	if skylights.size() > SKYLIGHTS_MOST:
		found.append("weather: %d skylights, at most %d" % [skylights.size(), SKYLIGHTS_MOST])
	for light: Vector4 in skylights:
		if light.z <= 0.0 or light.w <= 0.0 or not floor_box.encloses(Rect2(light.x - light.z, light.y - light.w, light.z * 2.0, light.w * 2.0)):
			found.append("weather: the skylight %s lies whole on the floor and has a size" % light)
	if slate != Vector2.ZERO and (slate.x <= 0.0 or slate.y <= 0.0):
		found.append("weather: a slate of %s; both over 0, or none" % slate)
	if far_every != Vector2.ZERO and (far_every.x < FAR_LEAST or far_every.y < far_every.x):
		found.append("weather: far_every is %s; the least (%.0f s or more), then the most, or zero" % [far_every, FAR_LEAST])
	return found
