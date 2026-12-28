class_name ClearedAir
extends RefCounted
## What foes left in the air as nobody is left to fight (the owner, 2026-12-28: "Can we use that elsewhere? Like when a
## room is cleared"): it is gone from the game in that tick, hurts nobody from then on, and is seen to break
## (`ShotShatter`), outwards from where the last of them fell.
##
## - **A room's fight is won** (`room_won`): what its fallen left there (`Spells.clear_left`).
## - **A boss or a mini boss falls** (`boss_fell`), the last of its partners or of the pieces it burst into: what this last
##   body cast, from its place. Its room, won in the same tick or as its helpers have crumbled, breaks the rest (theirs, and
##   what an earlier partner or piece left) the same way, and one sound is heard.
##
## Never as a foe falls while others fight on, and never what a wizard cast or turned back. Flow tells it; it keeps
## nothing. How each breaks is here, for all of them; a boss may bring its own (`EnemyBase.shatter`).

const SpellsScript := preload("res://core/spells/spells.gd")
const ROOM: ShotShatter = preload("res://gameplay/flow/shatters/room.tres")
const BOSS: ShotShatter = preload("res://gameplay/flow/shatters/boss.tres")


## How the air breaks as the boss `data` falls.
static func of_boss(data: EnemyBase) -> ShotShatter:
	return data.shatter if data != null and data.shatter != null else BOSS


## The boss `body` fell at `at`, and its fight with it.
static func boss_fell(body: Actor, at: Vector2, shatter: ShotShatter) -> void:
	if body.spells != null:
		body.spells.clear_air(body.id, shatter, at)


## The fight of a room that takes up `area` (world pixels) is won: `answers` knows who fell in it, and where the last did.
static func room_won(spells: SpellsScript, area: Rect2, answers: RoomAnswers, room: int) -> void:
	var row: int = answers.rooms.find(room)
	if spells == null or row < 0:
		return
	spells.clear_left(area, answers.fallen[row], answers.breaks[row] if answers.breaks[row] != null else ROOM, answers.fell_at[row])
