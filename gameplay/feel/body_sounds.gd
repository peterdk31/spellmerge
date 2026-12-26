extends RefCounted
## What the bodies in play sound of their own (boss plan OB15), read from their state every POLL
## seconds and drawn only: each body's phase (a phase seen to start plays its look's `cue` from the
## body, one first seen in a phase plays none: a snapshot, a late join; its look's `sound`, the
## latest look up to it, is held while it lasts, the last phase's let go), the adds that circle it
## (`EnemyAdds.circle_sound`, held while they do) and the music: the first
## living body in actor order whose data has `music`, at its phase's intensity (1, then each phase's
## `intensity` or one more), else the room's (`room_music`, set by Feel as a room is entered). Feel
## owns one and steps it once a frame; it plays a cue through Feel (`play_cue`), holds a phase's
## sound through Feel's held sounds and asks Audio for the music (`Audio.play_track`).

const ActorsScript := preload("res://core/actors/actors.gd")
const HeldSoundsScript := preload("res://gameplay/feel/held_sounds.gd")
const AudioScript := preload("res://core/audio/audio.gd")

## How often the bodies are looked at (s).
const POLL: float = 0.1

## Feel's held sounds and the Audio service the music is played on, and how a cue is played
## (`Feel.play_cue`'s arguments: the cue's id, the actor, where, and the body it follows).
var held: HeldSoundsScript = null
var audio: AudioScript = null
var play_cue: Callable = Callable()
## The room in play's music (`RoomBase.music`; in a biome the room the music follows, Feel's room
## hearing: connected biomes CB12; null: none).
var room_music: MusicTrack = null
## Whether a body at a world point is heard (`func(at: Vector2) -> bool`, Feel's room hearing): a
## boss's music is played only from a place this machine hears. Unset: every body is.
var heard: Callable = Callable()
## The room music's intensity (1; in a biome 2 while the room followed is a sealed fight).
var room_intensity: int = 1
## Whether the room's music is held (`hold_room_music`: a track `held_in_dark` while its room is dark,
## told by Feel's `HubDark`, hub awakening HA7). Read only.
var room_music_held: bool = false
## A scene has the music (`stage_music`, the run's ending): its track (null: silence) in place of the room's and the bodies'.
var _staged: bool = false
var _staged_music: MusicTrack = null

## A sound is being tried (`try_music`, the developer menu's Sounds): its track and intensity over all of the above.
var _tried: bool = false
var _tried_music: MusicTrack = null
var _tried_intensity: int = 1

var _wait: float = 0.0
## The phase each actor id's body was last seen in (`Phases.current`), and that body (its instance
## id).
var _seen: PackedInt32Array = PackedInt32Array()
var _body: PackedInt64Array = PackedInt64Array()
var _open: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_seen.resize(ActorsScript.ACTORS)
	_seen.fill(-1)
	_body.resize(ActorsScript.ACTORS)
	_open.resize(ActorsScript.ACTORS)


## A new room (`room_music` its music): looked at at once, every body seen afresh (what held its
## sound was stopped with the last room).
func room_entered(track: MusicTrack) -> void:
	room_music = track
	room_intensity = 1
	_wait = 0.0
	_body.fill(0)


## Whether the room's music waits (`held`: its room is dark and the light has not reached the coast):
## a track `held_in_dark` is silent until let go, then asked for at once (no wait for the next look).
func hold_room_music(held: bool) -> void:
	if held == room_music_held:
		return
	room_music_held = held
	_wait = 0.0


## While `on`, `track` is what plays (null: silence), whatever the room and the bodies have.
func stage_music(on: bool, track: MusicTrack) -> void:
	if on == _staged and track == _staged_music:
		return
	_staged = on
	_staged_music = track
	_wait = 0.0


## While `on`, `track` at `intensity` is what plays (null: silence), whatever else has the music.
func try_music(on: bool, track: MusicTrack = null, intensity: int = 1) -> void:
	_tried = on
	_tried_music = track
	_tried_intensity = intensity
	_wait = 0.0


## `delta` real seconds on: the bodies of `table` looked at when due, and the music asked for.
func step(delta: float, actor_table: ActorsScript) -> void:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	if audio == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = POLL
		var track: MusicTrack = room_music if room_music == null or not (room_music_held and room_music.held_in_dark) else null
		var intensity: int = room_intensity
		var found: bool = false
		var open: int = table.open_ids(_open) if table != null else 0
		for n in open:
			var id: int = _open[n]
			var body: Actor = table.node_of(id) as Actor
			if body == null or not is_instance_valid(body) or body.data == null:
				continue
			if body.seen.has_phases:
				_look_at_phase(id, body, table)
				_hear_circle(id, body, table)
			if not found and body.data.music != null and not body.seen.is_dying() and not body.seen.is_spawning() and (not heard.is_valid() or bool(heard.call(body.global_position))):
				found = true
				track = body.data.music
				intensity = intensity_of(body)
		if _tried:
			audio.play_track(_tried_music, _tried_intensity)
		elif _staged:
			audio.play_track(_staged_music, 1)
		else:
			audio.play_track(track, intensity)


## The music's intensity for `body`: its data's `music_from` (1) before its first phase, then each
## phase's `intensity`, or one more than the phase before when it names none.
static func intensity_of(body: Actor) -> int:
	var intensity: int = body.data.music_from if body.data != null else 1
	# The phase it is in from its view row (`Actor.seen`, perf plan T4-10d); the phases themselves are
	# its data's, which no step writes.
	if not body.seen.has_phases:
		return intensity
	for at in mini(body.seen.phase + 1, body.data.phases.size()):
		var entry: EnemyPhase = body.data.phases[at]
		intensity = entry.intensity if entry != null and entry.intensity > 0 else intensity + 1
	return intensity


## The look `body` wears in phase `phase`: the latest phase up to it that names one (null: its own).
static func phase_look(body: Actor, phase: int) -> PhaseLook:
	for at in range(mini(phase, body.data.phases.size() - 1), -1, -1):
		var entry: EnemyPhase = body.data.phases[at]
		if entry != null and entry.look != null:
			return entry.look
	return null


func _look_at_phase(id: int, body: Actor, table: ActorsView) -> void:
	var phase: int = body.seen.phase
	var first: bool = _body[id] != body.get_instance_id()
	if not first and _seen[id] == phase:
		return
	var was: int = _seen[id]
	_body[id] = body.get_instance_id()
	_seen[id] = phase
	var look: PhaseLook = phase_look(body, phase)
	if not first and phase > was and phase >= 0 and look != null and body.data.phases[phase].look == look and look.cue != &"" and play_cue.is_valid():
		play_cue.call(look.cue, id, table.place_of(body), body)
	if held == null:
		return
	var sound: StringName = look.sound if look != null else &""
	if sound != &"" and held.held_of(id, HeldSoundsScript.Until.PHASE) == sound:
		return
	held.release(id, HeldSoundsScript.Until.PHASE)
	if sound != &"":
		held.hold(sound, HeldSoundsScript.Until.PHASE, id, phase, body, table.place_of(body), INF)


## The sound of the adds that circle `body` is held on it from when they are in their places until it is
## circled no more (they fell, or its phase calls none that sound).
func _hear_circle(id: int, body: Actor, table: ActorsView) -> void:
	if held == null:
		return
	var sound: StringName = circle_sound(body) if body.seen.circled() and not body.seen.is_dying() else &""
	var now: StringName = held.held_of(id, HeldSoundsScript.Until.CIRCLE)
	if sound == now:
		return
	if now != &"":
		held.release(id, HeldSoundsScript.Until.CIRCLE)
	if sound != &"":
		held.hold(sound, HeldSoundsScript.Until.CIRCLE, id, body.seen.phase, body, table.place_of(body), INF)


## What the adds of `body`'s phase in play that circle it sound (the first entry's that names one; `&""`: nothing).
static func circle_sound(body: Actor) -> StringName:
	var phase: int = body.seen.phase
	var entry: EnemyPhase = body.data.phases[phase] if phase >= 0 and phase < body.data.phases.size() else null
	if entry != null:
		for called: EnemyAdds in entry.adds:
			if called != null and called.circle_sound != &"":
				return called.circle_sound
	return &""
