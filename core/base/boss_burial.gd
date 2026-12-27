class_name BossBurial
extends GroundPassage
## How a boss goes when it dies, as data (`EnemyBase.burial`; null: it breaks apart as any body does):
## buried where it fell, its entrance backwards. Its parts go in the stages they name (`BodyPart.comes`,
## the same names as its entrance's), its light goes back to the props round it (`lent_in`), the ground
## breaks (`breaks_in`), takes it and closes over it.
##
## It is drawn only (`gameplay/feel/burials.gd`): the body is dead and out of the game the moment it
## dies, as any is. The simulation's are its grave's place, what it drops (`keeps_clear`) and what stands on
## the grave at the end (`leaves`): Flow's `Graves`.

## The ways out of a grave, the first free one taken: never up, where what stands in it would hide it.
const WAYS_OUT: Array[Vector2] = [Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]
## The room a drop takes there (px).
const DROP_ROOM: float = 6.0

## How far from where it fell what it leaves is laid (px), clear of its grave.
@export var keeps_clear: float = 60.0
## How much deeper than a part lies asleep (`BodyPart.buried`) it goes, so nothing of it shows (px).
@export var deeper: float = 16.0
## The prop (its id) that rises out of the closed grave and stands there from then on (empty: nothing), how
## long after its death (s), and the style it rises in (content/spawn_styles). It waits while anyone stands
## there.
@export var leaves: StringName = &""
@export var leaves_after: float = 8.0
@export var leaves_style: StringName = &"rise"
## Its drawing stays as it is at the end, lying there, until another world stands (no ground closes over it).
@export var stays: bool = false


## Where the drops of a body of `data` dead at `at` are laid from: beside its grave, or `at` itself for
## one that is not buried (or with no ground free beside it). The simulation's.
static func beside(data: EnemyBase, at: Vector2, grid: RoomGrid) -> Vector2:
	if data == null or data.burial == null or grid == null:
		return at
	for way in WAYS_OUT:
		var there: Vector2 = at + way * data.burial.keeps_clear
		if not grid.circle_blocked(there, DROP_ROOM, true) and grid.line_clear(at, there):
			return there
	return at


## What a part names a stage for is there until then.
func came(id: StringName, into: float) -> float:
	var one: EntranceStage = stage(id)
	return 1.0 - one.share(into) if one != null else 1.0


## It comes to rest before it goes.
func loosened(id: StringName, into: float) -> float:
	var one: EntranceStage = stage(id)
	return 1.0 - clampf(into / maxf(one.from, 0.001), 0.0, 1.0) if one != null else 1.0


func below() -> float:
	return deeper


func goes_down() -> bool:
	return true


func called() -> String:
	return "burial"


func problems(owner: String, known_cue: Callable = Callable()) -> PackedStringArray:
	var found: PackedStringArray = super.problems(owner, known_cue)
	if not (keeps_clear >= 0.0 and is_finite(keeps_clear) and deeper >= 0.0 and is_finite(deeper)):
		found.append("%s: its burial keeps %s px clear and goes %s px deeper; 0 or more" % [owner, keeps_clear, deeper])
	if leaves != &"" and not (leaves_after >= seconds and is_finite(leaves_after)):
		found.append("%s: its burial leaves '%s' after %s s, before it is over (%s)" % [owner, leaves, leaves_after, seconds])
	return found
