extends RefCounted
## What an element sounds besides its cast (docs/milestones/sound.md, "Elements in play"): its voice
## in a hit (`ElementBase.hit_hint`), played over the carrier's own hit sound, the quiet loop of
## the bodies that have its status (`ElementBase.status_hum`), and its chime as a shot takes it from a
## flower bed (`ElementBase.lent_chime`). Feel decides which hits and which
## bodies; this decides how much of it is heard, so a crowd is never a wall of the same sound:
##
## - **A hit** sounds at most MOST_HIT_VOICES elements, each at most every HIT_EVERY seconds whoever
##   hit, and quieter when it comes again soon (`HitRepeats`). A killing blow's carrier sound gives way
##   to the death's; its element is still heard, so a fire kill is one.
## - **A status** is one loop for every body that has it, never one a body: a burning crowd is one
##   fire. It is heard from among the ones near the picture's middle and grows a little with their
##   number (`crowd_volume`). At most MOST_LOOPS statuses are heard, those on the most bodies.
## - **A bed's chime** is heard at most every LENT_EVERY seconds an element, and quieter when it comes
##   again soon: a spray through the tulips is one chime, not twelve.
##
## Each frame: `begin_bodies`, `afflicted` for each body, then `end_bodies`, which holds each loop for
## RENEW seconds; the next frame's takes it over, so it fades (Audio's fade) once nobody has it.
## View only. Nothing is allocated once each element has been heard.

const AudioScript := preload("res://core/audio/audio.gd")
const CardSoundsScript := preload("res://gameplay/feel/card_sounds.gd")
const HeldSoundsScript := preload("res://gameplay/feel/held_sounds.gd")
const HitRepeatsScript := preload("res://gameplay/feel/hit_repeats.gd")

## How far under its own level an element's voice plays in a hit (decibels).
const HIT_VOLUME: float = -3.0
## The most elements one hit sounds.
const MOST_HIT_VOICES: int = 2
## The least seconds between two hits heard in one element.
const HIT_EVERY: float = 0.1
## The least seconds between two chimes of one element, and how far under their own level they play (decibels).
const LENT_EVERY: float = 0.2
const LENT_VOLUME: float = -4.0

## The caster its loops are held for (`HeldSounds`): nobody's id, so a body's own beam in the same
## element keeps its loop.
const HOLDER: int = -100
## How long one frame's hold lasts (seconds): a few frames, so a hitch does not cut the loop.
const RENEW: float = 0.3
## The most statuses heard at once, and the most bodies counted in a frame (as many as Feel draws
## statuses on, `Feel.STATUS_SLOTS`: one past them shows none, and hums none).
const MOST_LOOPS: int = 2
const MOST_BODIES: int = 16
## A loop is heard from the middle of the bodies within this many pixels of the one nearest the
## picture's middle, and moves there by this share of the way a second.
const GATHER: float = 480.0
const FOLLOW: float = 6.0
## How far under its own level one body's loop plays (decibels), how much each doubling of the
## bodies adds, and the most they add.
const STATUS_VOLUME: float = -8.0
const CROWD_STEP: float = 1.5
const CROWD_MOST: float = 4.5
## How much more a loop already heard counts for when there are more than MOST_LOOPS (bodies), so two
## as common do not take turns.
const KEEP: float = 1.5

## The Audio service, the held sounds and the cards' sounds (Feel hands its own).
var audio: AudioScript = null
var held: HeldSoundsScript = null
var cards: CardSoundsScript = CardSoundsScript.new()

var _repeats: HitRepeatsScript = HitRepeatsScript.new()
## When each element was last heard in a hit.
var _hit_at: Dictionary[StringName, float] = {}
## When each element's chime was last heard.
var _lent_at: Dictionary[StringName, float] = {}
## The elements met, a row each: how many bodies have its status this frame, whether its loop is
## heard, and where from.
var _elements: Array[StringName] = []
var _bodies: PackedInt32Array = PackedInt32Array()
var _on: PackedByteArray = PackedByteArray()
var _from: PackedVector2Array = PackedVector2Array()
var _picked: PackedByteArray = PackedByteArray()
## This frame's bodies: the row of each one's element, and where it is.
var _count: int = 0
var _row: PackedInt32Array = PackedInt32Array()
var _place: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_row.resize(MOST_BODIES)
	_place.resize(MOST_BODIES)


## Sounds a hit in `elements` (element card ids, in order) at `at`, `now` (seconds, any clock), by at
## most `most` sounds. Returns how many it started.
func hit(elements: Array, at: Vector2, now: float, most: int = MOST_HIT_VOICES) -> int:
	if audio == null:
		return 0
	var started: int = 0
	for element: StringName in elements:
		if started >= mini(most, MOST_HIT_VOICES):
			break
		var sound: StringName = cards.sound_of(element, CardSoundsScript.Use.HIT)
		var since: float = now - _hit_at.get(element, -INF)
		# A clock that started again holds nothing back.
		if sound == &"" or (since >= 0.0 and since < HIT_EVERY):
			continue
		if audio.play(sound, at, HIT_VOLUME + _repeats.volume(sound, now)) >= 0:
			_hit_at[element] = now
			started += 1
	return started


## Chimes as a shot takes `element` from the floor at `at`, `now` (seconds, any clock). Returns whether it did.
func lent(element: StringName, at: Vector2, now: float) -> bool:
	if audio == null:
		return false
	var sound: StringName = cards.sound_of(element, CardSoundsScript.Use.LENT)
	var since: float = now - _lent_at.get(element, -INF)
	if sound == &"" or (since >= 0.0 and since < LENT_EVERY):
		return false
	if audio.play(sound, at, LENT_VOLUME + _repeats.volume(sound, now)) < 0:
		return false
	_lent_at[element] = now
	return true


## A new frame: nobody has a status yet.
func begin_bodies() -> void:
	_count = 0
	_bodies.fill(0)


## A body at `place` has the status of the element card `element`. One nobody hears, or past
## MOST_BODIES, is left out.
func afflicted(element: StringName, place: Vector2) -> void:
	if _count >= MOST_BODIES or audio == null or not audio.ears.hears(place):
		return
	var row: int = _elements.find(element)
	if row < 0:
		if cards.sound_of(element, CardSoundsScript.Use.STATUS) == &"":
			return
		row = _elements.size()
		_elements.append(element)
		_bodies.append(0)
		_on.append(0)
		_picked.append(0)
		_from.append(Vector2.ZERO)
	_bodies[row] += 1
	_row[_count] = row
	_place[_count] = place
	_count += 1


## Every body is told: holds the loops of the statuses on the most of them, `delta` real seconds after
## the last frame, `middle` the world point in the picture's middle. Returns how many are heard.
func end_bodies(delta: float, middle: Vector2) -> int:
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
		var sound: StringName = cards.sound_of(_elements[best], CardSoundsScript.Use.STATUS)
		held.hold(sound, HeldSoundsScript.Until.SECONDS, HOLDER, 0, null, _from[best], RENEW, crowd_volume(_bodies[best]))
	for row in _elements.size():
		_on[row] = _picked[row]
	return heard


## How loud the loop of `bodies` bodies plays (decibels on top of its own level).
static func crowd_volume(bodies: int) -> float:
	return STATUS_VOLUME + minf(CROWD_STEP * log(maxf(float(bodies), 1.0)) / log(2.0), CROWD_MOST)


## The element not picked yet whose status the most bodies have (-1: none left).
func _most_common() -> int:
	var best: int = -1
	var most: float = 0.0
	for row in _elements.size():
		if _picked[row] == 1 or _bodies[row] == 0:
			continue
		var weight: float = float(_bodies[row]) + (KEEP if _on[row] == 1 else 0.0)
		if weight > most:
			most = weight
			best = row
	return best


## Where the loop of row `row` is heard from: the middle of its bodies round the one nearest `middle`.
func _middle_of(row: int, middle: Vector2) -> Vector2:
	var near: Vector2 = Vector2.INF
	for i in _count:
		if _row[i] == row and (not near.is_finite() or _place[i].distance_squared_to(middle) < near.distance_squared_to(middle)):
			near = _place[i]
	var sum: Vector2 = Vector2.ZERO
	var bodies: int = 0
	for i in _count:
		if _row[i] == row and _place[i].distance_squared_to(near) <= GATHER * GATHER:
			sum += _place[i]
			bodies += 1
	return sum / float(bodies)
