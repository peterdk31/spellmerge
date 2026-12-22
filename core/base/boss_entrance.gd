class_name BossEntrance
extends GroundPassage
## How a boss comes into its fight, as data (`EnemyBase.entrance`; null: it stands as the fight
## starts): it lies asleep where it will stand until a player comes `near`, then it comes for
## `seconds`, a stage at a time, and only then the fight starts: its intro, its bar and its music.
## Whoever wakes it, it comes to the end.
##
## The simulation knows only `near` and `seconds`: it is a spawn that waits
## (`Actor.wait_to_enter`, so until it stands nothing hurts, targets or touches it and it does
## nothing), woken by Flow (`BossEntrances`). What comes in which stage is the look's (`GroundPassage`).

## The spawn style's id of a body that comes so (`Actor.spawn_style`): no style of the registry's.
const STYLE: StringName = &"entrance"
## The least `near` is (px).
const MIN_NEAR: float = 32.0

## How near a player's body comes for it to wake (px, from feet to feet).
@export var near: float = 120.0


## How loose what came in the stage `id` is by now: 0 until it came, 1 as the entrance ends.
func loosened(id: StringName, into: float) -> float:
	var one: EntranceStage = stage(id)
	return clampf((into - one.to) / maxf(seconds - one.to, 0.001), 0.0, 1.0) if one != null else 1.0


func called() -> String:
	return "entrance"


func problems(owner: String, known_cue: Callable = Callable()) -> PackedStringArray:
	var found: PackedStringArray = super.problems(owner, known_cue)
	if not (near >= MIN_NEAR and is_finite(near)):
		found.append("%s: its entrance wakes at %s px; at least %s" % [owner, near, MIN_NEAR])
	return found
