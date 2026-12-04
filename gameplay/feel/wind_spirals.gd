extends Node
## Wind-up spirals: a cue's `spiral` parts (`CueBase`, "part": "spiral"; the owner, 2026-12-04: "The
## wind_up of a black hole should be spiraling(?) motes being sucked into the wand tip"). While a cast
## winds up, motes are drawn in from around its caster's staff tip, spiralling inward and gone into it,
## quicker and quicker as the wind-up runs out, so it reads as what it casts (a hole) about to be born.
##
## Each wind-up is a black hole's arms on the tip (`hole_arms.gd`, one track of its own): its spots
## circle the tip `reach` out, throwing motes that are steered in to where the tip is now, so they
## follow the tip as the staff turns and trail behind it as the caster moves. Its own clock runs
## faster than Feel's as the wind-up nears its end (START_PACE at its start, the part's `pace` at its end,
## eased in), and with it the spots' turn, the motes' fall and how many are thrown. It lasts as long
## as the wind-up winds (`Spells.is_winding`, asked each frame, as the lanes ask: a chill stretches
## it, a freeze holds it, `Spells.cooldown_left`); when the cast leaves or is cancelled its spots
## throw no more and its motes left fall in hard and are gone (smooth, never in one frame: docs/
## STYLE.md, "Smooth"). A new wind-up of the same staff ends the one before it.
##
## In its caster's colours (`Motes.spell_source` of its ramp and the cue's cards) and the cue's tint,
## white-hot as they near the tip, through `placed_motes.gd` where they are (sub-pixel). The Effects
## row's share of WIND_MOTES (`EffectsQuality.hole_motes`, as the holes' own), none with particles off.
## View only: it reads the runtime's view (where the tip is, whether it still winds) and keeps nothing
## the simulation reads. Sized once; allocates nothing a frame.

const HoleArmsScript := preload("res://gameplay/feel/hole_arms.gd")
const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")

## The most wind-ups it shows at once; one more takes the place of the oldest.
const MOST: int = 8
## The motes of a wind-up's spiral at most (the Effects row's share of them), and how many a second
## its spots throw (as a hole's, `HoleArms.FALL_TIME`).
const WIND_MOTES: int = 90
## The mote kind it draws (a black hole's arms'), and over what.
const KIND: StringName = &"hole_drift"
const MOTE_Z: int = 16
## The tip's core: a mote this near it is in (pixels).
const POINT: float = 1.5
## How far in its spots come by the wind-up's end, a share of its reach (it tightens as it nears).
const TIGHTEN: float = 0.7
## Its pace at the wind-up's start (a wind-up is short: a third of a second for a Black Hole, so it
## is already turning as it begins).
const START_PACE: float = 1.5

## Each slot: its caster and staff (NONE, -1: free), still winding, its seconds run (Feel's), its
## own clock (sped up by its pace), its reach and pace, where the tip is, its colours, its arms.
var _caster: PackedInt32Array = PackedInt32Array()
var _staff: PackedInt32Array = PackedInt32Array()
var _winding: PackedByteArray = PackedByteArray()
var _age: PackedFloat32Array = PackedFloat32Array()
var _clock: PackedFloat32Array = PackedFloat32Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _pace: PackedFloat32Array = PackedFloat32Array()
var _tip: PackedVector2Array = PackedVector2Array()
var _source: PackedInt32Array = PackedInt32Array()
var _core: PackedColorArray = PackedColorArray()
var _arms: Array[HoleArmsScript] = []
## Wind-ups begun, for each one's own turn of its spots.
var _begun: int = 0
## Feel's clock at the last step (-1: none yet).
var _last_now: float = -1.0
var _placed: PlacedMotesScript = null
## The spell runtime (`Spells`, or a view of it), asked where a tip is and whether it still winds.
var spells: Object = null
## How many motes the last step drew (for tests and the owner's counts).
var motes_placed: int = 0


func _init() -> void:
	name = "WindSpirals"
	_caster.resize(MOST)
	_caster.fill(-1)
	_staff.resize(MOST)
	_staff.fill(-1)
	_winding.resize(MOST)
	_age.resize(MOST)
	_clock.resize(MOST)
	_reach.resize(MOST)
	_pace.resize(MOST)
	_tip.resize(MOST)
	_source.resize(MOST)
	_core.resize(MOST)
	for s in MOST:
		_arms.append(HoleArmsScript.new(1))
	# Room for two wind-ups' motes at first; a crowded frame grows it once (`PlacedMotes.put`).
	_placed = PlacedMotesScript.new(MOTE_Z, "WindMotes", WIND_MOTES * 2)
	add_child(_placed)


## A wind-up of `caster`'s staff `staff` began, its tip at `at` (Feel's view of it as it was sent):
## a spiral `reach` pixels out, `pace` times as fast at its end, from `source` (`Motes.spell_source`)
## in `core`. Its `seconds` are the wind-up's as told; it lasts as long as the wind-up winds.
func play(caster: int, staff: int, at: Vector2, reach: float, pace: float, source: int, core: Color) -> void:
	if caster < 0 or staff < 0 or not at.is_finite():
		return
	var slot: int = -1
	var oldest: int = 0
	for s in MOST:
		if _winding[s] == 1 and _caster[s] == caster and _staff[s] == staff:
			# A new wind-up of the same staff: the one before it is over.
			_winding[s] = 0
		if slot < 0 and not _arms[s].is_open(0):
			slot = s
		if _age[s] > _age[oldest]:
			oldest = s
	if slot < 0:
		slot = oldest
		_arms[slot].clear_motes()
		_arms[slot].step(_clock[slot], 0.0, 0)
	_caster[slot] = caster
	_staff[slot] = staff
	_winding[slot] = 1
	_age[slot] = 0.0
	_clock[slot] = 0.0
	_reach[slot] = maxf(reach, POINT + 1.0)
	_pace[slot] = maxf(pace, 1.0)
	_tip[slot] = at
	_source[slot] = source
	_core[slot] = core
	_begun += 1
	_arms[slot].open(0.0, float(_begun))


## Feel's step at its clock `now`: each wind-up's tip and what it has left read, its spiral stepped by
## its own clock, its motes placed into `pool` (null: particles off, none drawn) at `share` of
## WIND_MOTES.
func step(now: float, pool: MotesScript, share: float) -> void:
	var delta: float = clampf(now - _last_now, 0.0, 0.1) if _last_now >= 0.0 else 0.0
	_last_now = now
	var seen: Object = SpellsView.seen_of(spells)
	var many: int = clampi(roundi(WIND_MOTES * share), 0, WIND_MOTES) if pool != null else 0
	for s in MOST:
		if not _arms[s].is_open(0):
			continue
		_age[s] += delta
		var left: float = 0.0
		if _winding[s] == 1:
			if seen == null or not bool(seen.call(&"is_winding", _caster[s], _staff[s])):
				# The cast left, or was cancelled: its motes fall in, and it is over.
				_winding[s] = 0
			else:
				left = maxf(float(seen.call(&"cooldown_left", _caster[s], _staff[s])), 0.0)
				var tip: Vector2 = seen.call(&"aim_origin_of", _caster[s])
				if tip.is_finite():
					_tip[s] = tip
		var through: float = clampf(_age[s] / maxf(_age[s] + left, 0.001), 0.0, 1.0) if _winding[s] == 1 else 1.0
		var own: float = delta * pace_at(_pace[s], through)
		_clock[s] += own
		if _winding[s] == 1:
			var emit: float = _reach[s] * lerpf(1.0, TIGHTEN, through)
			_arms[s].see(0, _tip[s], POINT, maxf(emit, POINT + 1.0), true, false, _source[s], _core[s], own)
		_arms[s].step(_clock[s], own, many)
		if not _arms[s].is_open(0):
			_caster[s] = -1
			_staff[s] = -1
	motes_placed = 0
	if _placed.begin(pool, now):
		var kind: int = pool.kind_index(KIND)
		if kind >= 0:
			for s in MOST:
				if _arms[s].is_open(0):
					_arms[s].draw(_placed, kind)
	_placed.finish()
	motes_placed = _placed.rows


## How many times as fast a spiral of end pace `pace` runs `through` its wind-up (0 to 1):
## START_PACE at its start (`pace` if that is less), `pace` at its end, eased in (slow to quicken,
## then all at once).
static func pace_at(pace: float, through: float) -> float:
	var t: float = clampf(through, 0.0, 1.0)
	return lerpf(minf(START_PACE, pace), pace, t * t)


## How many wind-ups it shows now (winding, or their motes still falling in).
func playing() -> int:
	var count: int = 0
	for s in MOST:
		if _arms[s].is_open(0):
			count += 1
	return count


## How many of them still wind up.
func winding() -> int:
	var count: int = 0
	for s in MOST:
		if _arms[s].is_open(0) and _winding[s] == 1:
			count += 1
	return count


## The tip the wind-up of `caster`'s staff `staff` spirals into (INF when none winds).
func tip_of(caster: int, staff: int) -> Vector2:
	for s in MOST:
		if _arms[s].is_open(0) and _winding[s] == 1 and _caster[s] == caster and _staff[s] == staff:
			return _tip[s]
	return Vector2.INF


## Motes alive now, of every wind-up.
func motes_alive() -> int:
	var count: int = 0
	for s in MOST:
		count += _arms[s].alive_of(0) if _arms[s].is_open(0) else 0
	return count

