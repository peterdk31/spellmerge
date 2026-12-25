class_name LieInWait
extends Resource
## Lying in wait for a foot (`AttackPlan.lies`; docs/milestones/mini-bosses.md, the Rake): the body falls flat toward the
## player who has trodden on it least, and lies there: shots fly over it, and only what strikes along the floor or comes
## down on it reaches it (`ProjectileManager.LAYER_LOW`). Any weight on it springs it: a foot, whoever's, or a hard enough
## push. Then its attack's one staff winds up, and strikes along the way it lies. Struck somebody, it laughs; struck
## nobody, it is dazed. Sprung by nothing, it gets up again. The body's `Ambush` carries it out.

## Seconds it takes to fall, the most it lies there, and what it takes to get up of itself.
@export_range(0.1, 5.0) var down_seconds: float = 0.6
@export_range(0.5, 30.0) var most_seconds: float = 3.0
@export_range(0.1, 5.0) var up_seconds: float = 0.5
## Where on it a foot springs it: from `treads_from` px from its own foot to `reach`, so many px either side of its
## shaft, and from `head_from` on either side of its head.
@export_range(0.0, 400.0) var treads_from: float = 16.0
@export_range(1.0, 400.0) var reach: float = 120.0
@export_range(1.0, 100.0) var shaft_half: float = 10.0
@export_range(0.0, 400.0) var head_from: float = 80.0
@export_range(1.0, 100.0) var head_half: float = 24.0
## A push at least this hard springs it (px a second before its weight: a bell's, a hammer's; not a sword's).
@export_range(1.0, 2000.0) var sprung_by: float = 155.0
## Where it is hit as it lies: a circle so far along it, so big.
@export var hit_at: float = 80.0
@export_range(1.0, 200.0) var hit_radius: float = 34.0
## Pixels a second it drags itself, head first, toward that player as it lies, and degrees a second it turns to it
## (0: it lies still).
@export_range(0.0, 200.0) var creeps: float = 0.0
@export_range(0.0, 360.0) var turns: float = 0.0
## One of its eyes opens for whoever comes this near its head as it lies (px; 0: for nobody).
@export_range(0.0, 400.0) var peeks_at: float = 0.0
## Seconds after its blow in which it is judged, how long it is dazed if that struck nobody, and what each hit takes
## from it then (`Combat.daze`).
@export_range(0.05, 1.0) var judged_after: float = 0.3
@export_range(0.0, 10.0) var miss_seconds: float = 2.0
@export_range(1.0, 4.0) var miss_takes: float = 1.0
## Seconds it laughs after a blow that struck.
@export_range(0.1, 10.0) var laugh_seconds: float = 1.0
## The moments (content/cues): it lies flat, something sprung it, its blow struck nobody, its blow struck, it gets up of
## itself.
@export var flat_cue: StringName = &""
@export var tread_cue: StringName = &""
@export var miss_cue: StringName = &""
@export var laugh_cue: StringName = &""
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
	for part: Array in [["down_seconds", down_seconds], ["most_seconds", most_seconds], ["up_seconds", up_seconds], ["judged_after", judged_after], ["laugh_seconds", laugh_seconds]]:
		if not is_finite(part[1]) or part[1] <= 0.0:
			found.append("%s is %s; above 0." % part)
	if treads_from >= reach or head_from > reach:
		found.append("treads_from %s and head_from %s are not within its reach %s." % [treads_from, head_from, reach])
	if miss_seconds < 0.0 or miss_takes < 1.0:
		found.append("miss_seconds %s (0 or more), miss_takes %s (1 or more)." % [miss_seconds, miss_takes])
	if hit_at <= 0.0 or hit_at > reach:
		found.append("hit_at %s is not within its reach %s." % [hit_at, reach])
	if turns > 0.0 and creeps <= 0.0:
		found.append("it turns (%s) but does not creep." % turns)
	return found
