extends "res://core/loading/load_task.gd"
## Readies every sound effect before anyone plays, as `core/projectiles/shader_warmup.gd` does the
## shaders: a LoadTask Flow puts in the work before the first room (`play_tasks`) while `warmed` is
## false. Without it a sound's first play loads its file, and in a browser decodes it, on the main
## thread, in the frame it should be heard in (audio/README.md, "How soon a sound is heard").
##
## A sound a unit, as many a frame as fit in STEP_USEC. Each is loaded (the registry keeps it), and
## where the game plays samples (`plays_samples`: the web) each of its variants is decoded and kept by
## the browser. Music and the rooms' ambience are left out (STREAMED): they are long, are played as
## streams, and nobody hears one start late.

## How long a frame may spend, in microseconds (the loading screen's bar still moves).
const STEP_USEC: int = 25000
## The folders whose sounds are played as streams (`music.gd`, `ambience.gd`).
const STREAMED: PackedStringArray = ["res://audio/music/", "res://audio/ambience/"]

## True once a warm-up has finished in this session: the sounds stay loaded and decoded.
static var warmed: bool = false

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The registry the sounds are asked of (`sound_ids`, `sound_path`, `get_sound`).
var registry: Node = null
## Whether each is decoded too (a test may set it).
var decodes: bool = plays_samples()

## The variants decoded so far (for tests).
var decoded: int = 0

var _ids: Array[StringName] = []
var _at: int = 0


func _init(sounds: Node) -> void:
	registry = sounds
	if registry == null:
		return
	for id: StringName in registry.call(&"sound_ids"):
		if not is_streamed(registry.call(&"sound_path", id) as String):
			_ids.append(id)


## Whether this build plays a sound as the browser's sample by default (Godot's default for the web).
static func plays_samples() -> bool:
	return OS.has_feature("web")


## Whether the sound in the file `path` is played as a stream.
static func is_streamed(path: String) -> bool:
	for folder: String in STREAMED:
		if path.begins_with(folder):
			return true
	return false


## The sounds it readies (for tests).
func ids() -> Array[StringName]:
	return _ids


func units() -> int:
	return maxi(_ids.size(), 1)


func units_done() -> int:
	return mini(_at, units())


func step() -> void:
	var since: int = Time.get_ticks_usec()
	while _at < _ids.size():
		_ready_sound(registry.call(&"get_sound", _ids[_at]) as AudioStream)
		_at += 1
		if Time.get_ticks_usec() - since >= STEP_USEC:
			break
	if is_done():
		warmed = true


func is_done() -> bool:
	return _at >= _ids.size()


func _ready_sound(sound: AudioStream) -> void:
	if not decodes:
		return
	for variant: AudioStream in SoundVariants.all(sound):
		if variant.can_be_sampled() and not AudioServer.is_stream_registered_as_sample(variant):
			AudioServer.register_stream_as_sample(variant)
			decoded += 1
