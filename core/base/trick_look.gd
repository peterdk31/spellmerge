class_name TrickLook
extends RefCounted
## What a trick is made of as Flow plays it and the view draws it (the Magician,
## docs/milestones/magician.md, "Three hats"; `trick_shown`): its phases, where his stage and the hats
## stand in its room and the codes of the hats' moves. Shared words of the bus, so the view draws a
## trick without knowing the rules that play it (Flow's `TrickRooms`, `HatsTrick`).
##
## **All of it stands in one zone in the middle of its room** (a template is laid mirrored both ways): the
## same rectangle whichever way the room lies, the stage always at its top, facing down the picture.

## The template's zone: this big, on the room's middle.
const ZONE: StringName = &"trick"
const ZONE_SIZE: Vector2 = Vector2(208.0, 208.0)
## His stage in the zone, from the zone's middle: solid, posts, curtain and boards.
const STAGE: Rect2 = Rect2(-104.0, -104.0, 208.0, 118.0)
## The hats' places from the zone's middle, left to right (their feet), and how near one's feet
## must come to a place to be at it (the star on the floor that starts him lies at the middle one).
const PLACES: Array[Vector2] = [Vector2(-56.0, 62.0), Vector2(0.0, 62.0), Vector2(56.0, 62.0)]
const HATS: int = 3
const MIDDLE: int = 1
const REACH: float = 24.0

## The phases, in order: waiting for somebody on the star; the drum roll; the star put under its hat;
## the shuffle; the pick; the hats lifted (then the next round's HIDE, or the end); the hats gone back
## to him; over, what it gives lying there. The view plays the last two as one, its bow after the end.
enum Phase { WAITING, ROLL, HIDE, SHUFFLE, PICK, REVEAL, FINALE, OVER }

## A move of the shuffle: two places' hats change places (their pair, `PAIRS`), or all three go one
## place on (to the right) or back.
const PAIRS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(0, 2)]
const RING_ON: int = 3
const RING_BACK: int = 4
## No pick, no place.
const NONE: int = -1


## Where the hat at `place` stands after `move`.
static func moved(place: int, move: int) -> int:
	if move == RING_ON:
		return (place + 1) % HATS
	if move == RING_BACK:
		return (place + HATS - 1) % HATS
	var pair: Vector2i = PAIRS[move]
	if place == pair.x:
		return pair.y
	return pair.x if place == pair.y else place


## Where the hat that began at `place` stands after the first `count` of `moves`.
static func place_after(place: int, moves: PackedByteArray, count: int) -> int:
	for at in mini(count, moves.size()):
		place = moved(place, moves[at])
	return place


## The place whose hat (or star) feet at `at` are at, `middle` the zone's middle (NONE: none).
static func place_at(at: Vector2, middle: Vector2) -> int:
	for place in HATS:
		if at.distance_to(middle + PLACES[place]) <= REACH:
			return place
	return NONE
