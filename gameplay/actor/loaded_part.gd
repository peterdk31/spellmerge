class_name LoadedPart
extends StaffPart
## A loose part of a body that throws a line (`LineLook`; docs/milestones/mini-bosses.md, the Fishing Rod): a
## `StaffPart` that also
##
## - **bends**: `bends` degrees under a whole load on its line (a rod's tip, a length on a length), the other way
##   as it is drawn back to cast;
## - **spins** with the line paid out and wound in (a reel's crank), `spins` times as fast as the reel;
## - **widens**: grows to so many times its size as its body is startled (an eye's lid, a brow; `lifts` px up);
## - **turns about** (`turns_about`): the whole of what hangs from it is turned to face the other way, narrowed
##   to nothing halfway round.
##
## Its look tells it (`told`) before its body's look draws it. Drawn only, as every part.

@export_group("Line")
@export var bends: float = 0.0
@export var spins: float = 0.0
@export var lifts: float = 0.0
@export var turns_about: bool = false
@export_group("")

## The narrowest it is drawn as it turns about (a share: never quite nothing, so it is never mirrored by a zero).
const EDGE_ON: float = 0.08

## What its line tells it: the load (1: whole), how far the reel has turned (degrees), how startled it is (0 to 1)
## and the way it faces (1 as drawn, -1 mirrored, between: turning).
var pulled: float = 0.0
var reeled: float = 0.0
var startled: float = 0.0
var faces: float = 1.0


func swings() -> bool:
	return bends != 0.0 or spins != 0.0 or super.swings()


func swing_in(springs: StaffSprings) -> void:
	super.swing_in(springs)
	springs.rows[_at + StaffSprings.Part.ALWAYS] = 1.0


func moves_by_itself() -> bool:
	return true


func move_by(motion: StaffMotion) -> void:
	super.move_by(motion)
	if _springs != null and swings():
		_springs.rows[_at + StaffSprings.Part.EXTRA] = bends * pulled + spins * reeled
	if lifts != 0.0:
		var up: Vector2 = rest_position + Vector2(0.0, -lifts * startled)
		if position != up:
			position = up
	if turns_about:
		var wide: float = faces if absf(faces) >= EDGE_ON else (EDGE_ON if faces >= 0.0 else -EDGE_ON)
		if scale.x != rest_scale.x * wide:
			scale.x = rest_scale.x * wide
