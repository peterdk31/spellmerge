class_name LodgerPart
extends Resource
## Something that hangs on a lodger (`LodgerBase.parts`) and swings as it moves: a tea bag's label, a paper corner stuck
## to its honey. Art and numbers only, read by the view (gameplay/feel/lodger_show.gd).

## Its picture, at 2x detail.
@export var texture: Texture2D = null
## Where on its body's picture it hangs (art pixels), and which point of its own picture hangs there.
@export var at: Vector2 = Vector2.ZERO
@export var hangs_by: Vector2 = Vector2.ZERO
## How far it swings by itself (radians), and the seconds a swing takes.
@export_range(0.0, 1.0) var swings: float = 0.1
@export_range(0.2, 10.0) var seconds: float = 2.4


## What is wrong with it, one line each, named by `what`.
func problems(what: String) -> PackedStringArray:
	var found := PackedStringArray()
	if texture == null:
		found.append("%s: a part has no picture (`texture`)." % what)
	if seconds <= 0.0:
		found.append("%s: a part's swing takes no time." % what)
	return found
