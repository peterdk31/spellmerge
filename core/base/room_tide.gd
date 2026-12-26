@tool
class_name RoomTide
extends Resource
## A room's tide (the beach, docs/milestones/third-place.md, BJ1; `RoomBase.tide`): the sea lies along
## one side of the room and every so often a wave runs in over the floor. Foam runs up first and shows
## how far the wave will come; `warn` seconds later the wave follows, pushes whoever it meets inland,
## takes the shots it meets off the floor and leaves the floor touched by its `element`. The tide area
## (gameplay/tide) plays it; nothing here is one biome's.
##
## A wave is cut into lanes `CELL` wide, each running straight in from the sea's edge to its own reach
## (`reach`, less up to `wobble`) or to the first wall in its way.

## The side of the room (as its scene is drawn; a mirrored room's sea is mirrored with it) the sea is on.
enum Shore { LEFT, TOP, RIGHT, BOTTOM }

## A lane's width and a row's depth, in pixels: a cover cell, so a wave wets whole cells.
const CELL: int = CoverLayout.CELL
## The least a wave outruns the bodies it pushes, in pixels a second: it always passes them.
const MIN_LEAD: float = 40.0
## Seconds a wave's last water takes to thin on the sand as drawn: the next foam never comes sooner.
const LEAVE: float = 1.4

@export var side: Shore = Shore.LEFT
## How far inside the room's side the sea ends and the floor begins, in pixels (whole cells).
@export_range(0.0, 1024.0, 16.0) var edge: float = 0.0
## How far in from there the longest lanes run, in pixels, and how much shorter the shortest are.
@export_range(16.0, 2048.0, 16.0) var reach: float = 256.0
@export_range(0.0, 512.0, 1.0) var wobble: float = 32.0
## The coast's own line: how much further in than `reach` the lanes run (below 0: less far), at places spread
## evenly along the shore from its first end as the scene is drawn (left, or top), straight between them. A cove
## carries the wave in at its middle and leaves its arms dry. Empty: a straight shore.
@export var coast: PackedFloat32Array = PackedFloat32Array()
## Seconds from one wave's end to the next one's foam, and how much sooner or later that may be.
@export_range(1.0, 600.0, 0.5) var every: float = 20.0
@export_range(0.0, 60.0, 0.5) var spread: float = 2.0
## Seconds from the foam's start to the wave's.
@export_range(0.5, 10.0, 0.1) var warn: float = 2.0
## How fast the wave comes in, how deep it is (from its front back), and how fast a body of mass 1 is
## carried while it is in it: pixels, pixels a second.
@export_range(60.0, 1000.0, 5.0) var speed: float = 260.0
@export_range(16.0, 128.0, 4.0) var depth: float = 48.0
@export_range(0.0, 600.0, 5.0) var push: float = 180.0
## What it leaves the floor touched by, as a spell of that element does (empty: nothing).
@export var element: StringName = &"water"
## The state it puts each prop it comes over into, of those that have one of that name (empty: it leaves them be).
@export var flattens: StringName = &""
## Seconds after the wave breaks that the floor begins to let that go again, the farthest in first, the
## sea drawing back (0: as long as the element's own lasts). Every row must have let go before the next foam.
@export_range(0.0, 60.0, 0.5) var stands: float = 7.0


## Seconds a wave takes to run `far` pixels in and be past it.
func seconds_past(far: float) -> float:
	return (far + depth) / speed


## How much further in than `reach` a lane runs at `share` of the way along the shore (0 to 1, as the scene is drawn).
func coast_at(share: float) -> float:
	if coast.is_empty():
		return 0.0
	var place: float = clampf(share, 0.0, 1.0) * float(coast.size() - 1)
	var before: int = mini(int(place), coast.size() - 1)
	var after: int = mini(before + 1, coast.size() - 1)
	return coast[before] + (coast[after] - coast[before]) * (place - float(before))


## The farthest any lane may run.
func longest() -> float:
	var most: float = 0.0
	for at in coast.size():
		most = coast[at] if at == 0 else maxf(most, coast[at])
	return reach + most


## What is wrong with it, one line each after `owner` (empty when it is fine).
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	if edge < 0.0 or not is_zero_approx(fmod(edge, float(CELL))):
		found.append("%s: its tide's edge is %s; 0 or more, in whole cells of %d." % [owner, edge, CELL])
	if reach < float(CELL) or wobble < 0.0 or wobble >= reach:
		found.append("%s: its tide reaches %s less up to %s; at least a cell, the wobble under it." % [owner, reach, wobble])
	if not (every > 0.0) or spread < 0.0 or every - spread < LEAVE or not (warn > 0.0):
		found.append("%s: its tide comes every %s s, give or take %s, warned %s s before; at least %s s between two, the warning above 0." % [owner, every, spread, warn, LEAVE])
	for further in coast:
		if not is_finite(further) or reach + further < wobble:
			found.append("%s: its tide's coast is %s at a place; a number, and no lane may end in the sea." % [owner, further])
	if stands < 0.0 or (stands > 0.0 and stands + seconds_past(longest()) > every - spread):
		found.append("%s: what its tide leaves stands %s s; 0 or more, and gone before the next foam." % [owner, stands])
	if not (depth > 0.0) or push < 0.0 or speed < push + MIN_LEAD:
		found.append("%s: its wave is %s deep at %s px a second pushing at %s; it must outrun what it pushes by %s." % [owner, depth, speed, push, MIN_LEAD])
	return found
