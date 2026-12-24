class_name LieInWait
extends Resource
## Lying in wait for a foot (`AttackPlan.lies`; docs/milestones/mini-bosses.md, the Rake): the body falls flat along its
## aim, and lies there, seen but out of reach, until a foe treads on it. Then its attack's one staff winds up, and
## strikes along the way it lies. Struck nobody, it is dazed. Trodden on by nobody, it gets up again and has struck
## nothing. The body's `Ambush` carries it out.

## Seconds it takes to fall, the most it lies there, and what it takes to get up of itself.
@export_range(0.1, 5.0) var down_seconds: float = 0.6
@export_range(0.5, 30.0) var most_seconds: float = 5.0
@export_range(0.1, 5.0) var up_seconds: float = 0.5
## Where on it a foot springs it: from `treads_from` px from its own foot to `reach`, so many px either side of its
## shaft, and from `head_from` on either side of its head.
@export_range(0.0, 400.0) var treads_from: float = 16.0
@export_range(1.0, 400.0) var reach: float = 120.0
@export_range(1.0, 100.0) var shaft_half: float = 10.0
@export_range(0.0, 400.0) var head_from: float = 80.0
@export_range(1.0, 100.0) var head_half: float = 24.0
## Pixels a second it drags itself, head first, toward its target as it lies, and degrees a second it turns to it
## (0: it lies still).
@export_range(0.0, 200.0) var creeps: float = 0.0
@export_range(0.0, 360.0) var turns: float = 0.0
## Seconds after its blow in which it is judged, how long it is dazed if that struck nobody, and what each hit takes
## from it then (`Combat.daze`).
@export_range(0.05, 1.0) var judged_after: float = 0.3
@export_range(0.0, 10.0) var miss_seconds: float = 2.0
@export_range(1.0, 4.0) var miss_takes: float = 1.0
## The moments (content/cues): it lies flat, somebody trod on it, its blow struck nobody, it gets up of itself.
@export var flat_cue: StringName = &""
@export var tread_cue: StringName = &""
@export var miss_cue: StringName = &""
@export var up_cue: StringName = &""


## Whether `off`, a point from its own foot, lies on it as it lies along `way` (one unit long).
func holds(off: Vector2, way: Vector2) -> bool:
	var along: float = off.dot(way)
	if along < treads_from or along > reach:
		return false
	return absf(way.cross(off)) <= (head_half if along >= head_from else shaft_half)


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	for part: Array in [["down_seconds", down_seconds], ["most_seconds", most_seconds], ["up_seconds", up_seconds], ["judged_after", judged_after]]:
		if not is_finite(part[1]) or part[1] <= 0.0:
			found.append("%s is %s; above 0." % part)
	if treads_from >= reach or head_from > reach:
		found.append("treads_from %s and head_from %s are not within its reach %s." % [treads_from, head_from, reach])
	if miss_seconds < 0.0 or miss_takes < 1.0:
		found.append("miss_seconds %s (0 or more), miss_takes %s (1 or more)." % [miss_seconds, miss_takes])
	if turns > 0.0 and creeps <= 0.0:
		found.append("it turns (%s) but does not creep." % turns)
	return found
