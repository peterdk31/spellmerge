class_name BossBurial
extends GroundPassage
## How a boss goes when it dies, as data (`EnemyBase.burial`; null: it breaks apart as any body does):
## buried where it fell, its entrance backwards. Its parts go in the stages they name (`BodyPart.comes`,
## the same names as its entrance's), its light goes back to the props round it (`lent_in`), the ground
## breaks (`breaks_in`), takes it and closes over it.
##
## It is drawn only (`gameplay/feel/burials.gd`): the body is dead and out of the game the moment it
## dies, as any is. The simulation reads `keeps_clear` alone, so nothing it leaves lies in its grave.

## How far from where it fell what it leaves lands (px), clear of its grave.
@export var keeps_clear: float = 44.0


## What a part names a stage for is there until then.
func came(id: StringName, into: float) -> float:
	var one: EntranceStage = stage(id)
	return 1.0 - one.share(into) if one != null else 1.0


## It comes to rest before it goes.
func loosened(id: StringName, into: float) -> float:
	var one: EntranceStage = stage(id)
	return 1.0 - clampf(into / maxf(one.from, 0.001), 0.0, 1.0) if one != null else 1.0


func goes_down() -> bool:
	return true


func called() -> String:
	return "burial"


func problems(owner: String, known_cue: Callable = Callable()) -> PackedStringArray:
	var found: PackedStringArray = super.problems(owner, known_cue)
	if not (keeps_clear >= 0.0 and is_finite(keeps_clear)):
		found.append("%s: its burial keeps %s px clear; 0 or more" % [owner, keeps_clear])
	return found
