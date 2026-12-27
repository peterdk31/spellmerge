extends RefCounted
## What the ending sounds like: each of its sounds at its moment on the ending's clock (`MOMENTS`), and which music plays
## (`music_now`: none from the hand's shadow on, so his room is still while he feels about; the credits' own as the
## Favourite falls, and none again at the bottom). After the pats nothing sounds at all, till he takes the one he came for.
## The sounds are of no place: they are played over the picture (`Audio.play_over`). View only.

const AudioScript := preload("res://core/audio/audio.gd")
const StageScript := preload("res://gameplay/feel/ending/ending_stage.gd")
const LeapsScript := preload("res://gameplay/feel/ending/ending_leaps.gd")
const RoomScript := preload("res://gameplay/feel/ending/ending_room.gd")
const CREDITS: MusicTrack = preload("res://gameplay/feel/ending/ending_music.tres")

const VIEW_ONLY: bool = true

## The beat, the seconds into it, and the sound.
const MOMENTS: Array[Array] = [
	[EndingBeats.SHADOW, 0.3, &"ending_shadow"],
	[EndingBeats.FEELS, 1.05, &"ending_fingers"],
	[EndingBeats.FEELS, 2.85, &"ending_fingers"],
	[EndingBeats.PATS, 0.5, &"ending_pat"],
	[EndingBeats.PATS, 1.15, &"ending_pat"],
	[EndingBeats.PATS, 1.75, &"ending_pat"],
	[EndingBeats.TAKES, 1.95, &"ending_takes"],
	[EndingBeats.LIFTS, 0.5, &"ending_lifts"],
	[EndingBeats.FACE, StageScript.IT_BLINKS, &"eyes_blink"],
	[EndingBeats.FACE, EndingBeats.HE_SAYS, &"ending_huh"],
	[EndingBeats.DROPS, RoomScript.LETS_GO, &"ending_drops"],
	[EndingBeats.BOTTOM, StageScript.LANDS, &"ending_lands"],
	[EndingBeats.BOTTOM, EndingBeats.OOPS, &"ending_oops"],
]
## One of the party on the stones; one that leaps down the hole (the farewell: nothing of MOMENTS sounds in it).
const CLATTERS: StringName = &"ending_clatters"
const LEAPS: StringName = &"ending_leaps"
## A moment further behind than this (the clock was moved on: a late joiner) is not made up for.
const LATE: float = 0.5

var audio: AudioScript = null

var _heard: float = 0.0


## Every sound it plays (the sound room's list).
static func ids() -> Array[StringName]:
	var found: Array[StringName] = [CLATTERS, LEAPS]
	for moment in MOMENTS:
		if not found.has(moment[2]):
			found.append(moment[2])
	return found


## A new ending, joined at `seconds`.
func open(seconds: float) -> void:
	_heard = seconds


## The sounds from the last frame to this, `coming` staffs falling at its end.
func step(clock: EndingClock, coming: int) -> void:
	var from: float = maxf(_heard, clock.seconds - LATE)
	_heard = clock.seconds
	if audio == null:
		return
	if clock.farewell:
		_step_farewell(coming, from)
		return
	for moment in MOMENTS:
		_play_at(EndingBeats.start_of(int(moment[0])) + float(moment[1]), moment[2], from)
	for i in coming:
		_play_at(EndingBeats.start_of(EndingBeats.BOTTOM) + StageScript.comes_at(i, coming) + StageScript.COMES_FOR, CLATTERS, from)


func _step_farewell(coming: int, from: float) -> void:
	for i in coming:
		_play_at(EndingBeats.start_of(EndingBeats.FAREWELL) + LeapsScript.leaps_at(i, coming), LEAPS, from)
		_play_at(EndingBeats.start_of(EndingBeats.BOTTOM) + StageScript.lands_at(i), CLATTERS, from)


## Cut off: it was skipped, or the run is gone.
func stop() -> void:
	if audio != null:
		audio.stop_over()


## The music of `clock`'s moment (null: none).
static func music_now(clock: EndingClock) -> MusicTrack:
	return CREDITS if clock.beat() == EndingBeats.CREDITS else null


func _play_at(moment: float, id: StringName, from: float) -> void:
	if moment > from and moment <= _heard:
		audio.play_over(id)
