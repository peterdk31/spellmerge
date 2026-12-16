extends RefCounted
## The hub's rune chimes (hub awakening HA7, docs/milestones/hub-awakening.md, "Sound": `rune_flare`):
## a small chime as an awakening ring crosses a place's runes, each on its own note. Asked for by
## `hub_sound.gd` (`want`), heard here, drawn only: nothing in the game reads it.
##
## **Never a pile:** at most VOICES chimes ring at once (each holds its voice for its sound's length at
## its pitch, RING_SECONDS / pitch), and two start at least GAP apart, so ring 3's sweep across the
## island is a cascade and a burst of wants waits its turn. A want waits at most WAIT_MOST seconds
## (later than that it would no longer be the ring crossing), and at most WAITING_MOST wait (one more
## is dropped). Audio plays `rune_flare` on as many voices (`Audio.MORE_VOICES`). Nothing is allocated
## a frame: the waiting list and the voices are made once.

## The chime's sound id.
const SOUND: StringName = &"rune_flare"
## The most chimes ringing at once.
const VOICES: int = 4
## Seconds the chime's sound lasts at pitch 1 (its baked file, the reverb's tail included: Audio holds
## a voice as long).
const RING_SECONDS: float = 1.2
## The least seconds between two chimes' starts (a storm of wants is a cascade, never a pile).
const GAP: float = 1.0 / 30.0
## The most wants waiting, and how long one may wait (s) before it is let go: as long as a voice holds
## (RING_SECONDS), so a want asked while four ring has a voice free in time (each of them started before
## it was asked). Ring 3 crosses the island's six places in a fifth of a second since its sixth Faster
## (meta progression MP8), and a wait of a second let the sixth go unheard.
const WAITING_MOST: int = 8
const WAIT_MOST: float = RING_SECONDS
## Decibels on top of the sound's own.
const VOLUME: float = 0.0

## How a sound is played (`func(id: StringName, at: Vector2, volume: float, pitch: float) -> int`,
## Feel's `_play`; unset: nothing is heard, the voices are still counted, for tests).
var play: Callable = Callable()
## Chimes started and wants let go unheard (for tests).
var started: int = 0
var dropped: int = 0

var _clock: float = 0.0
var _last_start: float = -INF
## Each voice's clock until it is done.
var _until: PackedFloat64Array = PackedFloat64Array()
## The waiting wants, oldest first: where, at what pitch, and when asked.
var _at: PackedVector2Array = PackedVector2Array()
var _pitch: PackedFloat32Array = PackedFloat32Array()
var _asked: PackedFloat64Array = PackedFloat64Array()
var _waiting: int = 0


func _init() -> void:
	_until.resize(VOICES)
	_until.fill(-INF)
	_at.resize(WAITING_MOST)
	_pitch.resize(WAITING_MOST)
	_asked.resize(WAITING_MOST)


## A chime wanted at world point `at`, `pitch` times its own: heard on the next step that has a voice
## and is GAP past the last start.
func want(at: Vector2, pitch: float) -> void:
	if _waiting >= WAITING_MOST:
		dropped += 1
		return
	_at[_waiting] = at
	_pitch[_waiting] = pitch
	_asked[_waiting] = _clock
	_waiting += 1


## `delta` seconds on: the waiting too long let go, then the next chime started if a voice is free and
## the last start is GAP behind.
func step(delta: float) -> void:
	_clock += delta
	var kept: int = 0
	for i in _waiting:
		if _clock - _asked[i] > WAIT_MOST:
			dropped += 1
			continue
		_at[kept] = _at[i]
		_pitch[kept] = _pitch[i]
		_asked[kept] = _asked[i]
		kept += 1
	_waiting = kept
	if _waiting == 0 or _clock - _last_start < GAP - 1e-6:
		return
	var voice: int = _free_voice()
	if voice < 0:
		return
	var pitch: float = maxf(_pitch[0], 0.25)
	_until[voice] = _clock + RING_SECONDS / pitch
	_last_start = _clock
	started += 1
	if play.is_valid():
		play.call(SOUND, _at[0], VOLUME, pitch)
	_waiting -= 1
	for i in _waiting:
		_at[i] = _at[i + 1]
		_pitch[i] = _pitch[i + 1]
		_asked[i] = _asked[i + 1]


## How many chimes ring now.
func ringing() -> int:
	var count: int = 0
	for i in VOICES:
		if _clock < _until[i]:
			count += 1
	return count


## How many wants wait.
func waiting() -> int:
	return _waiting


## Every want let go and every voice free (a landing, the hub left).
func clear() -> void:
	_waiting = 0
	_until.fill(-INF)


func _free_voice() -> int:
	for i in VOICES:
		if _clock >= _until[i]:
			return i
	return -1
