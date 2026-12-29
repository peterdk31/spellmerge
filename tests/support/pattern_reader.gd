extends RefCounted
## What a player sees of the shots and beams in a room, and where one who reads them walks: for looking at
## a fight's patterns (tests/screenshots/shot_boss_patterns.gd, shot_boss_fight.gd). Each thing is reckoned
## to go on as it moved since the last look, so a shot that curves or turns back is misread, as by a person.
##
##     reader.look(boss.projectiles, boss.spells)          # once a tick
##     wizard_goal = reader.way_out(wizard, boss.place(), floor)   # every LOOK_EVERY ticks

const ActorsScript := preload("res://core/actors/actors.gd")
## How often it decides (ticks), how far ahead it reckons, in steps of so many ticks, the ways it weighs,
## the clearance it is content with (pixels), and how near the boss it likes to stand.
const LOOK_EVERY: int = 4
const AHEAD: int = 14
const STEP: int = 4
const WAYS: int = 16
const CLEAR: float = 16.0
const RANGE := Vector2(120.0, 170.0)

## This tick's shots of the wizards' foes (x, y, radius) by slot, and the live beams' (from, to, width) by row.
var shots: Dictionary[int, Vector3] = {}
var beams: Dictionary[int, PackedFloat32Array] = {}
## Where their lobs and the strikes their shots call come down, as their rings on the floor show: x, y, radius, and the ticks until then.
var marks: Array[Vector4] = []
## What stands in the way of a shot at the boss (where, and how far round it), for one who walks round it (`look_cover`).
var cover: Array[Vector3] = []
## Whose each mark is, and by row whose each live beam (actor ids).
var marks_of := PackedInt32Array()
var beams_of: Dictionary[int, int] = {}
const BLOCKED: float = 14.0
## The row a charge's lane is kept in among the beams, the ticks it is minded after its wind-up, and it now.
const LANE_ROW: int = -1
const LANE_LASTS: int = 60
## The row a strike's lane is kept in, and how long before it goes it is stepped out of (seconds).
const THRUST_ROW: int = -2
const THRUST_SEEN: float = 0.6
## What standing at the back of a body that stops shots from its front is worth (pixels of clearance).
const OFF_FRONT: float = 30.0
var _lane := PackedFloat32Array()
var _lane_left: int = 0
## Which way a body with something before it faces, and where it stands (ZERO: nothing up before it).
var _faces := Vector2.ZERO
var _stands := Vector2.ZERO
var _shots_last: Dictionary[int, Vector3] = {}
var _beams_last: Dictionary[int, PackedFloat32Array] = {}


## `mover`: a body whose own charges are read too, by the lane its wind-up shows and until it has run it.
func look(projectiles: Node, spells: Node, mover: Actor = null) -> void:
	_shots_last = shots
	_beams_last = beams
	shots = {}
	beams = {}
	marks.clear()
	marks_of.clear()
	beams_of.clear()
	var team: PackedInt32Array = PackedInt32Array(projectiles.get("_team"))
	var radius: PackedFloat32Array = projectiles.get("_radius")
	var grid: RoomGrid = projectiles.call("grid")
	var seen: SpellsView = SpellsView.seen_of(spells) as SpellsView
	for slot in int(projectiles.get("_high")):
		if projectiles.call("is_alive", slot) and team[slot] != ActorsScript.TEAM_WIZARDS:
			var at: Vector2 = projectiles.call("get_position_of", slot)
			shots[slot] = Vector3(at.x, at.y, radius[slot])
			# (Its ring on the floor, `StrikeRings`, of a body that shows them.)
			var from: Node = projectiles.get_node(^"/root/Actors").node_of(projectiles.get("_actor")[slot])
			var strike: EndStrike = StrikeRings.strike_of(projectiles.get("shot_view"), seen, grid.view, slot) if from != null and from.has_node(^"StrikeRings") else null
			var later: int = 0
			while strike != null and strike.wide > 0.0 and strike.left <= StrikeRings.SHOWS:
				marks.append(Vector4(strike.at.x, strike.at.y, strike.wide, strike.left * 60.0))
				marks_of.append(projectiles.get("_actor")[slot])
				# (A timer's strikes from the sky have a ring each.)
				later += 1
				strike = StrikeRings.strike_of(projectiles.get("shot_view"), seen, grid.view, slot, later) if strike.falls else null
	for carrier: Object in spells.get("_carriers").values():
		if &"_bm_on" in carrier:
			for row in carrier._bm_on.size():
				if carrier._bm_on[row] != 0:
					var from: Vector2 = carrier._bm_points[row * carrier._bm_stride]
					var to: Vector2 = carrier._bm_end[row]
					beams[row] = PackedFloat32Array([from.x, from.y, to.x, to.y, carrier._beam_width(row)])
					beams_of[row] = carrier._bm_actor[row]
		if &"_lb_on" in carrier:
			for at in carrier._lb_on.size():
				if carrier._lb_on[at] != 0 and projectiles.get_node(^"/root/Actors").team_of(carrier._lb_actor[at]) != ActorsScript.TEAM_WIZARDS:
					var to: Vector2 = carrier.lob_landing(at)
					marks.append(Vector4(to.x, to.y, carrier._lb_spell[at].radius, maxf(carrier._lb_time[at] - carrier._lb_age[at], 0.0) * 60.0))
					marks_of.append(carrier._lb_actor[at])
	_faces = Vector2.ZERO
	if mover != null:
		_look_lane(mover, spells)
		if mover.front_guard != null and mover.front_guard.is_guarding():
			_faces = mover.aim
			_stands = mover.place()


## `props`: the room's (`Flow.room_props`); those that stand in the way of a shot now are its cover.
func look_cover(props: Array[Node]) -> void:
	cover.clear()
	for node in props:
		var prop := node as Actor
		if prop != null and prop.is_inside_tree() and prop.footprint != null and prop.footprint.solid and not prop.prop.invincible:
			var ground: Rect2 = prop.prop.ground_rect()
			var middle: Vector2 = prop.place() + ground.get_center()
			cover.append(Vector3(middle.x, middle.y, maxf(maxf(ground.size.x, ground.size.y) * 0.5, 8.0)))


func _look_lane(mover: Actor, spells: Node) -> void:
	_lane_left -= 1
	for hand in mover.caster.staff_count:
		var sense: CastSense = mover.caster.next_cast_sense(hand) if mover.caster.is_winding(hand) else null
		if sense == null:
			continue
		if not sense.moves_along:
			_look_thrust(mover, hand, sense)
			continue
		var tag: int = SpellTag.make(mover.id, hand, 0, int(spells.get("_current")[mover.id * SpellLimits.STAFFS + hand]))
		var wide: float = float(spells.call("carrier_pass", tag, mover.id))
		var from: Vector2 = mover.place() + mover.body_offset
		var to: Vector2 = from + mover.aim.normalized() * (sense.move_reach + wide)
		_lane = PackedFloat32Array([from.x, from.y, to.x, to.y, wide])
		_lane_left = LANE_LASTS
	if _lane_left > 0:
		beams[LANE_ROW] = _lane


## The lane an aimed strike that is there at once shows (a Javelin's line), as it is about to go.
func _look_thrust(mover: Actor, hand: int, sense: CastSense) -> void:
	if sense.speed > 0.0 or sense.area or sense.reach <= 0.0 or not (sense.damage > 0.0) or mover.caster.wind_left(hand) > THRUST_SEEN:
		return
	var from: Vector2 = mover.place() + mover.body_offset
	var to: Vector2 = from + mover.aim.normalized() * sense.reach
	beams[THRUST_ROW] = PackedFloat32Array([from.x, from.y, to.x, to.y, sense.radius])


## Where `wizard` walks to: of standing and walking WAYS ways, the one that keeps farthest from all it sees
## over the next AHEAD steps (as far as CLEAR; more is no better), then the one that keeps its range from
## `heart`, inside `floor_box`.
func way_out(wizard: Actor, heart: Vector2, floor_box: Rect2) -> Vector2:
	var feet: Vector2 = wizard.place()
	var centre: Vector2 = feet + wizard.body_offset
	var hurt: float = wizard.hurtbox.outer_radius()
	var speed: float = wizard.mover.speed / 60.0
	var best: Vector2 = feet
	var best_worth: float = -INF
	for way in WAYS + 1:
		var going: Vector2 = Vector2.ZERO if way == WAYS else Vector2.from_angle(TAU * way / WAYS) * speed
		var clear: float = CLEAR
		var spoilt: float = 0.0
		for step in range(1, AHEAD + 1):
			var ticks: float = float(step * STEP)
			var gap: float = _gap_at(centre + going * minf(ticks, 36.0), ticks) - hurt
			clear = minf(clear, gap + ticks * 0.05)
			if gap < 0.0:
				spoilt += 1.0 / ticks
		var end: Vector2 = feet + going * 36.0
		var worth: float = _off_front(end) + clear - spoilt * 400.0 - _off_range(going, end, heart)
		if not floor_box.has_point(end):
			worth -= 30.0
		if not cover.is_empty() and _is_blocked(end, heart):
			worth -= BLOCKED
		if way == WAYS:
			worth += 0.5
		if worth > best_worth:
			best_worth = worth
			best = feet + going * 12.0
	return best


## What walking `going` (a tick) to stand at `end` costs for being out of its range of `heart`.
func _off_range(_going: Vector2, end: Vector2, heart: Vector2) -> float:
	var far: float = end.distance_to(heart)
	return maxf(RANGE.x - far, 0.0) * 0.2 + maxf(far - RANGE.y, 0.0) * 0.1


## What standing at `end` is worth for being round the front a body carries before it (`FrontGuard`), where shots
## reach it: up to OFF_FRONT at its back.
func _off_front(end: Vector2) -> float:
	if _faces == Vector2.ZERO or end == _stands:
		return 0.0
	return OFF_FRONT * absf(_faces.angle_to(end - _stands)) / PI


func _is_blocked(from: Vector2, heart: Vector2) -> bool:
	for thing: Vector3 in cover:
		var middle := Vector2(thing.x, thing.y)
		if Geometry2D.get_closest_point_to_segment(middle, from, heart).distance_to(middle) < thing.z:
			return true
	return false


## Pixels from `at` to the edge of the nearest shot or beam `ticks` on, as they move now.
func _gap_at(at: Vector2, ticks: float) -> float:
	var gap: float = 99.0
	for slot: int in shots:
		var now: Vector3 = shots[slot]
		var last: Vector3 = _shots_last.get(slot, now)
		var there := Vector2(now.x + (now.x - last.x) * ticks, now.y + (now.y - last.y) * ticks)
		gap = minf(gap, there.distance_to(at) - now.z)
	for mark: Vector4 in marks:
		# It hurts as it lands, and nowhere before.
		if absf(clampf(mark.w, STEP, AHEAD * STEP) - ticks) <= STEP:
			gap = minf(gap, Vector2(mark.x, mark.y).distance_to(at) - mark.z)
	for row: int in beams:
		var beam: PackedFloat32Array = beams[row]
		var last: PackedFloat32Array = _beams_last.get(row, beam)
		var from := Vector2(beam[0], beam[1])
		var along := Vector2(beam[2], beam[3]) - from
		var turned: float = (Vector2(last[2], last[3]) - Vector2(last[0], last[1])).angle_to(along)
		gap = minf(gap, Geometry2D.get_closest_point_to_segment(at, from, from + along.rotated(turned * ticks)).distance_to(at) - beam[4])
	return gap
