extends "res://tests/support/pattern_reader.gd"
## What threatens one who stands in a boss's room, for measuring how much of a fight has nothing to dodge
## (tests/bots/far_fights.gd); and the walk of one who keeps as far from the boss as the picture lets both be seen.
##
## A threat, to somebody who stood still where they are: a foe's shot that passes within PASSES body widths of them in the
## next second (as it flies now), the ring of a strike or a lob on the floor over or next to them, a beam, a wave, a
## lane a wind-up shows, a blow wound up that reaches them, a fence. A shot that turns is misread as by a person; what is
## missed altogether shows in the measure itself (`FarTally.unseen`: hits by something never read).
##
##     reader.attack = 7                      # the attack under way, for what comes into the air from now on
##     reader.look_all(boss, foes, own)       # once a tick; `own`: the boss's own bodies
##     var of: PackedInt32Array = reader.threats(at, hurt)   # the attacks that threaten who stands there; empty: quiet

## A second ahead, in ticks.
const SOON: float = 60.0
const PASSES: float = 2.0
## A shot that is this far from where it was a tick ago is another one in its slot (pixels).
const ANOTHER: float = 60.0
## A cast that strikes round its caster no farther than this is a blow; what goes farther are shots, read as they fly.
const BLOWS_REACH: float = 130.0
## An aimed cast that is there at once and reaches farther than a blow shows its lane, this wide at most.
const LANE_WIDE: float = 40.0
## Ticks a blow or a lane is minded after its wind-up.
const AFTER_BLOW: int = 12
## The rows other bodies' lanes are kept in among the beams, down from here.
const LANES_FROM: int = -10
## What the shots of its adds and of the room come from, in place of an attack.
const ADDS: int = -2

## How far it keeps, and how far off either way the boss is still seen (half the picture, less its edge).
const KEEPS: float = 235.0
const SEEN := Vector2(285.0, 150.0)
## What going round it its way is worth, more than standing or turning back.
const STRAFES: float = 3.0
## How far players keep from each other, and what each pixel short of it is worth.
const APART: float = 120.0
const PARTS: float = 0.25

var attack: int = -1
## Which way round it goes now (1 or -1), and whether it goes round a front that stops its shots.
var side: float = 1.0
var rounds: bool = false
## Where the others stand, for the one who walks now (none: it keeps from nobody).
var mates := PackedVector2Array()
## Blows wound up: x, y, from how near, to how far; waves: x, y, their edge now and a tick on.
var blows: Array[Vector4] = []
var waves: Array[Vector4] = []
## By shot, the attack it came into the air in.
var _attack_of: Dictionary[int, int] = {}
## By shot, the ticks of its life left; whose each blow and each wave is, and how far a wave goes at most.
var _lives: Dictionary[int, float] = {}
var _blows_of := PackedInt32Array()
var _waves_of := PackedInt32Array()
var _waves_end := PackedFloat32Array()
var _own_ids := PackedInt32Array()
## The thrown ring blades (`CarrierChakram`) are read as shots, numbered down from here by their row.
const RINGS_FROM: int = -1
## And the saw discs (`CarrierSaw`), from here down.
const SAWS_FROM: int = -100000
## By foe and hand: a blow or a lane shown, and the ticks it is still minded.
var _shown: Dictionary[int, Array] = {}


## `boss`: whose charges the walkers mind; `foes`: every body that stands against the wizards; `own`: those of them that
## are the boss (its partners, halves, pieces).
func look_all(boss: Actor, foes: Array[Actor], own: Array[Actor]) -> void:
	look(boss.projectiles, boss.spells, boss)
	if not rounds:
		_faces = Vector2.ZERO
	_own_ids.clear()
	for body in own:
		_own_ids.append(body.id)
	var kept: Dictionary[int, int] = {}
	_lives.clear()
	var life: PackedFloat32Array = boss.projectiles.get("_life")
	var casters: PackedInt32Array = boss.projectiles.get("_actor")
	var rings: CarrierChakram = CarrierChakram.of(boss.spells)
	for at in rings._ck_on.size():
		if rings._ck_on[at] != 0 and _is_foe(boss, rings._ck_actor[at]):
			shots[RINGS_FROM - at] = Vector3(rings._ck_at[at].x, rings._ck_at[at].y, rings._ck_spell[at].radius)
	var saws: CarrierSaw = CarrierSaw.of(boss.spells)
	for at in saws._sd_on.size():
		if saws._sd_on[at] != 0 and _is_foe(boss, saws._sd_actor[at]):
			shots[SAWS_FROM - at] = Vector3(saws._sd_at[at].x, saws._sd_at[at].y, saws._sd_spell[at].radius)
	for slot: int in shots:
		var last: Vector3 = _shots_last.get(slot, Vector3(INF, INF, 0.0))
		var same: bool = Vector2(shots[slot].x, shots[slot].y).distance_to(Vector2(last.x, last.y)) < ANOTHER
		var now: int = _by(casters[slot] if slot >= 0 else saws._sd_actor[SAWS_FROM - slot] if slot <= SAWS_FROM else rings._ck_actor[RINGS_FROM - slot])
		_lives[slot] = minf(life[slot] * 60.0, SOON) if slot >= 0 else SOON
		kept[slot] = _attack_of.get(slot, now) if same else now
		if not same:
			# (Its way is not known until it has flown a tick.)
			_shots_last.erase(slot)
	_attack_of = kept
	waves.clear()
	_waves_of.clear()
	_waves_end.clear()
	for carrier: Object in boss.spells.get("_carriers").values():
		if &"_pu_on" in carrier:
			for at in carrier._pu_on.size():
				if carrier._pu_on[at] != 0 and _is_foe(boss, carrier._pu_actor[at]):
					waves.append(Vector4(carrier._pu_centre[at].x, carrier._pu_centre[at].y, carrier._pu_radius[at], carrier._pu_radius[at] - carrier._pu_was[at]))
					_waves_of.append(carrier._pu_actor[at])
					_waves_end.append(maxf((carrier._pu_spell[at].lifetime - carrier._pu_age[at]) * 60.0, 0.0))
	_look_blows(foes)
	_look_fences(boss)


static func _is_foe(boss: Actor, id: int) -> bool:
	return boss.actors.team_of(id) != ActorsScript.TEAM_WIZARDS


## What each foe winds up that needs no shot to strike.
func _look_blows(foes: Array[Actor]) -> void:
	for key: int in _shown.keys():
		_shown[key][0] -= 1
		if _shown[key][0] <= 0:
			_shown.erase(key)
	for foe in foes:
		if foe.caster == null:
			continue
		for hand in foe.caster.staff_count:
			var sense: CastSense = foe.caster.next_cast_sense(hand) if foe.caster.is_winding(hand) else null
			if sense == null or not sense.harms() or sense.speed > 0.0 or sense.spawns:
				continue
			var from: Vector2 = foe.place() + foe.body_offset
			var key: int = foe.id * SpellLimits.STAFFS + hand
			if sense.moves_along or (not sense.area and sense.reach > BLOWS_REACH):
				var to: Vector2 = from + foe.aim.normalized() * maxf(sense.move_reach, sense.reach)
				_shown[key] = [LANE_LASTS if sense.moves_along else AFTER_BLOW, PackedFloat32Array([from.x, from.y, to.x, to.y, minf(sense.radius, LANE_WIDE)])]
			elif sense.lands:
				var there: Vector2 = from + foe.aim.normalized() * sense.land_reach
				if sense.home_reach > 0.0:
					# It comes down on whom it goes for, not at the end of its jump.
					var after: Actor = _after(foe)
					there = after.place() + after.body_offset if after != null and after.place().distance_to(foe.place()) <= sense.home_reach else from
				_shown[key] = [LANE_LASTS, Vector4(there.x, there.y, 0.0, sense.land_radius)]
			elif sense.close_reach > 0.0 and sense.close_reach <= BLOWS_REACH:
				_shown[key] = [AFTER_BLOW, Vector4(from.x, from.y, sense.strikes_from, sense.close_reach)]
	blows.clear()
	_blows_of.clear()
	var row: int = LANES_FROM
	for key: int in _shown:
		var shown: Array = _shown[key]
		@warning_ignore("integer_division")
		var whose: int = key / SpellLimits.STAFFS
		if shown[1] is Vector4:
			blows.append(shown[1])
			_blows_of.append(whose)
		else:
			beams[row] = shown[1]
			beams_of[row] = whose
			row -= 1


## Whom `foe` goes for now (null: nobody).
static func _after(foe: Actor) -> Actor:
	var mind := foe.controller as AIController
	return mind.brain.target as Actor if mind != null and mind.brain != null else null


func _look_fences(boss: Actor) -> void:
	if boss.rod_fences == null:
		return
	for n in boss.rod_fences.from.size():
		var a := boss.actors.node_of(boss.rod_fences.from[n]) as Actor
		var b := boss.actors.node_of(boss.rod_fences.to[n]) as Actor
		if a != null and b != null:
			beams[-1000 - n] = PackedFloat32Array([a.place().x, a.place().y, b.place().x, b.place().y, 8.0])


## The attacks that threaten one whose middle is at `at`, its hurt circle's radius `hurt`; empty: nothing does.
func threats(at: Vector2, hurt: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var clear: float = hurt * (1.0 + 2.0 * PASSES)
	for slot: int in shots:
		var now: Vector3 = shots[slot]
		if not out.has(_attack_of.get(slot, attack)) and passes_by(at, now, _shots_last.get(slot, now), _lives.get(slot, SOON)) < clear:
			out.append(_attack_of.get(slot, attack))
	for by in [attack, ADDS]:
		if not out.has(by) and _shown_near(at, clear, by):
			out.append(by)
	return out


## The attack shot `slot` came into the air in (`attack`); -1: none it has read.
func attack_of(slot: int) -> int:
	return _attack_of.get(slot, -1)


## What a thing of the body `id` comes of: the attack under way, or ADDS for one that is not the boss.
func _by(id: int) -> int:
	return attack if _own_ids.has(id) else ADDS


## How near the edge of a shot (x, y, radius), at `last` a tick ago, comes to `at` in the next `ticks`.
static func passes_by(at: Vector2, now: Vector3, last: Vector3, ticks: float = SOON) -> float:
	var from := Vector2(now.x, now.y)
	var way := from - Vector2(last.x, last.y)
	var t: float = clampf((at - from).dot(way) / way.length_squared(), 0.0, ticks) if way != Vector2.ZERO else 0.0
	return (from + way * t).distance_to(at) - now.z


## Whether anything shown that comes of `by` (`_by`) is within `clear` of `at`.
func _shown_near(at: Vector2, clear: float, by: int) -> bool:
	for n in marks.size():
		var mark: Vector4 = marks[n]
		if _by(marks_of[n]) == by and Vector2(mark.x, mark.y).distance_to(at) - mark.z < clear:
			return true
	for n in blows.size():
		if _by(_blows_of[n]) == by and _off_ring(at, blows[n]) < clear:
			return true
	for n in waves.size():
		if _by(_waves_of[n]) != by:
			continue
		var wave: Vector4 = waves[n]
		var far: float = Vector2(wave.x, wave.y).distance_to(at)
		var then: float = maxf(wave.z + wave.w * minf(_waves_end[n], SOON), 0.0)
		if far > minf(wave.z, then) - clear and far < maxf(wave.z, then) + clear:
			return true
	for row: int in beams:
		# (The rows with nobody named are the boss's own lanes and fences.)
		if (_by(beams_of[row]) if beams_of.has(row) else attack) != by:
			continue
		for ticks: float in [0.0, 20.0, 40.0, SOON]:
			if _beam_gap(row, at, ticks) < clear:
				return true
	return false


static func _off_ring(at: Vector2, ring: Vector4) -> float:
	var far: float = Vector2(ring.x, ring.y).distance_to(at)
	return maxf(far - ring.w, ring.z - far)


func _beam_gap(row: int, at: Vector2, ticks: float) -> float:
	var beam: PackedFloat32Array = beams[row]
	var last: PackedFloat32Array = _beams_last.get(row, beam)
	var from := Vector2(beam[0], beam[1])
	var along := Vector2(beam[2], beam[3]) - from
	var turned: float = (Vector2(last[2], last[3]) - Vector2(last[0], last[1])).angle_to(along) if row >= 0 else 0.0
	return Geometry2D.get_closest_point_to_segment(at, from, from + along.rotated(turned * ticks)).distance_to(at) - beam[4]


## The walkers step out of blows and waves too.
func _gap_at(at: Vector2, ticks: float) -> float:
	var gap: float = super._gap_at(at, ticks)
	for blow: Vector4 in blows:
		gap = minf(gap, _off_ring(at, blow))
	for wave: Vector4 in waves:
		gap = minf(gap, absf(Vector2(wave.x, wave.y).distance_to(at) - wave.z - wave.w * ticks) - 4.0)
	return gap


## Far, seen, always on its way round, and out of the others' way.
func _off_range(going: Vector2, end: Vector2, heart: Vector2) -> float:
	var out: Vector2 = end - heart
	var unseen: float = maxf(absf(out.x) - SEEN.x, 0.0) + maxf(absf(out.y) - SEEN.y, 0.0)
	var round_it: float = going.normalized().dot(out.normalized().orthogonal()) * side
	var crowded: float = 0.0
	for mate in mates:
		crowded += maxf(APART - end.distance_to(mate), 0.0)
	return maxf(KEEPS - out.length(), 0.0) * 0.2 + unseen * 0.3 - round_it * STRAFES + crowded * PARTS
