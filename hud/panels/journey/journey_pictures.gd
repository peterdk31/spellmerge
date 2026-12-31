class_name JourneyPictures
extends RefCounted
## The pictures of the one style that shows: loaded one after another on the loader's threads, held while the run is on,
## and let go with it. The other style's are never loaded.

const RegistryScript := preload("res://core/registry/registry.gd")

## What loads them (null: nothing does).
var registry: RegistryScript = null
var held: Dictionary[String, Texture2D] = {}

var _wanted: Array[String] = []
## Those that could not be loaded: asked for once.
var _failed: Dictionary[String, bool] = {}
## The one on its way ("": none).
var _asked: String = ""


## These are wanted, and no others.
func want(paths: Array[String]) -> void:
	_wanted = paths.duplicate()
	_failed.clear()
	for path: String in held.keys():
		if not _wanted.has(path):
			held.erase(path)


func let_go() -> void:
	want([])


func is_ready() -> bool:
	return held.has_all(_wanted)


## Whether one of them will not come.
func has_failed() -> bool:
	return not _failed.is_empty()


## Once a frame: what has come is taken, and the next asked for.
func step() -> void:
	if registry == null:
		return
	if _asked != "":
		if registry.art_status(_asked) == RegistryScript.ArtStatus.LOADING:
			return
		var came: Texture2D = registry.art_take(_asked)
		if _wanted.has(_asked):
			if came != null:
				held[_asked] = came
			else:
				_failed[_asked] = true
		_asked = ""
	for path: String in _wanted:
		if not held.has(path) and not _failed.has(path):
			_asked = path
			registry.art_request(path)
			return
