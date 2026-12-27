class_name EndingClock
extends RefCounted
## The seconds into the run's ending as a picture of it is drawn (Feel's show and the HUD's words each hold one): it runs
## on the drawn frame's own time, so everything moves evenly, and keeps to what the game says (`ending_opened`,
## `ending_beat_told`): it never enters a beat not told yet (but waits at its door), and one behind the game hurries
## after it. Told by the events alone; nothing in the game reads it.

const EventsScript := preload("res://core/events/events.gd")
const TickScript := preload("res://core/sim/tick.gd")

const VIEW_ONLY: bool = true

## How much faster it runs for each second it is behind, and at most.
const HURRIES: float = 1.5
const HURRIES_MOST: float = 3.0
## Behind by more than this, or opened in the middle (a snapshot, a late joiner), it starts where the game is.
const FAR: float = 1.5

## The ending is on (from its opening to its close).
var open: bool = false
## Seconds since it opened.
var seconds: float = 0.0
## Whom he takes (-1: nobody), and where the last boss fell.
var seat: int = -1
var fell_at: Vector2 = Vector2.ZERO
## The farewell: nobody is taken, the party goes by itself (`EndingBeats.FAREWELL`).
var farewell: bool = false
## Counts its openings, so what draws it knows a new one from the one it draws.
var openings: int = 0
var _beat: int = 0


func bind(events: EventsScript) -> void:
	if events == null:
		return
	ViewLater.hear(events.ending_opened, _on_opened)
	ViewLater.hear(events.ending_beat_told, _on_beat)
	ViewLater.hear(events.ending_closed, _on_closed)


## A drawn frame, `delta` seconds on (0 while the picture stands).
func step(delta: float) -> void:
	if not open or delta <= 0.0:
		return
	var behind: float = maxf(EndingBeats.start_of(_beat) - seconds, 0.0)
	seconds = minf(seconds + delta * minf(1.0 + behind * HURRIES, HURRIES_MOST), EndingBeats.start_of(_beat + 1) - 0.0001)


func beat() -> int:
	return EndingBeats.beat_at(seconds)


## How far into beat `at` it is: 0 before it, 1 after it.
func share(at: int) -> float:
	return EndingBeats.share_of(at, seconds)


## Seconds since beat `at` began (below 0 before it).
func since(at: int) -> float:
	return seconds - EndingBeats.start_of(at)


## 0 to 1, eased both ways, as the seconds into beat `at` go from `from` to `to`.
func eased(at: int, from: float, to: float) -> float:
	return smoothstep(from, to, since(at))


## Seconds since the game stood for it: from the hand's shadow, or the farewell's start.
func since_stood() -> float:
	return since(maxi(EndingBeats.first_of(farewell), EndingBeats.SHADOW))


func _on_opened(taken: int, where: Vector2, ticks: int, _fresh: bool, goes: bool) -> void:
	seat = taken
	fell_at = where
	farewell = goes
	var told: float = float(ticks) / float(TickScript.rate)
	if not open:
		open = true
		openings += 1
		seconds = told
	_beat = EndingBeats.beat_at(told)
	if absf(told - seconds) > FAR:
		seconds = told


func _on_beat(now: int) -> void:
	_beat = now
	if EndingBeats.start_of(now) - seconds > FAR:
		seconds = EndingBeats.start_of(now)


func _on_closed() -> void:
	open = false
