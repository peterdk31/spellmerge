extends RefCounted
## What spells stamp into the magic field's glow field (hub awakening HA-R, docs/milestones/hub-awakening.md,
## "Spells light them too"; the owner's answer 21, 2026-12-03: "shots trail and blasts ripple"):
##
## **Shots trail:** a window over the shots' slots (`ShotView`) that goes on where the last frame's
## stopped, each shot stamping a line of texels to flare from where it was last stamped to where it is
## (at most TRAIL_MOST texels; a longer gap, or a slot whose `seq` changed, is a new trail started where
## it is), in its core colour's spell ramp; at most SHOT_BUDGET texels a frame, so in a storm each shot
## is reached every few frames and its trail stays whole. The guide's shots (its rings) stamp nothing.
##
## **Blasts and hits ripple:** a cue Feel shows (`cue_shown`) that `RIPPLE_CUES` lists sends a ripple
## from its place, in its tint's spell ramp, its front going out at RIPPLE_SPEED to its reach: a blast
## to 1.5 times its size (its radius), at most RIPPLE_MOST, or RIPPLE_NO_SIZE for a cue of no size; a
## hit to HIT_REACH. A hit within SAME_PLACE of a blast shown on the same frame does not ripple (a blast
## carrier's hit and its blast ripple once). A pool of RIPPLES, made once: a new one takes the place of
## the one nearest its end. Each stamps the band its front crossed since it last stamped, a texel ring at
## a time, up to RIPPLE_BUDGET texels a frame shared; one out of budget stamps the rest next frame (late,
## never gappy). Other cues ripple nothing.
##
## Fixed sizes, made once (the shots' arrays at the shots' cap, `fit_shots`): no allocation a frame.
## View only: it reads the shots' view and what Feel is told.

const FieldLook := preload("res://gameplay/feel/field_look.gd")
const FieldGlow := preload("res://gameplay/feel/field_glow.gd")

## Which cues ripple and how far (world units): BLAST for 1.5 times the cue's size, else that reach.
const BLAST: float = -1.0
const RIPPLE_CUES: Dictionary[StringName, float] = {
	&"blast": BLAST, &"fireball": BLAST, &"nova": BLAST, &"field_burst": BLAST, &"rune_burst": BLAST,
	&"impact_ring": BLAST, &"quake": BLAST, &"hammer": BLAST, &"skyfall": BLAST,
	&"hit": 16.0, &"impact": 16.0,
}
const BLAST_TIMES: float = 1.5
const RIPPLE_MOST: float = 96.0
const RIPPLE_NO_SIZE: float = 32.0
const HIT_REACH: float = 16.0
const SAME_PLACE: float = 8.0
const RIPPLE_SPEED: float = 320.0
const RIPPLES: int = 8
## The cues heard in one frame, at most (more are left).
const HEARD_MOST: int = 32
## The budgets a frame (texels).
const SHOT_BUDGET: int = 1024
const RIPPLE_BUDGET: int = 1024
## A shot's line, at most (texels).
const TRAIL_MOST: int = 24

## Ripples: their centre, reach, how far their front is and how far they have stamped, their colour;
## `ripple_on` 1 for a live one.
var ripple_at: PackedVector2Array = PackedVector2Array()
var ripple_reach: PackedFloat32Array = PackedFloat32Array()
var ripple_front: PackedFloat32Array = PackedFloat32Array()
var ripple_done: PackedFloat32Array = PackedFloat32Array()
var ripple_colour: PackedInt32Array = PackedInt32Array()
var ripple_on: PackedByteArray = PackedByteArray()
## Texels stamped this frame by the ripples and the shots (for tests).
var ripple_used: int = 0
var shot_used: int = 0
## Ripples begun, all told (for tests).
var ripples_begun: int = 0

## The cues heard this frame: where, the reach, whether a blast, the colour.
var _heard_at: PackedVector2Array = PackedVector2Array()
var _heard_reach: PackedFloat32Array = PackedFloat32Array()
var _heard_blast: PackedByteArray = PackedByteArray()
var _heard_colour: PackedInt32Array = PackedInt32Array()
var _heard: int = 0
## Each shot slot's last stamped place and its seq (-1: none yet); the window's next slot.
var _shot_last: PackedVector2Array = PackedVector2Array()
var _shot_seq: PackedInt64Array = PackedInt64Array()
## Each shot slot's spell ramp, matched once a shot (as its seq changes).
var _shot_ramp: PackedInt32Array = PackedInt32Array()
var _cursor: int = 0
var _line: PackedInt32Array = PackedInt32Array()
## The last colour matched and its ramp (a shot's core is matched once while it stays the same).
var _last_colour: Color = Color(-1.0, -1.0, -1.0)
var _last_ramp: int = 1


func _init() -> void:
	ripple_at.resize(RIPPLES)
	ripple_reach.resize(RIPPLES)
	ripple_front.resize(RIPPLES)
	ripple_done.resize(RIPPLES)
	ripple_colour.resize(RIPPLES)
	ripple_on.resize(RIPPLES)
	_heard_at.resize(HEARD_MOST)
	_heard_reach.resize(HEARD_MOST)
	_heard_blast.resize(HEARD_MOST)
	_heard_colour.resize(HEARD_MOST)
	_line.resize(TRAIL_MOST)


## The shots' arrays at `cap` slots (a room's start; not mid-fight), every trail forgotten.
func fit_shots(cap: int) -> void:
	if _shot_last.size() != cap:
		_shot_last.resize(cap)
		_shot_seq.resize(cap)
		_shot_ramp.resize(cap)
	_shot_seq.fill(-1)
	_cursor = 0


## The shots' slots its arrays are made for.
func shot_slots() -> int:
	return _shot_last.size()


## Every ripple and trail forgotten (a new landing).
func clear() -> void:
	ripple_on.fill(0)
	_heard = 0
	_shot_seq.fill(-1)
	_cursor = 0


## How far the cue `cue` of size `size` ripples (0: it does not).
static func reach_of(cue: StringName, size: float) -> float:
	var reach: float = RIPPLE_CUES.get(cue, 0.0)
	if reach != BLAST:
		return reach
	return RIPPLE_NO_SIZE if size <= 0.0 else minf(size * BLAST_TIMES, RIPPLE_MOST)


## A cue shown (`cue_shown`): kept for this frame's ripples if `RIPPLE_CUES` lists it.
func hear(cue: StringName, at: Vector2, size: float, tint: Color) -> void:
	var reach: float = reach_of(cue, size)
	if reach <= 0.0 or _heard >= HEARD_MOST:
		return
	_heard_at[_heard] = at
	_heard_reach[_heard] = reach
	_heard_blast[_heard] = 1 if RIPPLE_CUES[cue] == BLAST else 0
	_heard_colour[_heard] = _ramp_of(tint)
	_heard += 1


## This frame's stamps into `glow`: the cues heard begin their ripples, the ripples stamp their bands,
## then the shots of `shots` (null: none) their lines, `guide` (the guide's actor id) stamping nothing.
func step(glow: FieldGlow, delta: float, shots: ShotView, guide: int) -> void:
	_begin_heard()
	ripple_used = 0
	# With the spells' list full every new spell stamp would be dropped: none is tried (the trails
	# pick up where they were, or start anew past TRAIL_MOST).
	var full: bool = glow.spell_count >= FieldGlow.SPELL_ENTRIES
	for r in RIPPLES:
		if ripple_on[r] != 0:
			ripple_front[r] = minf(ripple_front[r] + RIPPLE_SPEED * delta, ripple_reach[r])
			_stamp_band(glow, r, full)
	shot_used = 0
	if shots != null and not full:
		_stamp_shots(glow, shots, guide)


## Begin a ripple for each cue heard this frame, but a hit within SAME_PLACE of a blast heard with it.
func _begin_heard() -> void:
	for i in _heard:
		if _heard_blast[i] == 0 and _near_blast(_heard_at[i]):
			continue
		_begin(_heard_at[i], _heard_reach[i], _heard_colour[i])
	_heard = 0


func _near_blast(at: Vector2) -> bool:
	for j in _heard:
		if _heard_blast[j] != 0 and _heard_at[j].distance_to(at) <= SAME_PLACE:
			return true
	return false


func _begin(at: Vector2, reach: float, colour: int) -> void:
	var r: int = -1
	var least: float = INF
	for k in RIPPLES:
		if ripple_on[k] == 0:
			r = k
			break
		var left: float = ripple_reach[k] - ripple_done[k]
		if left < least:
			least = left
			r = k
	ripple_at[r] = at
	ripple_reach[r] = reach
	ripple_front[r] = 0.0
	ripple_done[r] = -1.0
	ripple_colour[r] = colour
	ripple_on[r] = 1
	ripples_begun += 1


## Ripple `r` stamps the band from where it stamped to its front, a texel ring at a time while the
## frame's budget lasts (a ring is begun only when the most texels it can hold fit); done once it has
## stamped to its reach. With the spells' list full (`dropping`) its front passes on stamping nothing.
func _stamp_band(glow: FieldGlow, r: int, dropping: bool) -> void:
	if dropping:
		ripple_done[r] = ripple_front[r]
	var centre: Vector2 = ripple_at[r]
	while ripple_done[r] < ripple_front[r]:
		var inner: float = ripple_done[r]
		var outer: float = minf(maxf(inner, 0.0) + FieldGlow.CELL, ripple_front[r])
		if most_in_band(inner, outer) > RIPPLE_BUDGET - ripple_used:
			return
		ripple_used += _band(glow, centre, inner, outer, true, r)
		ripple_done[r] = outer
	if ripple_done[r] >= ripple_reach[r]:
		ripple_on[r] = 0


## The most texels whose middles can lie over `inner` and within `outer` of a point: the band's area
## in texels and a texel's width round both its edges.
static func most_in_band(inner: float, outer: float) -> int:
	var a: float = maxf(inner, 0.0) / FieldGlow.CELL
	var b: float = outer / FieldGlow.CELL
	return ceili(PI * (b * b - a * a) + TAU * (a + b) * 1.5) + 4


## The texels whose middles lie over `inner` and within `outer` of `centre`: counted, or stamped to
## flare in ripple `r`'s colour. Each row is walked only over its two strips of the band.
func _band(glow: FieldGlow, centre: Vector2, inner: float, outer: float, stamping: bool, r: int) -> int:
	var count: int = 0
	var cell: float = FieldGlow.CELL
	# The centre in texel units (a texel's middle at x + 0.5).
	var cx: float = (centre.x - glow.origin.x) / cell - 0.5
	var cy: float = (centre.y - glow.origin.y) / cell - 0.5
	var ro: float = outer / cell
	var ri: float = inner / cell
	var y0: int = maxi(ceili(cy - ro), 0)
	var y1: int = mini(floori(cy + ro), glow.height - 1)
	for y in range(y0, y1 + 1):
		var dy: float = float(y) - cy
		var wo: float = sqrt(maxf(ro * ro - dy * dy, 0.0))
		var wi: float = sqrt(ri * ri - dy * dy) if ri > absf(dy) else -1.0
		var xa: int = maxi(ceili(cx - wo) - 1, 0)
		var xb: int = mini(floori(cx + wo) + 1, glow.width - 1)
		var x: int = xa
		while x <= xb:
			if wi >= 1.0 and float(x) > cx - wi + 1.0 and float(x) < cx + wi - 1.0:
				# Inside the inner circle with a texel to spare: jump to the strip on the right.
				x = maxi(x + 1, floori(cx + wi - 1.0))
				continue
			var d: float = (glow.origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell).distance_to(centre)
			if d > inner and d <= outer:
				count += 1
				if stamping:
					glow.stamp(y * glow.width + x, FieldLook.FLARE, ripple_colour[r], FieldGlow.Source.RIPPLE)
			x += 1
	return count


## The shots' window: from where the last frame stopped, each live shot (but the guide's) its line,
## while the frame's budget lasts.
func _stamp_shots(glow: FieldGlow, shots: ShotView, guide: int) -> void:
	var slots: int = mini(mini(shots.slot_high(), shots.slot_count()), _shot_last.size())
	if slots <= 0:
		return
	if _cursor >= slots:
		_cursor = 0
	for k in slots:
		var slot: int = _cursor
		if not shots.is_alive(slot) or shots.get_actor_of(slot) == guide:
			_cursor = (_cursor + 1) % slots
			continue
		var at: Vector2 = shots.get_position_of(slot)
		var seq: int = shots.get_seq_of(slot)
		var n: int = 0
		if _shot_seq[slot] == seq:
			n = glow.line(_shot_last[slot], at, _line, TRAIL_MOST)
		if n == 0:
			var t: int = glow.texel_at(at)
			if t >= 0:
				_line[0] = t
				n = 1
		if n > SHOT_BUDGET - shot_used:
			return
		if _shot_seq[slot] != seq:
			_shot_ramp[slot] = FieldLook.spell_of(shots.get_core_of(slot))
		var colour: int = _shot_ramp[slot]
		for i in n:
			glow.stamp(_line[i], FieldLook.FLARE, colour, FieldGlow.Source.SHOT)
		shot_used += n
		_shot_last[slot] = at
		_shot_seq[slot] = seq
		_cursor = (_cursor + 1) % slots


func _ramp_of(colour: Color) -> int:
	if colour != _last_colour:
		_last_colour = colour
		_last_ramp = FieldLook.spell_of(colour)
	return _last_ramp
