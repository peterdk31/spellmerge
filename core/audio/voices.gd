extends Node
## A set of one-shot voices (core/audio, docs/milestones/sound.md, section 5): Audio's, made once in
## `_ready`, `count` of them; nothing is allocated while playing. Moved from Feel's sounds (boss plan
## OB15) with no change in what is heard.
##
## `play` puts a sound on a voice: one that is done (looked for from the next in turn), else the one
## that started first; at most `per_sound` voices play one id at once, and one more starts again on
## the oldest of them rather than cutting short another sound (`per_sound_of` sets another count for
## an id). A voice counts as playing for its
## sound's length (`AudioLength.of`: a randomizer's longest variant), at least MIN_SECONDS, by its own
## clock (`step`).
##
## **Placed** voices (`positional`) are `AudioStreamPlayer2D`s, heard from where the sound happens:
## panned by PAN (Audio's) and quieter from the middle of the picture, up to `heard` pixels away.
## The others are plain `AudioStreamPlayer`s, heard the same everywhere (the UI's, a boss intro's).
## Only `audible` starts a voice (Audio's: none on the audio driver with no device).
##
## **At once:** a voice sounds from the moment it is asked for (audio/README.md, "How soon a sound is
## heard"): a placed one is started by `PlacedVoice`, and a sound of baked variants plays the variant
## picked for it here (`SoundVariants`), never its `AudioStreamRandomizer`; in a browser by its stand-in
## (`SampleStreams`), which starts for nearly nothing.
##
## **Once a frame** (`once_a_frame`, by id; the owner, 2026-11-29: a crowd of zaps started the crack
## five times a frame): a sound there starts at most one voice a frame (between two `step`s). A start
## after it in the same frame starts nothing: the frame's voice, only just started, takes the
## louder of the two (`_heard_db`: its volume and its fall-off from the middle of the picture), so what
## is heard is the same, for a property or three where a start was a voice's whole set-up. It keeps
## its bus (a sound here plays on one). A stopped voice starts afresh.
##
## **Once in a moment** (`once_in`, by id: seconds): several bodies that give one sound together, but not
## all in the same frame, or one body that asks again soon after, are heard as one: a start so soon after the sound's last starts nothing, and
## leaves the voice as it is (it is heard already, so it neither jumps nor grows louder).

## The least seconds a one-shot counts as playing (a sound of no length still holds its voice for
## this long, so the per-sound limit holds within a frame).
const MIN_SECONDS: float = 0.05
## The pitch a one-shot may be played at, times its own.
const MIN_PITCH: float = 0.25
const MAX_PITCH: float = 4.0

## How many voices, how many may play one id at once, whether they are placed, their bus, and (placed)
## how far they are heard, how steeply they fall off and how far they pan. Set before `_ready`.
var count: int = 8
var per_sound: int = 3
var positional: bool = true
var bus: StringName = &"Master"
var heard: float = 1600.0
var attenuation: float = 0.7
var pan: float = 1.0
## Whether its voices are started (Audio's `audible`).
var audible: bool = true
## The sounds that may play on more (or fewer) voices at once than `per_sound`: id to their count.
var per_sound_of: Dictionary[StringName, int] = {}
## The sounds that start at most one voice a frame (see the top): id to true.
var once_a_frame: Dictionary[StringName, bool] = {}
## The sounds that start at most one voice in so many seconds (see the top): id to them.
var once_in: Dictionary[StringName, float] = {}
## One-shots started, and the last one's id, for tests.
var started: int = 0
var last: StringName = &""

var _placed: Array[AudioStreamPlayer2D] = []
var _flat: Array[AudioStreamPlayer] = []
var _voice_id: Array[StringName] = []
## Its clock until each voice counts as done, and when it started (the oldest goes first).
var _until: PackedFloat64Array = PackedFloat64Array()
var _from: PackedFloat64Array = PackedFloat64Array()
## This play's share of its sound's jitter, by voice: decibels on top, and times its pitch.
var _jitter_db: PackedFloat32Array = PackedFloat32Array()
var _jitter_pitch: PackedFloat32Array = PackedFloat32Array()
## The seconds of the variant each voice plays (what it holds may be a stand-in, which has none).
var _length: PackedFloat64Array = PackedFloat64Array()
## The variant each sound last played, by id (never twice running).
var _last_variant: Dictionary[StringName, AudioStream] = {}
var _next: int = 0
var _clock: float = 0.0
## The frames stepped (`step`), and the frame each voice last started in.
var _frame: int = 0
var _frame_of: PackedInt64Array = PackedInt64Array()


func _ready() -> void:
	for i in count:
		if positional:
			var voice := AudioStreamPlayer2D.new()
			voice.max_distance = heard
			voice.attenuation = attenuation
			voice.panning_strength = pan
			voice.bus = bus
			PlacedVoice.prepare(voice)
			add_child(voice)
			_placed.append(voice)
		else:
			var flat := AudioStreamPlayer.new()
			flat.bus = bus
			add_child(flat)
			_flat.append(flat)
		_voice_id.append(&"")
	_until.resize(count)
	_from.resize(count)
	_until.fill(-INF)
	_frame_of.resize(count)
	_frame_of.fill(-1)
	_jitter_db.resize(count)
	_jitter_pitch.resize(count)
	_length.resize(count)


## Leaving the tree (the game quitting): every voice lets go of its stream.
func _exit_tree() -> void:
	clear()


## Plays `stream` (the sound `id`) at `at` (placed voices only), `volume` decibels on top of its own,
## on `on_bus` (empty: its own bus), at `pitch` times its own pitch (a big blast deeper; 1 as made);
## the voice used, or -1 for none (no stream).
func play(id: StringName, stream: AudioStream, at: Vector2, volume: float, on_bus: StringName = &"", pitch: float = 1.0) -> int:
	if stream == null:
		return -1
	if once_a_frame.has(id):
		var same_frame: int = _started_this_frame(id)
		if same_frame >= 0:
			_take_louder(same_frame, at, volume, pitch)
			return same_frame
	if once_in.has(id):
		var just_now: int = _started_within(id, once_in[id])
		if just_now >= 0:
			return just_now
	var used: int = _voice_for(id)
	var to: StringName = on_bus if on_bus != &"" else bus
	var variant: AudioStream = SoundVariants.pick(stream, _last_variant.get(id))
	_last_variant[id] = variant
	_jitter_db[used] = SoundVariants.volume_jitter(stream)
	_jitter_pitch[used] = SoundVariants.pitch_jitter(stream)
	var loud: float = volume + _jitter_db[used]
	var played: float = clampf(pitch, MIN_PITCH, MAX_PITCH) * _jitter_pitch[used]
	if positional:
		var voice: AudioStreamPlayer2D = _placed[used]
		voice.stream = SampleStreams.of(variant)
		PlacedVoice.set_level(voice, loud)
		voice.pitch_scale = played
		voice.bus = to
		voice.global_position = at
		if audible:
			PlacedVoice.play(voice)
	else:
		var flat: AudioStreamPlayer = _flat[used]
		flat.stream = SampleStreams.of(variant)
		flat.volume_db = loud
		flat.pitch_scale = played
		flat.bus = to
		if audible:
			flat.play()
	_length[used] = AudioLength.of(variant)
	_voice_id[used] = id
	_frame_of[used] = _frame
	_from[used] = _clock
	_until[used] = _clock + maxf(AudioLength.of(stream) / clampf(pitch, MIN_PITCH, MAX_PITCH), MIN_SECONDS)
	started += 1
	last = id
	return used


## Stops the one-shot on `voice` (a killing blow's sound giving way to the death's).
func stop(voice: int) -> void:
	if voice < 0 or voice >= count:
		return
	if positional:
		_placed[voice].stop()
	else:
		_flat[voice].stop()
	_until[voice] = -INF
	# A start after it this frame is a start of its own (the stopped voice plays nothing).
	_frame_of[voice] = -1


## How many voices play the sound `id` now (for tests and the per-sound limit).
func voices_of(id: StringName) -> int:
	var playing: int = 0
	for i in count:
		if _voice_id[i] == id and _clock < _until[i]:
			playing += 1
	return playing


## The voices that hold a stream (for tests).
func voices_with_stream() -> int:
	var holding: int = 0
	for i in count:
		if _stream_of(i) != null:
			holding += 1
	return holding


## The player of voice `voice` (for tests).
func player(voice: int) -> Node:
	if voice < 0 or voice >= count:
		return null
	return _placed[voice] if positional else _flat[voice]


## Seconds since a voice last started that is not stopped (INF: none did).
func since_start() -> float:
	var newest: float = -INF
	for i in count:
		if _until[i] > -INF:
			newest = maxf(newest, _from[i])
	return _clock - newest


## `delta` real seconds on (its clock: when each voice is done).
func step(delta: float) -> void:
	_clock += delta
	_frame += 1


## Every voice stops at once and lets go of its stream.
func clear() -> void:
	for voice in _placed:
		voice.stop()
		voice.stream = null
	for flat in _flat:
		flat.stop()
		flat.stream = null
	_until.fill(-INF)
	_frame_of.fill(-1)


## The voice that started the sound `id` this frame, or -1.
func _started_this_frame(id: StringName) -> int:
	for i in count:
		if _frame_of[i] == _frame and _voice_id[i] == id:
			return i
	return -1


## The voice still playing `id` that started less than `seconds` ago, or -1.
func _started_within(id: StringName, seconds: float) -> int:
	for i in count:
		if _voice_id[i] == id and _until[i] > _clock and _clock - _from[i] < seconds:
			return i
	return -1


## Voice `voice`, started this frame, plays from `at` at `volume` and `pitch` when
## that is louder than what it plays now (`_heard_db`); else it stays as it is.
func _take_louder(voice: int, at: Vector2, volume: float, pitch: float) -> void:
	var now_at: Vector2 = _placed[voice].global_position if positional else Vector2.ZERO
	var now_volume: float = PlacedVoice.level_of(_placed[voice]) if positional else _flat[voice].volume_db
	if _heard_db(volume, at) <= _heard_db(now_volume - _jitter_db[voice], now_at):
		return
	var played: float = clampf(pitch, MIN_PITCH, MAX_PITCH)
	if positional:
		_placed[voice].global_position = at
		PlacedVoice.set_level(_placed[voice], volume + _jitter_db[voice])
		_placed[voice].pitch_scale = played * _jitter_pitch[voice]
	else:
		_flat[voice].volume_db = volume + _jitter_db[voice]
		_flat[voice].pitch_scale = played * _jitter_pitch[voice]
	_until[voice] = _clock + maxf(_length[voice] / played, MIN_SECONDS)


## How loud a one-shot at `volume` decibels played from `at` is heard: a placed voice falls off from
## the middle of the picture as Godot's player does (to nothing at `heard`, by `attenuation`).
func _heard_db(volume: float, at: Vector2) -> float:
	if not positional or not is_inside_tree():
		return volume
	var view: Viewport = get_viewport()
	var middle: Vector2 = view.get_canvas_transform().affine_inverse() * (view.get_visible_rect().size * 0.5)
	var left: float = maxf(1.0 - at.distance_to(middle) / heard, 0.0)
	if left <= 0.0:
		return -INF
	return volume + linear_to_db(pow(left, attenuation))


func _stream_of(i: int) -> AudioStream:
	return _placed[i].stream if positional else _flat[i].stream


## The voice a new one-shot of `id` takes: past `per_sound` of it playing, the oldest of them; else
## a voice that is done (looked for from the next in turn), else the one that started first.
func _voice_for(id: StringName) -> int:
	var same: int = 0
	var oldest_same: int = -1
	var oldest: int = 0
	for i in count:
		if _clock < _until[i]:
			if _from[i] < _from[oldest]:
				oldest = i
			if _voice_id[i] == id:
				same += 1
				if oldest_same < 0 or _from[i] < _from[oldest_same]:
					oldest_same = i
	if same >= per_sound_of.get(id, per_sound):
		return oldest_same
	for n in count:
		var i: int = (_next + n) % count
		if _clock >= _until[i]:
			_next = (i + 1) % count
			return i
	return oldest
