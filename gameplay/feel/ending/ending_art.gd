extends RefCounted
## The ending's own pictures (art/ending/, 72 MB of video memory): loaded once the room it plays in is near, one after
## another on the loader's threads (each sent to the graphics card in a frame of its own), and let go when it is over or a
## new world begins. So a run that never gets there never holds them. `ending_show.gd` asks and hands them on. View only.

const RegistryScript := preload("res://core/registry/registry.gd")

const HAND: String = "res://art/ending/hand@2x.png"
const SLEEVE: String = "res://art/ending/sleeve@2x.png"
const STUDY: String = "res://art/ending/study@2x.png"
const WIZARD: String = "res://art/ending/wizard@2x.png"
const EYES: String = "res://art/ending/eyes@2x.png"
const BROWS: String = "res://art/ending/brows@2x.png"
const MOUSTACHE: String = "res://art/ending/moustache@2x.png"
const HAND_UP: String = "res://art/ending/hand_up@2x.png"
const THUMB: String = "res://art/ending/hand_up_thumb@2x.png"
const WALL: String = "res://art/ending/shaft_wall@2x.png"
const BACK: String = "res://art/ending/shaft_back@2x.png"
const BOTTOM: String = "res://art/ending/bottom@2x.png"
## In the order they load: as the ending shows them.
const ALL: Array[String] = [HAND, SLEEVE, STUDY, WIZARD, EYES, BROWS, MOUSTACHE, HAND_UP, THUMB, WALL, BACK, BOTTOM]

## Those of the farewell: the shaft alone, as nobody's hand comes.
const SHAFT: Array[String] = [WALL, BACK, BOTTOM]

## What loads them (Feel's; null: nothing loads).
var registry: RegistryScript = null

var _held: Dictionary[String, Texture2D] = {}
var _wanted: bool = false
## Which of them are.
var _which: Array[String] = ALL
## The one loading now ("": none).
var _asked: String = ""


## These of them are needed soon.
func want(which: Array[String] = ALL) -> void:
	_wanted = true
	_which = which


func is_wanted() -> bool:
	return _wanted


## All that are wanted are here.
func is_ready() -> bool:
	return _held.size() == _which.size()


## The one of ALL at `path`: held, or loaded now (a wait); null for one not wanted.
func picture(path: String) -> Texture2D:
	if not _which.has(path):
		return null
	if not _held.has(path) and registry != null:
		if _asked == path:
			_asked = ""
		_held[path] = registry.art_take(path)
	return _held.get(path, null)


## No longer needed. (One loading is let go as it comes, `step`: the loader holds it till it is taken.)
func let_go() -> void:
	_wanted = false
	_which = ALL
	_held.clear()


## Once a drawn frame: the one that has come is taken, and the next asked for.
func step() -> void:
	if registry == null or (_asked == "" and (not _wanted or is_ready())):
		return
	if _asked != "":
		if registry.art_status(_asked) == RegistryScript.ArtStatus.LOADING:
			return
		var came: Texture2D = registry.art_take(_asked)
		if _wanted:
			_held[_asked] = came
		_asked = ""
		return
	for path: String in _which:
		if not _held.has(path):
			_asked = path
			registry.art_request(path)
			return
