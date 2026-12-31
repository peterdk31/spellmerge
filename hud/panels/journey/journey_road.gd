class_name JourneyRoad
extends RefCounted
## Where everything lies in the journey's picture (docs/milestones/journey-map.md), the same whatever style draws it:
## the road the staffs walk, place after place, and who waits on it. Read from `road.json`, which
## `python3 tools/journey_art` writes from `tools/journey_art/plan.py`, the one place these numbers are made.
## Points are in the picture's own pixels (SIZE); distances run along the whole road from the hub's rune circle.

const DATA: JSON = preload("res://hud/panels/journey/road.json")
const SIZE: Vector2 = Vector2(1280.0, 720.0)
## The hub's own piece of the road, before the first place.
const HUB: int = 0
const NONE: int = -1


## A stretch of the road: a place of the run, or the hub's.
class Place:
	extends RefCounted
	## The biome's id, and the name shown.
	var id: StringName = &""
	var name: String = ""
	## Where it begins and ends on the whole road, and where its mini boss and its boss wait (NONE: nobody drawn).
	var from: float = 0.0
	var to: float = 0.0
	var mini: float = NONE
	var boss: float = NONE
	## Which figure its boss is ("" for none).
	var figure: StringName = &""
	## The middle of its name.
	var label: Vector2 = Vector2.ZERO
	## How far it reaches from its gate: its waking has run over it all at this distance.
	var reach: float = 0.0


static var _shared: JourneyRoad = null

## The hub's stretch, then the places in the order they are walked.
var places: Array[Place] = []
## Where the four staffs stand before a new run's first step.
var hub_spots: PackedVector2Array = PackedVector2Array()

## The road as points, and how far along it each lies.
var _points: PackedVector2Array = PackedVector2Array()
var _along: PackedFloat32Array = PackedFloat32Array()


## The road, read once.
static func shared() -> JourneyRoad:
	if _shared == null:
		_shared = JourneyRoad.new(DATA.data as Dictionary)
	return _shared


func _init(data: Dictionary) -> void:
	for pair: Array in data["hub_spots"]:
		hub_spots.append(_point(pair))
	for row: Dictionary in data["places"]:
		var place := Place.new()
		place.id = StringName(row["id"])
		place.name = String(row["name"])
		place.figure = StringName(row["boss"])
		place.label = _point(row["label"])
		place.reach = float(row["reach"])
		place.from = _along[-1] if not _along.is_empty() else 0.0
		for pair: Array in row["road"]:
			var point: Vector2 = _point(pair)
			_along.append((_along[-1] + point.distance_to(_points[-1])) if not _points.is_empty() else 0.0)
			_points.append(point)
		place.to = _along[-1]
		if place.figure != &"":
			place.mini = lerpf(place.from, place.to, float(row["mini_at"]))
			place.boss = lerpf(place.from, place.to, float(row["boss_at"]))
		places.append(place)


static func _point(pair: Array) -> Vector2:
	return Vector2(float(pair[0]), float(pair[1]))


## The stretch of the place `id` (NONE: no such place in the picture).
func find(id: StringName) -> int:
	for at in range(HUB + 1, places.size()):
		if places[at].id == id:
			return at
	return NONE


func length() -> float:
	return _along[-1]


## The point `along` the whole road.
func at(along: float) -> Vector2:
	var next: int = clampi(_along.bsearch(along), 1, _along.size() - 1)
	var from: float = _along[next - 1]
	var step: float = _along[next] - from
	return _points[next - 1].lerp(_points[next], clampf((along - from) / step, 0.0, 1.0) if step > 0.0 else 0.0)


## Where the staffs come into place `at`, where its waking begins.
func gate(at_place: int) -> Vector2:
	return at(places[at_place].from)
