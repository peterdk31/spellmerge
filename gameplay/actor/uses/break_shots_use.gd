class_name BreakShotsUse
extends UseEffect
## A use that breaks every shot of its user's enemies in the room its user stands in (the owner, 2026-12-28: "Could the
## shattering also be turned into an active relic?"; "The whole room"; "No, only protection"; "It breaks everything"):
## they are gone from the game in that tick, what they carried never comes, and they are seen to break outwards from the
## user (`ShotShatter`). It hurts nobody. A black hole is a shot too and ends without its
## collapse; a field lets go of what it caught. The user's side's shots stay, one turned back too, and so do beams, swings
## and what else is no shot. Never refused: with nothing in the air it is spent for nothing. No enemy wears it.

## What Feel shows of the moment it is used (content/cues; gameplay/feel/glass_look.gd), its size the seconds until the
## shots burst.
const CUE: StringName = &"glass_sings"
## How far round its user it breaks where that is no room (pixels): about a screen.
const NEAR: float = 320.0

@export var shatter: ShotShatter = null


func refusal(body: Node2D) -> String:
	var actor := body as Actor
	return NO_BODY if actor == null or actor.projectiles == null or actor.spells == null else ""


func begin(body: Node2D) -> void:
	var actor := body as Actor
	var at: Vector2 = actor.place()
	var grid: RoomGrid = actor.projectiles.grid()
	var room: int = grid.place_at(at)
	# (Between two rooms, or in a world with none: what is near.)
	var area: Rect2 = grid.place_rect(room) if room != RoomGrid.NO_PLACE else Rect2(at, Vector2.ZERO).grow(NEAR)
	actor.spells.break_shots(area, actor.team(), shatter, at)
	if actor.events != null:
		actor.events.cue_shown.emit(actor.id, CUE, at, Vector2.ZERO, shatter.hold, Color.WHITE, 0)


func foe_problem() -> String:
	return "breaks the players' shots"


func problems() -> PackedStringArray:
	return shatter.problems() if shatter != null else PackedStringArray(["it has no shatter: how the shots are seen to break."])
