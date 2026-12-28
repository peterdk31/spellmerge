class_name FloorBreak
extends Resource
## The parts of a room's floor that give way in a fight, piece by piece (`EnemyPhase.breaks`;
## docs/milestones/wizard-boss.md, "The fall"). Each piece cracks for `cracks` seconds, then it is a hole as the room's own
## are (`RoomGrid.add_hole`: whoever stands there falls, `HoleRules`), for as long as the run's place stands. Flow lets them fall
## (`FloorBreaks`), the view draws it (gameplay/feel `FloorBreakLook`).
##
## Drawn and written by tools/floor_break.py from a room's `<room>.break.json`: never by hand.

## The room it is of, as big as its scene (px): a room of another size is left whole.
@export var size: Vector2 = Vector2.ZERO
## By piece: seconds from the phase's start until it falls.
@export var falls_at: PackedFloat32Array = PackedFloat32Array()
## The holes (px from the room's corner, whole cells of the grid), and the piece each goes with.
@export var holes: Array[Rect2] = []
@export var pieces: PackedInt32Array = PackedInt32Array()
## Seconds a piece is seen cracking before it falls.
@export_range(0.5, 10.0) var cracks: float = 2.4
## The moments (content/cues) at the middle of a piece as it begins to crack and as it falls.
@export var cracks_cue: StringName = &"floor_cracks"
@export var falls_cue: StringName = &"floor_falls"
## The room's floor as it was (1x), as it is once all has fallen (2x, clear where nothing changes), and which piece each
## pixel goes with (its number and 1, in red; 0: none).
@export var floor: Texture2D = null
@export var fallen: Texture2D = null
@export var map: Texture2D = null


## How many pieces it has, and how many of them have fallen `seconds` after its start.
func count() -> int:
	return falls_at.size()


func fallen_by(seconds: float) -> int:
	var many: int = 0
	for at: float in falls_at:
		if at <= seconds:
			many += 1
	return many


## When the last of it has fallen.
func ends_at() -> float:
	var last: float = 0.0
	for at: float in falls_at:
		last = maxf(last, at)
	return last


## When the next piece begins to crack or falls after `seconds` (INF: none does).
func next_moment(seconds: float) -> float:
	var next: float = INF
	for at: float in falls_at:
		for moment: float in [at - cracks, at]:
			if moment > seconds:
				next = minf(next, moment)
	return next


## The middle of piece `piece` (px from the room's corner): of its holes, by their size.
func middle_of(piece: int) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	var whole: float = 0.0
	for n in holes.size():
		if pieces[n] == piece:
			sum += holes[n].get_center() * holes[n].get_area()
			whole += holes[n].get_area()
	return sum / whole if whole > 0.0 else Vector2.ZERO


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if pieces.size() != holes.size():
		found.append("%d holes, and the pieces of %d." % [holes.size(), pieces.size()])
		return found
	if falls_at.is_empty():
		found.append("it has no piece.")
	for piece in falls_at.size():
		if not pieces.has(piece):
			found.append("piece %d has no hole." % piece)
		if not is_finite(falls_at[piece]) or falls_at[piece] < cracks:
			found.append("piece %d falls after %s s, before it has cracked for %s s." % [piece, falls_at[piece], cracks])
	for n in holes.size():
		if pieces[n] < 0 or pieces[n] >= falls_at.size():
			found.append("hole %d is of piece %d, of %d." % [n, pieces[n], falls_at.size()])
		if not Rect2(Vector2.ZERO, size).encloses(holes[n]) or holes[n].position.posmod(8.0) != Vector2.ZERO or holes[n].size.posmod(8.0) != Vector2.ZERO:
			found.append("hole %d (%s) is not in whole cells of the room." % [n, holes[n]])
	return found
