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
##   number. At most two statuses are heard, those on the most bodies.
## - **A bed's chime** is heard at most every LENT_EVERY seconds an element, and quieter when it comes
##   again soon: a spray through the tulips is one chime, not twelve.
##
## Each frame: `begin_bodies`, `afflicted` for each body, then `end_bodies` (`crowd_loops.gd`: how they share a loop).
## View only. Nothing is allocated once each element has been heard.

const AudioScript := preload("res://core/audio/audio.gd")
const CardSoundsScript := preload("res://gameplay/feel/card_sounds.gd")
const HeldSoundsScript := preload("res://gameplay/feel/held_sounds.gd")
const CrowdLoopsScript := preload("res://gameplay/feel/crowd_loops.gd")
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
## The Audio service, the held sounds and the cards' sounds (Feel hands its own).
var audio: AudioScript = null
var held: HeldSoundsScript = null:
	set(value):
		held = value
		_loops.held = value
var cards: CardSoundsScript = CardSoundsScript.new()

var _repeats: HitRepeatsScript = HitRepeatsScript.new()
## When each element was last heard in a hit.
var _hit_at: Dictionary[StringName, float] = {}
## When each element's chime was last heard.
var _lent_at: Dictionary[StringName, float] = {}
var _loops: CrowdLoopsScript = CrowdLoopsScript.new(HOLDER)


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
	_loops.begin()


## A body at `place` has the status of the element card `element`.
func afflicted(element: StringName, place: Vector2) -> void:
	_loops.add(cards.sound_of(element, CardSoundsScript.Use.STATUS), place)


## Every body is told: holds the loops of the statuses on the most of them, `delta` real seconds after
## the last frame, `middle` the world point in the picture's middle. Returns how many are heard.
func end_bodies(delta: float, middle: Vector2) -> int:
	return _loops.end(delta, middle)
