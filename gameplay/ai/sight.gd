class_name AISight
extends RefCounted
## What an AI sees of walls (owner, 2026-11-01: "handle walls better ... also useful for
## enemies"): shared by the enemy AI (`ai.gd`) and the test bots (`bench/bots/bot.gd`), so every
## AI reads walls one way. It asks the projectile manager's wall grid, which holds the room's
## walls and every live solid shot (a Wall card's, whoever cast it): the same grid shots stop on,
## so "clear" means a shot along the line would get through. A walk also asks of the ground of the
## bodies that cannot move (a pillar's footprint; boss plan OB14, decision 36: `walk_clear`), so
## the ways round (`detour`, `cover`) go round a blocking prop as round a wall. Two checks are kept
## apart (hub rework HR-H2, docs/milestones/hub-rework.md, "Holes" 6): **walking** sees a room's
## holes as it sees a prop's ground (`walk_clear`, `detour`, the run-up), so an AI walks round a
## crack; **the line of fire and cover** do not (`line_clear`, `ground_clear`, `shot_clear`, and
## `cover`'s wall), so it shoots across a crack and never hides behind one. The line of fire
## (`fire_clear`) also minds a prop's hit shape, which a shot stops on: a pillar's foot, a little higher
## than its ground (`PropBase.hurt_rect`), so a shot past its shaft is clear. **What stops feet and not
## shots** (a pond, a low wall, a fence, a cut hedge: a prop's state that is not `hittable`,
## `Footprint.low`) holds up a walk alone: it is in no line of fire and is no cover. **Wells** (a black hole,
## docs/milestones/black-hole-carrier.md BH6: the projectile manager's `well_core`, `well_reach`)
## are seen by the line of fire and the walk: a shot is not clear through a well's core and the inner
## part of its pull (`wells_clear`: it would be bent in and eaten, whoever's shot it is), and a body
## keeps out of the same circle (`in_well`, `well_along`: its pull there drags a foe in faster than it
## walks out, and its core crushes anyone). **Hazards** (the lasting spells on the floor that would
## hurt a body: a rune, a pool, a wall; `ProjectileManager.hazards_hurting`) are seen by the walk
## alone: a body keeps out of each one's radius round its middle or a wall's row (`in_hazard`,
## `hazard_along`; a brain asks only the ones near, `in_hazard_near`, `hazard_along_near`: in C++ when
## the module is loaded, `ShotKernel.hazard_in_near`, `hazard_along_near`, `hazards_along`). Static, nothing allocated
## per call.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

## The eight ways a detour is probed, clockwise from right.
const DIRECTIONS: Array[Vector2] = [
	Vector2(1, 0), Vector2(0.70710678, 0.70710678), Vector2(0, 1), Vector2(-0.70710678, 0.70710678),
	Vector2(-1, 0), Vector2(-0.70710678, -0.70710678), Vector2(0, -1), Vector2(0.70710678, -0.70710678)]
## A probe end the goal is in view from beats any end it is not, whatever the distance.
const IN_VIEW_BONUS: float = 100000.0
## How many probes out a flank looks (`flank`): its probe, then twice it.
const FLANK_REACH: int = 2
## The run-up (boss plan OB14): the ways round its target a start is looked for along, and how far
## clear of the wall behind it the body stands there (pixels past its own radius).
const RUN_UP_WAYS: int = 16
const RUN_UP_MARGIN: float = 4.0
## A run-up's start is no farther from the target than this share of the move's reach, so the
## target is met well inside the run (the rest of it carries on past).
const RUN_UP_NEAR: float = 0.7
## Each pixel walked to a start costs this many pixels of run: a nearer start that runs a little
## shorter is the better one.
const RUN_UP_WALK_COST: float = 0.5
## A well's keep-out circle: its core plus this share of the way from its core to the edge of its pull
## (a black hole's pull falls in a straight line from its core to a sixth of it at its edge, H2: inside
## about this a pulled body walking straight out does not get away, and a shot passing is bent in).
## A first guess, tuned in the owner's playtest (BH7).
const WELL_KEEP_SHARE: float = 0.6


## True when no wall (room or spell) lies between `from` and `to`. Without a projectile manager
## nothing blocks.
static func line_clear(projectiles: ProjectilesScript, from: Vector2, to: Vector2) -> bool:
	return projectiles == null or projectiles.grid().line_clear(from, to)


## True when a shot from `from` to `to` (body to body) would get there: no wall (room or spell) and
## no prop's hit shape (a crate, a pillar's foot, `PropBase.hurt_rect`: a shot is spent on it) within
## `width` of the line (its shot's hit width either side) before the shot meets its target, `short`
## pixels before `to` (the target's reach plus `width`: a wizard hugging a pillar is still hit by a
## shot from its open side). What an AI's line of fire asks before an aimed cast. Without a
## projectile manager nothing blocks.
static func fire_clear(projectiles: ProjectilesScript, from: Vector2, to: Vector2, width: float = 0.0, short: float = 0.0) -> bool:
	if projectiles == null:
		return true
	var length: float = from.distance_to(to)
	var end: Vector2 = to
	if short > 0.0 and length > 0.0:
		end = from + (to - from) * maxf(1.0 - short / length, 0.0)
	return projectiles.line_clear(from, end) and projectiles.props_clear(from, end, width) and wells_clear(projectiles, from, end, width)


## How far round well `well`'s middle a body or a shot is kept out (`WELL_KEEP_SHARE`); 0 for a well
## not open.
static func well_keep(projectiles: ProjectilesScript, well: int) -> float:
	var core: float = projectiles.well_core(well)
	return core + maxf(projectiles.well_reach(well) - core, 0.0) * WELL_KEEP_SHARE


## True when no open well's keep-out circle (`well_keep`) lies within `width` of the segment from
## `from` to `to`: a shot along it is not bent into a black hole and eaten. Wells in row order;
## nothing walked while none is open.
static func wells_clear(projectiles: ProjectilesScript, from: Vector2, to: Vector2, width: float = 0.0) -> bool:
	if projectiles == null or projectiles.well_count() == 0:
		return true
	for well in projectiles.well_rows():
		if not projectiles.well_open(well):
			continue
		var keep: float = well_keep(projectiles, well) + width
		if _segment_distance_squared(projectiles.well_position(well), from, to) < keep * keep:
			return false
	return true


## The open well whose keep-out circle (`well_keep`) a body of `radius` at `at` overlaps, the nearest
## middle first (the lowest row on a tie); -1 for none.
static func in_well(projectiles: ProjectilesScript, at: Vector2, radius: float) -> int:
	if projectiles == null or projectiles.well_count() == 0:
		return -1
	var best: int = -1
	var best_far: float = INF
	for well in projectiles.well_rows():
		if not projectiles.well_open(well):
			continue
		var keep: float = well_keep(projectiles, well) + radius
		var far: float = projectiles.well_position(well).distance_squared_to(at)
		if far < keep * keep and far < best_far:
			best = well
			best_far = far
	return best


## True when a body of `radius` walking from `from` to `to` would come into an open well's keep-out
## circle it is not already in (one it stands in is walked out of, `in_well`).
static func well_along(projectiles: ProjectilesScript, from: Vector2, to: Vector2, radius: float) -> bool:
	if projectiles == null or projectiles.well_count() == 0:
		return false
	for well in projectiles.well_rows():
		if not projectiles.well_open(well):
			continue
		var keep: float = well_keep(projectiles, well) + radius
		var middle: Vector2 = projectiles.well_position(well)
		if middle.distance_squared_to(from) < keep * keep:
			continue
		if _segment_distance_squared(middle, from, to) < keep * keep:
			return true
	return false


## How far past its own reach a hazard is kept out of (`hazard_keep`): a body steers round its edge,
## not along it.
const HAZARD_MARGIN: float = 4.0


## How far round hazard `slot`'s core (its middle, or a wall's row: `hazard_core`) a body's middle is
## kept out: its radius and HAZARD_MARGIN (the body's own radius is added by the asker).
static func hazard_keep(projectiles: ProjectilesScript, slot: int) -> float:
	return projectiles.hazard_radius(slot) + HAZARD_MARGIN


## The point of hazard `slot`'s core nearest `at`: its middle, or for a wall the nearest point of its
## row (`ProjectileManager.hazard_half`).
static func hazard_core(projectiles: ProjectilesScript, slot: int, at: Vector2) -> Vector2:
	return _core_point(projectiles.hazard_position(slot), projectiles.hazard_half(slot), at)


## The squared distance from `at` to the core of a hazard at `middle` with half row `half`.
static func _core_distance_squared(middle: Vector2, half: Vector2, at: Vector2) -> float:
	return _core_point(middle, half, at).distance_squared_to(at)


## The point of the segment from `middle - half` to `middle + half` nearest `at`.
static func _core_point(middle: Vector2, half: Vector2, at: Vector2) -> Vector2:
	if half == Vector2.ZERO:
		return middle
	var way: Vector2 = half * 2.0
	var along: float = clampf((at - (middle - half)).dot(way) / way.length_squared(), 0.0, 1.0)
	return middle - half + way * along


## The hazard of the `count` in `slots` (a brain's `hazards_hurting`) whose keep-out (`hazard_keep`) a
## body of `radius` at `at` overlaps with its core nearest (the first of them on a tie); -1 for none.
static func in_hazard(projectiles: ProjectilesScript, slots: PackedInt32Array, count: int, at: Vector2, radius: float) -> int:
	var best: int = -1
	var best_far: float = INF
	for n in count:
		var slot: int = slots[n]
		var keep: float = hazard_keep(projectiles, slot) + radius
		var far: float = hazard_core(projectiles, slot, at).distance_squared_to(at)
		if far < keep * keep and far < best_far:
			best_far = far
			best = slot
	return best


## True when a body of `radius` walking from `from` to `to` would come into the keep-out of one of the
## `count` hazards in `slots` it is not already in (one it stands in is walked out of, `in_hazard`). In
## C++ when the module is loaded (`ShotKernel.hazards_along`, native/src/hazards_near.cpp: a way's
## look-ahead asks it of every cell it may walk to), else, or when it refuses, `_gd_hazard_along`.
static func hazard_along(projectiles: ProjectilesScript, slots: PackedInt32Array, count: int, from: Vector2, to: Vector2, radius: float) -> bool:
	if count <= 0:
		return false
	var kernel: Object = projectiles.hazard_kernel()
	if kernel != null:
		var along: int = kernel.call(&"hazards_along", projectiles, slots, count, from, to, radius, HAZARD_MARGIN)
		if along != ProjectilesScript.HAZARDS_REFUSED:
			return along != 0
	return _gd_hazard_along(projectiles, slots, count, from, to, radius)


## `hazard_along` in GDScript: the reference `ShotKernel.hazards_along` mirrors line by line, and the
## fallback.
static func _gd_hazard_along(projectiles: ProjectilesScript, slots: PackedInt32Array, count: int, from: Vector2, to: Vector2, radius: float) -> bool:
	for n in count:
		var slot: int = slots[n]
		var keep: float = hazard_keep(projectiles, slot) + radius
		var keep_squared: float = keep * keep
		var middle: Vector2 = projectiles.hazard_position(slot)
		var half: Vector2 = projectiles.hazard_half(slot)
		# Far from both ends past the whole hazard and the walk's length: not near it (the cheap test first).
		var far: float = keep + absf(half.x) + absf(half.y) + from.distance_to(to)
		if middle.distance_squared_to(from) > far * far:
			continue
		if _core_distance_squared(middle, half, from) < keep_squared:
			continue
		if _segments_distance_squared(middle - half, middle + half, from, to) < keep_squared:
			return true
	return false


## `in_hazard` of the hazards that would hurt `hurts` (a registered target) near `at`: those that
## may reach a body of `radius` there (`ProjectileManager.hazards_hurting_in`, read into `scratch`),
## so it answers as `in_hazard` of its whole `hazards_hurting` does, looking only at those near. In
## C++ when the module is loaded (`ShotKernel.hazard_in_near`, native/src/hazards_near.cpp; the owner,
## 2026-12-17), which leaves `scratch` as it was; else, or when it refuses, `_gd_in_hazard_near`.
static func in_hazard_near(projectiles: ProjectilesScript, hurts: Object, scratch: PackedInt32Array, at: Vector2, radius: float) -> int:
	var kernel: Object = projectiles.hazard_kernel()
	if kernel != null:
		var found: int = kernel.call(&"hazard_in_near", projectiles, hurts, at, radius, HAZARD_MARGIN)
		if found != ProjectilesScript.HAZARDS_REFUSED:
			return found
	return _gd_in_hazard_near(projectiles, hurts, scratch, at, radius)


## `in_hazard_near` in GDScript: the reference `ShotKernel.hazard_in_near` mirrors line by line (with
## `hazards_hurting_in`, its grid's `rows_in` and `_hazard_hurts`), and the fallback.
static func _gd_in_hazard_near(projectiles: ProjectilesScript, hurts: Object, scratch: PackedInt32Array, at: Vector2, radius: float) -> int:
	var count: int = projectiles.hazards_hurting_in(hurts, scratch, Rect2(at, Vector2.ZERO).grow(radius + HAZARD_MARGIN))
	return in_hazard(projectiles, scratch, count, at, radius) if count > 0 else -1


## `hazard_along` of the hazards that would hurt `hurts` near the walk from `from` to `to`, as
## `in_hazard_near` is of a spot; in C++ as it is (`ShotKernel.hazard_along_near`), else, or when it
## refuses, `_gd_hazard_along_near`.
static func hazard_along_near(projectiles: ProjectilesScript, hurts: Object, scratch: PackedInt32Array, from: Vector2, to: Vector2, radius: float) -> bool:
	var kernel: Object = projectiles.hazard_kernel()
	if kernel != null:
		var along: int = kernel.call(&"hazard_along_near", projectiles, hurts, from, to, radius, HAZARD_MARGIN)
		if along != ProjectilesScript.HAZARDS_REFUSED:
			return along != 0
	return _gd_hazard_along_near(projectiles, hurts, scratch, from, to, radius)


## `hazard_along_near` in GDScript: the reference `ShotKernel.hazard_along_near` mirrors, and the
## fallback.
static func _gd_hazard_along_near(projectiles: ProjectilesScript, hurts: Object, scratch: PackedInt32Array, from: Vector2, to: Vector2, radius: float) -> bool:
	var count: int = projectiles.hazards_hurting_in(hurts, scratch, Rect2(from, Vector2.ZERO).expand(to).grow(radius + HAZARD_MARGIN))
	return count > 0 and _gd_hazard_along(projectiles, scratch, count, from, to, radius)


## The squared distance between the segment `a0`-`a1` and the segment `b0`-`b1` (0 where they cross).
static func _segments_distance_squared(a0: Vector2, a1: Vector2, b0: Vector2, b1: Vector2) -> float:
	var a: Vector2 = a1 - a0
	var b: Vector2 = b1 - b0
	var d0: float = a.cross(b0 - a0)
	var d1: float = a.cross(b1 - a0)
	var d2: float = b.cross(a0 - b0)
	var d3: float = b.cross(a1 - b0)
	if ((d0 > 0.0 and d1 < 0.0) or (d0 < 0.0 and d1 > 0.0)) and ((d2 > 0.0 and d3 < 0.0) or (d2 < 0.0 and d3 > 0.0)):
		return 0.0
	return minf(minf(_segment_distance_squared(a0, b0, b1), _segment_distance_squared(a1, b0, b1)), minf(_segment_distance_squared(b0, a0, a1), _segment_distance_squared(b1, a0, a1)))


## The squared distance from `point` to the segment from `from` to `to`.
static func _segment_distance_squared(point: Vector2, from: Vector2, to: Vector2) -> float:
	var way: Vector2 = to - from
	var length_squared: float = way.length_squared()
	if length_squared <= 0.0:
		return point.distance_squared_to(from)
	var along: float = clampf((point - from).dot(way) / length_squared, 0.0, 1.0)
	return point.distance_squared_to(from + way * along)


## True when no ground of a body that cannot move and that shots stop at (a pillar's footprint, not a
## pond's) lies between `from` and `to`: a body's feet to another's. A `low` line, of a cast
## that keeps to the floor (`CastSense.keeps_low`), minds a pond's too. Without a projectile manager nothing blocks.
static func ground_clear(projectiles: ProjectilesScript, from: Vector2, to: Vector2, low: bool = false) -> bool:
	return projectiles == null or projectiles.grid().ground_clear(from, to, low)


## True when a body could walk from `from` to `to` in a line: no wall (room or spell), no ground
## of a body that cannot move and no hole (HR-H2) on it. A body that `hovers` (`Actor.hovers`) goes over
## the ground of bodies: here and in every walking check below; a line of fire never asks it.
static func walk_clear(projectiles: ProjectilesScript, from: Vector2, to: Vector2, hovers: bool = false) -> bool:
	return projectiles == null or (projectiles.grid().line_clear(from, to) and projectiles.grid().walk_clear(from, to, hovers))


## True when a body of `radius` could stand at `at`: inside the room, clear of every wall, the
## ground of a body that cannot move, and every hole. Without a projectile manager anywhere is.
static func stand_clear(projectiles: ProjectilesScript, at: Vector2, radius: float, hovers: bool = false) -> bool:
	return projectiles == null or not projectiles.grid().circle_blocked(at, radius, true, false, hovers)


## True when a walk's feet from `from` to `to` meet no ground of a body that cannot move and no hole
## (HR-H2), walls aside: `ground_clear` for walking.
static func feet_clear(projectiles: ProjectilesScript, from: Vector2, to: Vector2, hovers: bool = false) -> bool:
	return projectiles == null or projectiles.grid().walk_clear(from, to, hovers)


## True when nothing a shot would stop at lies from `from` to `to`: no wall and no blocking body's
## ground (`ground_clear`); a hole and what shots pass over are no cover (HR-H2). What `cover` looks for between an end and the threat.
static func shot_clear(projectiles: ProjectilesScript, from: Vector2, to: Vector2) -> bool:
	return projectiles == null or (projectiles.grid().line_clear(from, to) and projectiles.grid().ground_clear(from, to))


## How far a body of `radius` at `from` could run along `way` before its rim meets a wall or a
## blocking body's ground, at most `most` (pixels; `most` with no projectile manager): a move's
## line (boss plan OB14, the run-up).
static func run_along(projectiles: ProjectilesScript, from: Vector2, way: Vector2, most: float, radius: float, hovers: bool = false) -> float:
	if projectiles == null:
		return most
	return clampf(projectiles.grid().clear_run(from, way, most + radius, hovers) - radius, 0.0, most)


## Where a body of `radius` at `from` should stand to run a move `reach` long at `target` (boss
## plan OB14, the run-up: "a wall's foot facing the open room"): of RUN_UP_WAYS ways round the
## target, the start back along each, at the foot of what stands behind it but no farther than
## RUN_UP_NEAR of the reach, where the body can stand; scored by how long the run from there through
## the target goes (`run_along`, at most `reach`) less RUN_UP_WALK_COST for each pixel walked to it,
## a start it could not walk to in a line costing it twice. Vector2.INF when none can be stood on
## (or with no projectile manager).
static func run_up_spot(projectiles: ProjectilesScript, from: Vector2, target: Vector2, reach: float, radius: float, hovers: bool = false) -> Vector2:
	if projectiles == null or reach <= 0.0:
		return Vector2.INF
	var best: Vector2 = Vector2.INF
	var best_score: float = -INF
	for k in RUN_UP_WAYS:
		var way: Vector2 = DMath.from_angle(float(k) * TAU / float(RUN_UP_WAYS))
		var back: float = minf(projectiles.grid().clear_run(target, way, reach, hovers) - radius - RUN_UP_MARGIN, reach * RUN_UP_NEAR)
		if back <= radius:
			continue
		var spot: Vector2 = target + way * back
		if projectiles.grid().circle_blocked(spot, radius, true, false, hovers):
			continue
		var run: float = minf(back + run_along(projectiles, target, -way, reach, radius, hovers), reach)
		var walk: float = from.distance_to(spot)
		if not walk_clear(projectiles, from, spot, hovers):
			walk *= 2.0
		var score: float = run - walk * RUN_UP_WALK_COST
		if score > best_score:
			best_score = score
			best = spot
	return best


## The way (unit length) to walk round a wall (or a blocking body's ground) between `from` and
## `goal`: of the eight ways whose first `probe` pixels can be walked (`walk_clear`), one from whose
## end `goal` can be walked to in a line, the nearest to `goal`;
## else the free one ending nearest `goal`; straight at `goal` when none is free or there is no
## projectile manager.
static func detour(projectiles: ProjectilesScript, from: Vector2, goal: Vector2, probe: float, hovers: bool = false) -> Vector2:
	var straight: Vector2 = (goal - from).normalized()
	if projectiles == null:
		return straight
	var best: Vector2 = straight
	var best_score: float = INF
	for way: Vector2 in DIRECTIONS:
		var end: Vector2 = from + way * probe
		if not walk_clear(projectiles, from, end, hovers):
			continue
		var score: float = end.distance_to(goal)
		if walk_clear(projectiles, end, goal, hovers):
			score -= IN_VIEW_BONUS
		if score < best_score:
			best_score = score
			best = way
	return best


## The way (unit length) to a place its target can be shot from: of the eight ways whose first
## `probe` pixels can be walked, one from whose end a shot `width` either side would reach `aim` (the
## target's body, `short` of it; `fire_clear`, from the end's body, `eye` above its feet) and no blocking body's
## ground lies on to `goal` (the target's feet; `ground_clear`, `low` as there), as the brain's line of fire asks;
## the end whose distance to `aim` is nearest its own now (a step round, not a walk past the prop
## into the target). With none, the same `FLANK_REACH` times as far (a wizard right behind a pillar
## is hidden in a wide shadow); ZERO when none is near, or with no projectile manager.
static func flank(projectiles: ProjectilesScript, from: Vector2, goal: Vector2, aim: Vector2, eye: Vector2, probe: float, width: float = 0.0, short: float = 0.0, hovers: bool = false, low: bool = false) -> Vector2:
	if projectiles == null:
		return Vector2.ZERO
	var now: float = (from + eye).distance_to(aim)
	for ring in FLANK_REACH:
		var length: float = probe * float(ring + 1)
		var best: Vector2 = Vector2.ZERO
		var best_change: float = INF
		for way: Vector2 in DIRECTIONS:
			var end: Vector2 = from + way * length
			if not walk_clear(projectiles, from, end, hovers) or not ground_clear(projectiles, end, goal, low) or not fire_clear(projectiles, end + eye, aim, width, short):
				continue
			var change: float = absf((end + eye).distance_to(aim) - now)
			if change < best_change:
				best_change = change
				best = way
		if best != Vector2.ZERO:
			return best
	return Vector2.ZERO


## The way (unit length) to cover from `threat`: of the eight ways whose first `probe` pixels can
## be walked, one whose end has a wall (any wall: a room's, a Wall card's, whoever cast it; or a
## blocking body's ground, a pillar) between it and `threat`, the end farthest from `threat`; ZERO when no such end is near, or with no
## projectile manager. It asks nothing about what the wall is or who made it.
static func cover(projectiles: ProjectilesScript, from: Vector2, threat: Vector2, probe: float, hovers: bool = false) -> Vector2:
	if projectiles == null:
		return Vector2.ZERO
	var best: Vector2 = Vector2.ZERO
	var best_distance: float = -1.0
	for way: Vector2 in DIRECTIONS:
		var end: Vector2 = from + way * probe
		if not walk_clear(projectiles, from, end, hovers) or shot_clear(projectiles, end, threat):
			continue
		var distance: float = end.distance_squared_to(threat)
		if distance > best_distance:
			best_distance = distance
			best = way
	return best
