extends RefCounted
## The small sounds of what lives and moves in a room (docs/milestones/wizards-castle.md, CS10): a step behind the wall,
## a pot's lid, a cat. Whoever makes one asks here (`say`), and there are never many: one starts only GAP seconds after the last, and none within QUIET
## seconds of a sound of the world's own (a cast, a hit, a warning), which it would lie over. They play on the voices
## of the room's accents (`Audio.play_accent`), never one that still rings (the storm's thunder, a clock far off), so they cut nothing short, and the "Ambience volume" setting is theirs.
##
## **What only loops says so in its scene:** an `AnimationPlayer` in a thing of a layout's `Decor` with the metadata SOUNDS (a
## sound id: the seconds of its animation it is heard at) is heard as its animation passes each. It is found as its layout
## is laid and let go with it.
##
## View only: nothing in the game reads it.

const EventsScript := preload("res://core/events/events.gd")
const AudioScript := preload("res://core/audio/audio.gd")

const VIEW_ONLY: bool = true

## The metadata of an animation that sounds.
const SOUNDS: StringName = &"room_sounds"
## Seconds between two of them, and after a sound of the world's.
const GAP: float = 0.3
const QUIET: float = 0.25
## Their level (dB), and how much lower it is while a fight goes on.
const LEVEL: float = -8.0
const FIGHT_LOWER: float = -8.0
## How far each strays from its pitch.
const STRAYS: float = 0.04
## How far outside the picture an animation is still heard (px).
const NEAR: float = 60.0


## One animation that sounds.
class Sounding extends RefCounted:
	var place: Node2D = null
	var plays: AnimationPlayer = null
	var ids: Array[StringName] = []
	## When, beside `ids`.
	var times: PackedFloat64Array = PackedFloat64Array()
	## Where in its animation it was a frame ago (below 0: not seen).
	var was: float = -1.0


var audio: AudioScript = null
## Whether the room is in a fight, and whether none is heard at all (the run's ending). Its caller's.
var fighting: bool = false
var hushed: bool = false
## How many were heard, and the last one (for tests).
var said: int = 0
var last: StringName = &""

var _soundings: Array[Sounding] = []
var _since: float = INF
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


## Hear the layouts laid on `events`.
func bind(events: EventsScript) -> void:
	if events != null and not ViewLater.hears(events.room_built, _on_room_built):
		ViewLater.hear(events.room_built, _on_room_built)
		ViewLater.hear(events.piece_laid, _on_room_built)


func _on_room_built(_room_id: StringName, _number: int, layout_root: Node) -> void:
	lay(layout_root)


## Takes in what sounds in `layout`; how many were found.
func lay(layout: Node) -> int:
	var decor: Node = layout.get_node_or_null(^"Decor") if layout != null else null
	if decor == null:
		return 0
	var found: int = 0
	for thing: Node in decor.get_children():
		for child: Node in thing.get_children():
			var plays := child as AnimationPlayer
			if thing is Node2D and plays != null and plays.has_meta(SOUNDS) and not _has(plays):
				_take(thing as Node2D, plays)
				found += 1
	return found


## Room sound `id` at the world's `at`, if there is room for it now; whether it was heard.
func say(id: StringName, at: Vector2) -> bool:
	if hushed or audio == null or _since < GAP or audio.voices.since_start() < QUIET or not audio.ambience.has_free_voice():
		return false
	if audio.play_accent(id, at, LEVEL + (FIGHT_LOWER if fighting else 0.0), 1.0 + _dice.randf_range(-STRAYS, STRAYS)) < 0:
		return false
	_since = 0.0
	said += 1
	last = id
	return true


## A frame `delta` long, `picture` the world shown.
func step(delta: float, picture: Rect2) -> void:
	_since += delta
	for i in range(_soundings.size() - 1, -1, -1):
		var one: Sounding = _soundings[i]
		if not is_instance_valid(one.plays) or not is_instance_valid(one.place):
			_soundings.remove_at(i)
		elif not one.plays.is_inside_tree() or not one.plays.is_playing() or not picture.grow(NEAR).has_point(one.place.global_position):
			one.was = -1.0
		else:
			_hear(one)


## Every sound whose second `one`'s animation has passed since the last frame.
func _hear(one: Sounding) -> void:
	var now: float = one.plays.current_animation_position
	if one.was >= 0.0:
		for k in one.times.size():
			if _passed(one.was, now, one.times[k]):
				say(one.ids[k], one.place.global_position)
	one.was = now


## Whether an animation that went from `was` to `now` (over its end when that is less) passed `at`.
static func _passed(was: float, now: float, at: float) -> bool:
	return (was < at and at <= now) if now >= was else (at > was or at <= now)


func _take(thing: Node2D, plays: AnimationPlayer) -> void:
	var one := Sounding.new()
	one.place = thing
	one.plays = plays
	var sounds: Dictionary = plays.get_meta(SOUNDS)
	for id: Variant in sounds:
		for at: float in PackedFloat64Array(sounds[id]):
			one.ids.append(StringName(id))
			one.times.append(at)
	_soundings.append(one)


func _has(plays: AnimationPlayer) -> bool:
	for one in _soundings:
		if one.plays == plays:
			return true
	return false
