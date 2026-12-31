class_name JourneyWalk
extends RefCounted
## The way walked: the party's staffs hop along the road from the place they won to the next one's gate, each in its own
## gait, and the place wakes as they come (docs/milestones/journey-map.md, "The walk"). It only moves a `JourneyView`;
## time comes in by `step`. Of the picture alone: it is no part of the game's state.
##
##     var walk := JourneyWalk.new(view, from, to)
##     walk.step(delta)      # each frame, until `is_done()`
##     walk.hurry()          # somebody pressed A

## Staff `index` set its foot down after a hop; the party stopped with a bump; the place began to wake.
signal stepped(index: int)
signal bumped()
signal woke()

## Seconds: standing before the first hop, the walk itself (by its length, between these), what is left to look at the
## whole after it, the waking, and the whole of a saved run's (nobody walks).
const LOOK_TIME: float = 0.5
const WALK_LEAST: float = 2.2
const WALK_MOST: float = 3.0
const WALK_SPEED: float = 95.0
const REST_TIME: float = 2.3
const WAKE_TIME: float = 1.9
const STAND_TIME: float = 1.8
## The share of that in which the picture draws back a little.
const SETTLE_BACK: float = 0.7
## How many times faster it goes once hurried.
const HURRY: float = 5.0
## The waking begins as the first staff has gone this share of the way.
const WAKE_AT: float = 0.6
const NAME_TIME: float = 0.6
## Px between two staffs on the road, and from the place's gate to the last of them as they stand there.
const APART: float = 29.0
const PAST_GATE: float = 18.0
## How close the picture goes with them; and, in seconds after the last of them stopped, when it begins to draw back (their
## arrival is seen from near) and how long that takes. The place's name is written as it does.
const CLOSE: float = 1.7
const BACK_AFTER: float = 0.4
const BACK_TIME: float = 1.2
const BUMP_TIME: float = 0.45

## The four gaits, by a staff's place in the row from the front: how late it starts and how much earlier than the walk's
## end it stops (seconds), a hop's length and height (px), and how it spreads its way over its time (an ease's power).
## The front one is steady; the second takes quick little hops; the third stops to look round; the last oversleeps,
## then comes in great bounds and runs into the others.
const LATE: Array[float] = [0.0, 0.1, 0.22, 0.75]
const EARLY: Array[float] = [0.35, 0.25, 0.1, 0.0]
const HOP: Array[float] = [21.0, 13.0, 18.0, 30.0]
const HIGH: Array[float] = [11.0, 6.0, 9.0, 19.0]
const EASE: Array[float] = [1.0, 1.0, 1.0, 1.5]
const DAWDLES: int = 2
const SLEEPS: int = 3
## When the one that dawdles stands and looks round (shares of its own time).
const DAWDLE_FROM: float = 0.38
const DAWDLE_TO: float = 0.6

var view: JourneyView = null

var _from: PackedFloat32Array = PackedFloat32Array()
var _to: PackedFloat32Array = PackedFloat32Array()
## Where each stands before its first step (off the road at the hub).
var _stood: PackedVector2Array = PackedVector2Array()
var _hops: PackedInt32Array = PackedInt32Array()
var _landed: PackedInt32Array = PackedInt32Array()
var _walk_time: float = 0.0
var _time: float = 0.0
var _rate: float = 1.0
var _walks: bool = false
var _has_bumped: bool = false
var _has_woken: bool = false


## The party of `view.staffs` goes from stretch `from` (`JourneyRoad.HUB`: a new run) to stretch `to`; the same one
## twice: it stands there (a saved run gone on with).
func _init(of: JourneyView, from: int, to: int) -> void:
	view = of
	_walks = from != to
	var road: JourneyRoad = view.road
	view.here = to
	view.awake.resize(road.places.size())
	view.beaten.resize(road.places.size())
	for at in road.places.size():
		view.awake[at] = 1.0 if at <= from else 0.0
		view.beaten[at] = 1 if at < to else 0
	var rear: float = road.places[to].from + PAST_GATE
	for index in view.staffs.size():
		var behind: float = float(view.staffs.size() - 1 - index)
		_to.append(rear + behind * APART)
		var start: float = _to[index]
		if _walks and from != JourneyRoad.HUB:
			start = maxf(road.places[from].boss + APART * 1.2 + behind * APART, 0.0) if road.places[from].boss >= 0.0 else road.places[from].from
		elif _walks:
			start = road.places[from].from + 10.0
		start = minf(start, _to[index])
		_from.append(start)
		_stood.append(road.hub_spots[index % road.hub_spots.size()] if _walks and from == JourneyRoad.HUB else road.at(start))
		_hops.append(maxi(roundi((_to[index] - start) / HOP[index % HOP.size()]), 1) if _walks else 0)
		_landed.append(0)
	_walk_time = clampf((_to[0] - _from[0]) / WALK_SPEED, WALK_LEAST, WALK_MOST) if _walks and not _to.is_empty() else 0.0
	_has_bumped = not _walks
	_has_woken = not _walks
	_place(0.0)


## Seconds the whole of it takes, unhurried.
func length() -> float:
	return LOOK_TIME + _walk_time + REST_TIME if _walks else STAND_TIME


func is_done() -> bool:
	return _time >= length()


## What of the picture moves now: the party on its way, all of it as it draws back, or but its small life.
func picture() -> TreeLater.Picture:
	if not _walks:
		return TreeLater.Picture.SWEEPS if _time < SETTLE_BACK * STAND_TIME else TreeLater.Picture.STANDS
	var after: float = _time - LOOK_TIME - _walk_time
	if is_done() or after >= BACK_AFTER + BACK_TIME:
		return TreeLater.Picture.STANDS
	return TreeLater.Picture.SWEEPS if after >= BACK_AFTER else TreeLater.Picture.MOVES


func is_hurried() -> bool:
	return _rate > 1.0


## Somebody wants to get on: the rest goes by quickly, none of it left out.
func hurry() -> void:
	_rate = HURRY


## `delta` seconds of the picture on.
func step(delta: float) -> void:
	view.time += delta
	var gone: float = delta * _rate
	_time = minf(_time + gone, length())
	_place(gone)


func _place(gone: float) -> void:
	var road: JourneyRoad = view.road
	var into: float = _time - LOOK_TIME
	var share: float = clampf(into / _walk_time, 0.0, 1.0) if _walk_time > 0.0 else 1.0
	for index in view.staffs.size():
		_place_staff(index, into, gone)
	if not view.staffs.is_empty():
		view.walked = maxf(view.walked, minf(_reached(0, into), _to[0]))
	_wake(share, gone)
	_look_at()
	if not _has_bumped and into >= _walk_time:
		_has_bumped = true
		if view.staffs.size() > 1:
			bumped.emit()
	if _walks and road != null:
		view.named = clampf((into - _walk_time - BACK_AFTER - BACK_TIME * 0.4) / NAME_TIME, 0.0, 1.0)
	else:
		view.named = clampf(_time / NAME_TIME, 0.0, 1.0)


## How far on its way staff `index` is, 0 to 1, `into` seconds after the first step.
func _share_of(index: int, into: float) -> float:
	if not _walks:
		return 1.0
	var gait: int = index % LATE.size()
	var late: float = LATE[gait]
	var share: float = clampf((into - late) / maxf(_walk_time - EARLY[gait] - late, 0.1), 0.0, 1.0)
	if gait == DAWDLES:
		# It stands while it looks round, and has the rest of its time for all of its way.
		share = minf(share, DAWDLE_FROM) if share < DAWDLE_TO else DAWDLE_FROM + share - DAWDLE_TO
		share /= 1.0 - (DAWDLE_TO - DAWDLE_FROM)
	return pow(share, EASE[gait])


func _reached(index: int, into: float) -> float:
	return lerpf(_from[index], _to[index], _share_of(index, into))


func _place_staff(index: int, into: float, gone: float) -> void:
	var staff: JourneyView.Staff = view.staffs[index]
	var gait: int = index % LATE.size()
	var share: float = _share_of(index, into)
	var along: float = lerpf(_from[index], _to[index], share)
	var foot: Vector2 = view.road.at(along)
	# Off the hub's grass onto the road in its first hops.
	var onto: float = smoothstep(0.0, 0.45, share)
	staff.foot = _stood[index].lerp(foot, onto) if _walks else foot
	var hops: float = share * float(_hops[index])
	var phase: float = hops - floorf(hops)
	var moving: bool = share > 0.0 and share < 1.0 and not _is_dawdling(gait, into)
	staff.lift = HIGH[gait] * sin(PI * phase) if moving else 0.0
	# Flat as it lands and as it gathers itself, drawn out as it flies.
	staff.squash = (0.24 * maxf(cos(TAU * phase), 0.0) - 0.12 * maxf(-cos(TAU * phase), 0.0)) if moving else 0.05 * sin(view.time * 2.1 + float(index) * 1.7)
	var ahead: Vector2 = view.road.at(along + 6.0) - foot
	var way: float = signf(ahead.x) if absf(ahead.x) > 0.5 else 0.0
	staff.lean = way * 0.14 * sin(PI * phase) if moving else 0.0
	staff.look = Vector2i(int(way), 0 if absf(ahead.y) < absf(ahead.x) else int(signf(ahead.y))) if share < 1.0 and _walks else Vector2i(0, -1)
	_habits(staff, gait, index, into)
	if gone > 0.0 and floori(hops) > _landed[index]:
		_landed[index] = floori(hops)
		stepped.emit(index)
	_jolt(staff, index, into)


func _is_dawdling(gait: int, into: float) -> bool:
	if gait != DAWDLES:
		return false
	var share: float = clampf((into - LATE[gait]) / maxf(_walk_time - EARLY[gait] - LATE[gait], 0.1), 0.0, 1.0)
	return share > DAWDLE_FROM and share < DAWDLE_TO


## What makes each of them somebody: blinks, the sleeper's shut eyes before it starts, the one that looks round.
func _habits(staff: JourneyView.Staff, gait: int, index: int, into: float) -> void:
	var blink: float = fposmod(view.time + float(index) * 0.83, 2.6 + 0.37 * float(index))
	staff.lids = 1.0 if blink < 0.11 else 0.0
	if gait == SLEEPS and _walks and into < LATE[gait] - 0.25:
		staff.lids = 1.0
		staff.lean = 0.12 + 0.03 * sin(view.time * 3.0)
	if _is_dawdling(gait, into):
		staff.look = Vector2i(-1 if fposmod(into, 0.7) < 0.35 else 1, -1)


## The last one in runs into the others: the shove goes up the row, each less.
func _jolt(staff: JourneyView.Staff, index: int, into: float) -> void:
	if not _walks or view.staffs.size() < 2:
		return
	var rear: int = view.staffs.size() - 1
	var since: float = into - _walk_time - 0.05 * float(rear - index)
	if since < 0.0 or since > BUMP_TIME:
		return
	var way: float = signf(view.road.at(_to[index] + 6.0).x - view.road.at(_to[index]).x)
	var left: float = 1.0 - since / BUMP_TIME
	var much: float = left * left * sin(since * 26.0) / float(rear - index + 1)
	staff.lean += (-0.5 if index == rear else 0.4) * way * much
	staff.foot.x += way * 5.0 * much
	if since < BUMP_TIME * 0.6:
		staff.look = Vector2i(int(-way) if index != rear else int(way), 0)


## The place comes awake from its gate on, as they come near.
func _wake(share: float, gone: float) -> void:
	if not _walks:
		view.awake[view.here] = 1.0
		return
	if share < WAKE_AT:
		return
	if not _has_woken:
		_has_woken = true
		woke.emit()
	view.awake[view.here] = minf(view.awake[view.here] + gone / WAKE_TIME, 1.0)


## The picture close on the party, going with them, then drawn back to the whole of it.
func _look_at() -> void:
	var whole: Vector2 = JourneyRoad.SIZE * 0.5
	if not _walks or view.staffs.is_empty():
		view.zoom = lerpf(1.12, 1.0, smoothstep(0.0, SETTLE_BACK, _time / STAND_TIME))
		view.middle = whole
		return
	var party: Vector2 = Vector2.ZERO
	for staff in view.staffs:
		party += staff.foot
	party = party / float(view.staffs.size()) - Vector2(0.0, 30.0)
	var back: float = smoothstep(0.0, 1.0, clampf((_time - LOOK_TIME - _walk_time - BACK_AFTER) / BACK_TIME, 0.0, 1.0))
	view.zoom = lerpf(CLOSE, 1.0, back)
	var room: Vector2 = JourneyRoad.SIZE * 0.5 / view.zoom
	view.middle = party.lerp(whole, back).clamp(room, JourneyRoad.SIZE - room)
