extends Node
## Audio's music (core/audio, docs/milestones/sound.md, section 5; moved from Feel, boss plan OB15,
## unchanged in behaviour): plays one `MusicTrack` at an intensity, heard only (nothing in the game
## reads it). Its caller says which track and intensity (`Audio.play_track`: Feel's, the room's or a
## living enemy's with its phase's intensity); Audio steps it once a frame.
##
## Every layer of the track starts together and keeps playing, silent until its intensity comes, so
## the layers never drift apart; each fades to where its intensity puts it over the track's `fade`.
## A new track starts at once while the last one fades out on a second set of players. A layer whose
## sound does not exist is silent. When the track's first layer has run out (a file not imported to
## loop), every layer starts again together. **A change inside a fade:** back to the track still
## fading out, the two sets swap and each goes on from where it was; a third track needs a set, so
## the quieter of the two is let go and the louder goes on (never the loudest cut). Every player is
## on `bus` (Audio's `MusicDuck`, under `Music`: the duck's own and the setting's). Only `audible`
## starts a player (Audio's: none on the audio driver with no device). **By light:** a layer the track names in
## `by_light` goes to `light` (0-1, its caller's) instead of to its whole, at the same pace as any other change.

## The players of the track playing and of the one fading out, a layer each.
var _now: Array[AudioStreamPlayer] = []
var _then: Array[AudioStreamPlayer] = []
## Each layer's level now (0-1) and whether it is to be heard, for the track playing.
var _level: PackedFloat32Array = PackedFloat32Array()
var _want: PackedByteArray = PackedByteArray()
## The level of the track fading out (0-1, its whole), each of its layers' level as it began to
## fade, and its fade's seconds.
var _then_level: float = 0.0
var _then_layers: PackedFloat32Array = PackedFloat32Array()
var _then_fade: float = 0.0
## The track fading out (null: none).
var _then_track: MusicTrack = null

## The registry the layers' sounds are asked of (`get_sound`).
var registry: Node = null
## Whether its players are started (Audio's `audible`).
var audible: bool = true
## The bus its players are on, set before `_ready`.
var bus: StringName = &"Master"
## How much of a layer that follows the light (`MusicTrack.by_light`) is heard, 0 to 1.
var light: float = 1.0

var _track: MusicTrack = null
var _intensity: int = 0


func _ready() -> void:
	for i in MusicTrack.LAYERS_MOST:
		_now.append(_player())
		_then.append(_player())
	_level.resize(MusicTrack.LAYERS_MOST)
	_then_layers.resize(MusicTrack.LAYERS_MOST)
	_want.resize(MusicTrack.LAYERS_MOST)


func _player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.volume_db = linear_to_db(0.0)
	player.bus = bus
	# Mixed, never a browser's sample: a sample is decoded whole on the main thread as it starts, a
	# long one for up to half a second (audio/README.md, "How soon a sound is heard").
	player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(player)
	return player


## Plays `track` (null: silence) at `intensity` (1: its first layer or mix): a new track starts and the last
## fades out; the same track only moves to the new intensity.
func play(track: MusicTrack, intensity: int) -> void:
	if track == _track:
		if track != null and intensity != _intensity:
			_intensity = intensity
			track.audible(intensity, _want)
		return
	if track != null and track == _then_track:
		_swap_back(intensity)
		return
	if _loudest_now() >= fading_level():
		# The track playing is the louder: it fades out as a whole, each layer from where it was (a
		# silent one stays silent); the one fading out before it is let go.
		_let_go(_then)
		for i in MusicTrack.LAYERS_MOST:
			_then_layers[i] = _level[i]
		var swap: Array[AudioStreamPlayer] = _then
		_then = _now
		_now = swap
		_then_level = 1.0
		_then_fade = _track.fade if _track != null else 0.0
		_then_track = _track
	else:
		# The one fading out is the louder: it goes on, the track coming in is let go.
		_let_go(_now)
	_track = track
	_intensity = intensity
	_level.fill(0.0)
	_want.fill(0)
	if track == null:
		return
	track.audible(intensity, _want)
	var layers: int = mini(track.layers.size(), MusicTrack.LAYERS_MOST)
	for i in layers:
		var player: AudioStreamPlayer = _now[i]
		player.stream = registry.call(&"get_sound", track.layers[i]) as AudioStream if registry != null else null
		player.volume_db = linear_to_db(0.0)
	_start_all()


## Once a frame, `delta` real seconds on: each layer fades toward its level, the last track fades
## out, and a track run out starts again.
func step(delta: float) -> void:
	if _then_level > 0.0:
		_then_level = maxf(_then_level - (delta / _then_fade if _then_fade > 0.0 else 1.0), 0.0)
		for i in MusicTrack.LAYERS_MOST:
			var player: AudioStreamPlayer = _then[i]
			player.volume_db = linear_to_db(_then_level * _then_layers[i])
			if _then_level == 0.0:
				player.stop()
				player.stream = null
		if _then_level == 0.0:
			_then_track = null
	if _track == null:
		return
	var rate: float = delta / _track.fade if _track.fade > 0.0 else 1.0
	for i in MusicTrack.LAYERS_MOST:
		_level[i] = move_toward(_level[i], _target(i), rate)
		_now[i].volume_db = linear_to_db(_level[i])
	var first: AudioStreamPlayer = _now[0]
	if first.stream != null and not first.playing:
		_start_all()


## Where layer `layer` of the track playing fades to.
func _target(layer: int) -> float:
	if _want[layer] == 0:
		return 0.0
	return light if _track.by_light.has(layer) else 1.0


## Leaving the tree (the game quitting): every player lets go of its stream.
func _exit_tree() -> void:
	stop()


## Silence at once (tests; in play a room with no music fades to silence).
func stop() -> void:
	play(null, 0)
	_then_level = 0.0
	_then_track = null
	_let_go(_then)


## The track playing (null: none) and its intensity.
func track() -> MusicTrack:
	return _track


func intensity() -> int:
	return _intensity


## How loud layer `layer` of the track playing is now (0-1), and whether it is to be heard.
func level_of(layer: int) -> float:
	return _level[layer] if layer >= 0 and layer < MusicTrack.LAYERS_MOST else 0.0


func is_heard(layer: int) -> bool:
	return layer >= 0 and layer < MusicTrack.LAYERS_MOST and _want[layer] == 1


## The sound layer `layer` of the track playing plays (null: none), for tests.
func stream_of(layer: int) -> AudioStream:
	return _now[layer].stream if layer >= 0 and layer < MusicTrack.LAYERS_MOST else null


## How loud the track fading out is now (0-1: its loudest layer).
func fading_level() -> float:
	var loudest: float = 0.0
	for i in MusicTrack.LAYERS_MOST:
		loudest = maxf(loudest, _then_layers[i])
	return _then_level * loudest


## How loud layer `layer` of the track fading out is now (0-1).
func fading_level_of(layer: int) -> float:
	return _then_level * _then_layers[layer] if layer >= 0 and layer < MusicTrack.LAYERS_MOST else 0.0


## The track fading out (null: none), for tests.
func fading_track() -> MusicTrack:
	return _then_track


## Back to the track fading out at `intensity`: the two sets swap, each layer going on from where it
## was (the one leaving fades out as a whole from its layers' levels now).
func _swap_back(intensity: int) -> void:
	var swap: Array[AudioStreamPlayer] = _then
	_then = _now
	_now = swap
	for i in MusicTrack.LAYERS_MOST:
		var leaving: float = _level[i]
		_level[i] = _then_level * _then_layers[i]
		_then_layers[i] = leaving
	_then_level = 1.0
	_then_fade = _track.fade if _track != null else 0.0
	var leaving_track: MusicTrack = _track
	_track = _then_track
	_then_track = leaving_track
	_intensity = intensity
	_track.audible(intensity, _want)
	for i in MusicTrack.LAYERS_MOST:
		_now[i].volume_db = linear_to_db(_level[i])
		_then[i].volume_db = linear_to_db(_then_level * _then_layers[i])


## The loudest layer of the track playing now (0-1).
func _loudest_now() -> float:
	var loudest: float = 0.0
	for i in MusicTrack.LAYERS_MOST:
		loudest = maxf(loudest, _level[i])
	return loudest


func _let_go(players: Array[AudioStreamPlayer]) -> void:
	for player in players:
		player.stop()
		player.stream = null
		player.volume_db = linear_to_db(0.0)


func _start_all() -> void:
	if not audible:
		return
	for player in _now:
		if player.stream != null:
			player.play()
