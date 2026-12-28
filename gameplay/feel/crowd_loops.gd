extends RefCounted
## Loops that many things share: each sound is held once for all the things that make it, never once a thing, so
## a crowd is never a wall of the same sound. The statuses on bodies (`element_sounds.gd`: a burning crowd is one
## fire) and the fences (`fence_sounds.gd`) each have one.
##
## Each frame: `begin`, `add` for each thing, then `end`, which holds each loop for RENEW seconds; the next
## frame's takes it over, so it fades (Audio's fade) once nothing makes it. A loop is heard from among the things
## near the picture's middle and grows a little with their number (`volume_of`). At most MOST_LOOPS are heard, those
## most things make. View only. Nothing is allocated once each sound has been heard.

const HeldSoundsScript := preload("res://gameplay/feel/held_sounds.gd")

## How long one frame's hold lasts (seconds): a few frames, so a hitch does not cut the loop.
const RENEW: float = 0.3
## The most loops heard at once, and the most things counted in a frame.
const MOST_LOOPS: int = 2
const MOST_THINGS: int = 16
## A loop is heard from the middle of the things within this many pixels of the one nearest the
## picture's middle, and moves there by this share of the way a second.
const GATHER: float = 480.0
const FOLLOW: float = 6.0
## How far under its own level one thing's loop plays (decibels), how much each doubling of the
## things adds, and the most they add.
const ONE_VOLUME: float = -8.0
const CROWD_STEP: float = 1.5
const CROWD_MOST: float = 4.5
## How much more a loop already heard counts for when there are more than MOST_LOOPS (things), so two
## as common do not take turns.
const KEEP: float = 1.5

## The held sounds, and whom the loops are held for there (nobody's actor id: a caster's own beam of the same sound
## keeps its loop).
var held: HeldSoundsScript = null
var holder: int = 0

## The sounds met, a row each: how many things make it this frame, whether it is heard, and where from.
var _sounds: Array[StringName] = []
var _things: PackedInt32Array = PackedInt32Array()
var _on: PackedByteArray = PackedByteArray()
var _from: PackedVector2Array = PackedVector2Array()
var _picked: PackedByteArray = PackedByteArray()
## This frame's things: the row of each one's sound, and where it is.
var _count: int = 0
var _row: PackedInt32Array = PackedInt32Array()
var _place: PackedVector2Array = PackedVector2Array()


func _init(for_whom: int) -> void:
	holder = for_whom
	_row.resize(MOST_THINGS)
	_place.resize(MOST_THINGS)


## A new frame: nothing makes a sound yet.
func begin() -> void:
	_count = 0
	_things.fill(0)


## Whether this frame has as many things as are counted.
func full() -> bool:
	return _count >= MOST_THINGS


## A thing at `place` makes `sound` (&"": none). One nobody hears, or past MOST_THINGS, is left out.
func add(sound: StringName, place: Vector2) -> void:
	if sound == &"" or full() or held == null or held.audio == null or not held.audio.ears.hears(place):
		return
	var row: int = _sounds.find(sound)
	if row < 0:
		row = _sounds.size()
		_sounds.append(sound)
		_things.append(0)
		_on.append(0)
		_picked.append(0)
		_from.append(Vector2.ZERO)
	_things[row] += 1
	_row[_count] = row
	_place[_count] = place
	_count += 1


## Everything is told: holds the loops most things make, `delta` real seconds after the last frame, `middle` the
## world point in the picture's middle. Returns how many are heard.
func end(delta: float, middle: Vector2) -> int:
	_picked.fill(0)
	var heard: int = 0
	while held != null and heard < MOST_LOOPS:
		var best: int = _most_common()
		if best < 0:
			break
		_picked[best] = 1
		heard += 1
		var to: Vector2 = _middle_of(best, middle)
		_from[best] = _from[best].lerp(to, minf(FOLLOW * delta, 1.0)) if _on[best] == 1 else to
		held.hold(_sounds[best], HeldSoundsScript.Until.SECONDS, holder, 0, null, _from[best], RENEW, volume_of(_things[best]))
	for row in _sounds.size():
		_on[row] = _picked[row]
	return heard


## How loud the loop of `things` things plays (decibels on top of its own level).
static func volume_of(things: int) -> float:
	return ONE_VOLUME + minf(CROWD_STEP * log(maxf(float(things), 1.0)) / log(2.0), CROWD_MOST)


## The sound not picked yet that most things make (-1: none left).
func _most_common() -> int:
	var best: int = -1
	var most: float = 0.0
	for row in _sounds.size():
		if _picked[row] == 1 or _things[row] == 0:
			continue
		var weight: float = float(_things[row]) + (KEEP if _on[row] == 1 else 0.0)
		if weight > most:
			most = weight
			best = row
	return best


## Where the loop of row `row` is heard from: the middle of its things round the one nearest `middle`.
func _middle_of(row: int, middle: Vector2) -> Vector2:
	var near: Vector2 = Vector2.INF
	for i in _count:
		if _row[i] == row and (not near.is_finite() or _place[i].distance_squared_to(middle) < near.distance_squared_to(middle)):
			near = _place[i]
	var sum: Vector2 = Vector2.ZERO
	var things: int = 0
	for i in _count:
		if _row[i] == row and _place[i].distance_squared_to(near) <= GATHER * GATHER:
			sum += _place[i]
			things += 1
	return sum / float(things)
