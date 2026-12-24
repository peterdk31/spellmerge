class_name TrickLook
extends RefCounted
## What a trick is made of as Flow plays it and the view draws it (the Magician,
## docs/milestones/magician.md; `trick_shown`, `scarf_shown`): its phases, where his stage and the hats
## stand in its room and the codes of the hats' moves. Shared words of the bus, so the view draws a
## trick without knowing the rules that play it (Flow's `TrickRooms` and its `TrickPlay`s).
##
## **All of it stands in one zone in the middle of its room** (a template is laid mirrored both ways): the
## same rectangle whichever way the room lies, the stage always at its top, facing down the picture.

## The template's zone: this big, on the room's middle.
const ZONE: StringName = &"trick"
const ZONE_SIZE: Vector2 = Vector2(208.0, 208.0)
## His stage in the zone, from the zone's middle: solid, posts, curtain and boards.
const STAGE: Rect2 = Rect2(-104.0, -104.0, 208.0, 118.0)
## The hats' places from the zone's middle, left to right (their feet; the star on the floor that starts
## him lies at the middle one), and how near one's feet must come to that star to be on it.
const PLACES: Array[Vector2] = [Vector2(-56.0, 62.0), Vector2(0.0, 62.0), Vector2(56.0, 62.0)]
const HATS: int = 3
const MIDDLE: int = 1
const REACH: float = 24.0
## Where one stands to pick a hat, from its place: on the floor before it, wide enough for four side by
## side and so far down that neither the hat nor what is under it covers a head.
const PICK_AREA: Rect2 = Rect2(-28.0, 36.0, 56.0, 40.0)
## How far outside the zone a player still takes part; one farther off is out, and nobody waits for them.
const NEAR: float = 40.0

## The phases, in order: waiting for somebody on the star; the drum roll; the hats' own: the star put under
## its hat, the shuffle, the pick, the hats lifted (then the next round's HIDE, or the end); the scarf's one;
## the card trick's one; his things gone back to him; over, what it gives lying there. The view plays the last two as one, its bow
## after the end.
enum Phase { WAITING, ROLL, HIDE, SHUFFLE, PICK, REVEAL, SCARF, CARD, FINALE, OVER }

## A knot of the scarf (`scarf_shown`): not out yet, tied, or open.
enum Knot { TO_COME, TIED, OPEN }

## What may come of a card given him, as his board has them, row by row, each one in six (`card_given`):
## nothing, another card of the same rarity (twice), one a rarity higher, the card and a copy of it, the card
## a level up.
enum Way { RABBIT, OTHER, OTHER_TOO, RARER, TWICE, LEVEL_UP }
const WAYS: int = 6
## Where the hat of the card trick stands on the boards, and where one stands to give it a card: on the floor
## before it, wide enough for four side by side (both from the zone's middle).
const HAT: Vector2 = Vector2(52.0, -7.0)
const HAT_AREA: Rect2 = Rect2(10.0, 14.0, 84.0, 44.0)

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


## The place whose hat feet at `at` pick, `middle` the zone's middle (NONE: none).
static func pick_at(at: Vector2, middle: Vector2) -> int:
	for place in HATS:
		if PICK_AREA.has_point(at - middle - PLACES[place]):
			return place
	return NONE


## Where one stands in the middle of `place`'s picking area, from the zone's middle.
static func pick_spot(place: int) -> Vector2:
	return PLACES[place] + PICK_AREA.get_center()


## True when feet at `at` are on the star that starts him.
static func on_star(at: Vector2, middle: Vector2) -> bool:
	return at.distance_to(middle + PLACES[MIDDLE]) <= REACH


## True when feet at `at` are before the card trick's hat, near enough to give it a card.
static func at_hat(at: Vector2, middle: Vector2) -> bool:
	return HAT_AREA.has_point(at - middle)


## True when feet at `at` are near enough to take part.
static func is_near(at: Vector2, middle: Vector2) -> bool:
	return Rect2(middle - ZONE_SIZE * 0.5, ZONE_SIZE).grow(NEAR).has_point(at)
