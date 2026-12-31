class_name JourneyStyle
extends Node2D
## How the journey looks: one way of drawing a `JourneyView`, in a folder of its own beside this one with its pictures
## and shaders, listed in `journey_styles.gd`. It decides nothing: where the party is, what is awake and where the
## picture is looked at come from the view.
##
## It draws in the picture's pixels (`JourneyRoad.SIZE`), its own origin the picture's top left; the screen moves and
## scales it. What it needs loaded is named by `pictures()`, loaded by the screen while the run is on and only for the
## style that shows; each path is art's (`res://art/journey/<style>/`).

## The moments a style has a sound for (`sound_of`).
const OPENS: StringName = &"opens"
const STEP: StringName = &"step"
const BUMP: StringName = &"bump"
const WAKES: StringName = &"wakes"
const MOMENTS: Array[StringName] = [OPENS, STEP, BUMP, WAKES]

## The pictures of `pictures()`, by path, there when `begin` is called.
var held: Dictionary[String, Texture2D] = {}


## Its shaders asked for (`ShaderWarmup`), so that they are compiled behind the first loading screen.
static func warm() -> void:
	pass


## The paths of the pictures it draws with.
func pictures() -> Array[String]:
	return []


## The id of the sound of `moment` (&"": none).
func sound_of(_moment: StringName) -> StringName:
	return &""


## The colour the picture comes out of and goes into.
func ground() -> Color:
	return Color.BLACK


## The picture is about to be shown: `view` as it first stands.
func begin(_view: JourneyView) -> void:
	pass


## `view` as it stands now, `delta` seconds after the last time.
func show_view(_view: JourneyView, _delta: float) -> void:
	pass
