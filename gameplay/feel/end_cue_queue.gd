extends RefCounted
## The carriers' end cues waiting to play (Feel's, `FeelCues._on_carrier_ended`; the owner,
## 2026-12-20, of a storm of thunderbolts: "Can we spread them out over multiple frames instead?"):
## at most `a_frame` play a frame, and the rest wait here, oldest first, each where and as it was
## sent, to play in the next frames; one that has waited more than `wait` frames is dropped, so an
## effect never trails far behind what it is the end of. At most MOST wait; past that a new one is
## dropped. Drawing only: the simulation never reads it. Allocates nothing once made.

## The most cues waiting at once.
const MOST: int = 64

## How many end cues play a frame, and the frames a waiting one may wait before it is dropped.
var a_frame: int = 16
var wait: int = 4
## Cues played in the frame `played_frame`.
var played: int = 0
var played_frame: int = -1
## The waiting cues, a ring from `first`, `count` of them: each one's cue, caster, place, way, size,
## tint, look, spell tag, its caster's body, place and anchor as sent, and the frame it was sent in.
var count: int = 0
var first: int = 0
var cue: Array[StringName] = []
var caster: PackedInt32Array = PackedInt32Array()
var at: PackedVector2Array = PackedVector2Array()
var way: PackedVector2Array = PackedVector2Array()
var size: PackedFloat32Array = PackedFloat32Array()
var tint: PackedColorArray = PackedColorArray()
var look: PackedInt64Array = PackedInt64Array()
var tag: PackedInt64Array = PackedInt64Array()
var body: PackedInt32Array = PackedInt32Array()
var place: PackedVector2Array = PackedVector2Array()
var anchor: PackedVector2Array = PackedVector2Array()
var frame: PackedInt64Array = PackedInt64Array()
## Cues dropped, waited too long or past MOST, and cues played in all (tests).
var dropped: int = 0
var played_total: int = 0


func _init() -> void:
	cue.resize(MOST)
	caster.resize(MOST)
	at.resize(MOST)
	way.resize(MOST)
	size.resize(MOST)
	tint.resize(MOST)
	look.resize(MOST)
	tag.resize(MOST)
	body.resize(MOST)
	place.resize(MOST)
	anchor.resize(MOST)
	frame.resize(MOST)


## Whether one more end cue may play in frame `now`, counting it if so.
func take(now: int) -> bool:
	if played_frame != now:
		played_frame = now
		played = 0
	if played >= a_frame:
		return false
	played += 1
	played_total += 1
	return true


## A cue sent in frame `now` waits (false: dropped, the queue full).
func push(id: StringName, from: int, where: Vector2, along: Vector2, big: float, colour: Color, packed: int, spell: int, of_body: int, body_place: Vector2, body_anchor: Vector2, now: int) -> bool:
	if count >= MOST:
		dropped += 1
		return false
	var n: int = (first + count) % MOST
	cue[n] = id
	caster[n] = from
	at[n] = where
	way[n] = along
	size[n] = big
	tint[n] = colour
	look[n] = packed
	tag[n] = spell
	body[n] = of_body
	place[n] = body_place
	anchor[n] = body_anchor
	frame[n] = now
	count += 1
	return true


## The oldest waiting cue is gone (played or dropped).
func pop() -> void:
	if count == 0:
		return
	cue[first] = &""
	first = (first + 1) % MOST
	count -= 1


## The cues that have waited more than `wait` frames by frame `now` are dropped.
func expire(now: int) -> void:
	while count > 0 and now - frame[first] > wait:
		pop()
		dropped += 1


## Every waiting cue gone (a new run, a test).
func clear() -> void:
	while count > 0:
		pop()
