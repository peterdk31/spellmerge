extends RefCounted
## A black hole's arms as thrown motes (the owner, 2026-12-04: "they should just be emitted from a
## rotating black hole, at 3-4 spots around it, which will then automatically make them look like arms,
## when the black hole is moving and rotating"; 3 spots, flowing inward). `hole_looks.gd` follows each
## hole from frame to frame and hands it here as a track (`open`, then `see` each step); here each
## track keeps a ring of its own motes (MOTES), each with its own place, speed and birth.
## Its ARMS spots circle the hole a short way out (`emit`), turning with it; each throws motes in turn
## (a little jitter), each born with its spot's turn as its speed (`birth_velocity`) and from then on
## steered toward where the hole's middle is now (`fall`), faster as it nears, gone at its core. No arm
## shape is drawn: a turning hole trails curved arms, and a moving one leaves them behind it, of
## themselves. A track whose hole is gone keeps its motes falling to where it was, hard, and is let go
## once the last is in. Drawn through `placed_motes.gd` where they are (moving smoothly, not by whole
## pixels: the owner, 2026-12-04), white-hot as they near the rim.
## View only, on Feel's clock; sized once, allocates nothing a frame.
##
## `step` (and a new hole's warm-up) and `draw` run in the native module where it is built
## (`MoteKernel.hole_arms_step`, `hole_arms_draw`, native/src/hole_looks.cpp; the owner, 2026-12-17:
## "Anything that can be moved into native code and yield better performance should do so"); nothing
## is handed back, as the arms ask nothing of a script. The GDScript stays the reference and the
## fallback (`set_native`; tests/gameplay/feel/test_native_hole_arms.gd compares the two).

const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const NativeScript := preload("res://core/native/native.gd")

## The motes of a hole's arms at most, and how many a second its spots throw (MOTES over FALL_TIME:
## about as many as fall in, so a hole holds about MOTES).
const MOTES: int = 90
const FALL_TIME: float = 1.0
## The motes of every hole's arms together at most (the owner, 2026-12-17: "Shared budget"; one hole
## looks the same): SHARED_HOLES holes have all their MOTES, more share them out (`share_of`).
const SHARED_HOLES: int = 8
const SHARED_MOST: int = SHARED_HOLES * MOTES
## Its spots: how many, the turns a second they go round it (the way its angle falls), how far out
## (pixels past EMIT_REACH hit sizes, `emit_of`), and how far a mote is born from its spot at most
## (pixels, each way).
const ARMS: int = 3
const ARM_SPIN: float = 1.0
## The share of its spot's turning speed a mote is born with (all of it would throw it out, its spot
## turning so fast: a whirling spiral, the owner's answer of 2026-12-04, about a turn a second).
const BIRTH_SPIN: float = 0.3
const EMIT_FROM: float = 14.0
const EMIT_REACH: float = 1.6
const JITTER: float = 2.0
## How a mote falls (px/s): FALL_FAR at its spots' distance, up to FALL_NEAR at the rim; SWIRL of that
## round it the spots' way; its own speed turned to that at STEER a second (so it keeps its speed a
## while: a moving hole leaves it behind); TIGHT times all of it as a hole implodes or is gone (drawn
## in hard, no swirl). A mote older than MOTE_LIFE is gone (s).
const FALL_FAR: float = 16.0
const FALL_NEAR: float = 70.0
const SWIRL: float = 0.35
const STEER: float = 4.0
const TIGHT: float = 3.0
const MOTE_LIFE: float = 2.5
## A hole's speed counted at most (px/s): a match across a jump is never thrown after.
const MOST_SPEED: float = 200.0
## A new hole's motes are run on for WARM_TIME in WARM_STEPS steps as it is first seen (it is born
## with them already falling in).
const WARM_TIME: float = 0.6
const WARM_STEPS: int = 18
## The life their shade is read in (s; the kind's ramp over it): FAR_AGE at its spots, white-hot (0) at
## the rim.
const LIFE: float = 1.0
const FAR_AGE: float = 0.7

## How many holes it keeps the motes of at once.
var tracks: int = 0

## Each track: in use, seen this step (its hole drawn), seen before (its speed can be told), throwing
## (its hole not imploding), drawn in hard (imploding or gone); its hole's middle, speed, core and
## spots' distance; its colours; its turn's start (radians); motes owed (fractions of one) and thrown.
var _used: PackedByteArray = PackedByteArray()
var _seen: PackedByteArray = PackedByteArray()
var _known: PackedByteArray = PackedByteArray()
var _throwing: PackedByteArray = PackedByteArray()
var _tight: PackedByteArray = PackedByteArray()
var _at: PackedVector2Array = PackedVector2Array()
var _speed: PackedVector2Array = PackedVector2Array()
var _inner: PackedFloat32Array = PackedFloat32Array()
var _emit: PackedFloat32Array = PackedFloat32Array()
var _source: PackedInt32Array = PackedInt32Array()
var _core: PackedColorArray = PackedColorArray()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _owed: PackedFloat32Array = PackedFloat32Array()
var _thrown: PackedInt32Array = PackedInt32Array()
## Each track's seconds since its hole last moved (its speed is told over them, so a frame that
## draws its hole where it was, Feel faster than the game, never reads it as stopped), and its ring's
## next place to throw into.
var _since: PackedFloat32Array = PackedFloat32Array()
var _ring: PackedInt32Array = PackedInt32Array()
## Each mote (MOTES a track, track * MOTES + its ring place): alive, where, its speed, born (Feel's clock).
var _on: PackedByteArray = PackedByteArray()
var _place: PackedVector2Array = PackedVector2Array()
var _velocity: PackedVector2Array = PackedVector2Array()
var _born: PackedFloat32Array = PackedFloat32Array()
## Each mote's twinkle seed (`_hash` of its ring place and its track's turn), made as it is thrown.
var _twinkle: PackedFloat32Array = PackedFloat32Array()
## Each track's motes alive, and the ring places thrown into since it opened (its first `_high`: none
## past them is alive), so a step and a draw walk only those (many holes, each opened with its warm-up,
## are many motes a frame).
var _alive: PackedInt32Array = PackedInt32Array()
var _high: PackedInt32Array = PackedInt32Array()
## Motes alive now, of every track.
var alive: int = 0
## Whether the arms step and draw in the native module when it is loaded (`set_native`); the kernel
## (a `MoteKernel`), or null for the GDScript.
var native: bool = true
var _kernel: Object = null


## Room for `count` holes' motes at once.
func _init(count: int) -> void:
	tracks = count
	_used.resize(count)
	_seen.resize(count)
	_known.resize(count)
	_throwing.resize(count)
	_tight.resize(count)
	_at.resize(count)
	_speed.resize(count)
	_inner.resize(count)
	_emit.resize(count)
	_source.resize(count)
	_core.resize(count)
	_phase.resize(count)
	_owed.resize(count)
	_thrown.resize(count)
	_since.resize(count)
	_ring.resize(count)
	_alive.resize(count)
	_high.resize(count)
	_on.resize(count * MOTES)
	_place.resize(count * MOTES)
	_velocity.resize(count * MOTES)
	_born.resize(count * MOTES)
	_twinkle.resize(count * MOTES)
	set_native(native)


## Steps and draws in the native kernel when `on` and the module is loaded, else in GDScript. The
## kernel is handed the numbers it needs and checks the members it reads.
func set_native(on: bool) -> void:
	native = on
	_kernel = null
	var kernel: Object = NativeScript.mote_kernel() if on else null
	if kernel == null:
		return
	var placed: PlacedMotesScript = PlacedMotesScript.new()
	var wrong: PackedStringArray = kernel.call(&"check_hole_fields", self, placed)
	placed.free()
	if not kernel.call(&"configure_holes", native_numbers()):
		wrong.append("its numbers")
	if not wrong.is_empty():
		push_error("HoleArms: the native MoteKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
		return
	_kernel = kernel


## The numbers the native kernel is handed (`MoteKernel.configure_holes`).
static func native_numbers() -> Dictionary:
	return {
		"MOTES": MOTES, "ARMS": ARMS, "FALL_TIME": FALL_TIME, "ARM_SPIN": ARM_SPIN, "BIRTH_SPIN": BIRTH_SPIN,
		"JITTER": JITTER, "FALL_FAR": FALL_FAR, "FALL_NEAR": FALL_NEAR, "SWIRL": SWIRL, "STEER": STEER,
		"TIGHT": TIGHT, "MOTE_LIFE": MOTE_LIFE, "LIFE": LIFE, "FAR_AGE": FAR_AGE,
		"DRAW_STRIDE": MotesScript.DRAW_STRIDE, "ROW_VX": MotesScript.ROW_VX, "ROW_BORN": MotesScript.ROW_BORN,
		"ROW_X": MotesScript.ROW_X, "ROW_VY": MotesScript.ROW_VY, "ROW_VZ": MotesScript.ROW_VZ,
		"ROW_Y": MotesScript.ROW_Y, "ROW_SOURCE": MotesScript.ROW_SOURCE, "ROW_KIND": MotesScript.ROW_KIND,
		"ROW_LIFE": MotesScript.ROW_LIFE, "ROW_HEIGHT": MotesScript.ROW_HEIGHT, "ROW_CORE": MotesScript.ROW_CORE,
		"ROW_SEED": MotesScript.ROW_SEED, "SOURCE_CODE": MotesScript.SOURCE_CODE,
		"KIND_CODE": MotesScript.KIND_CODE, "LIFE_MAX": MotesScript.LIFE_MAX,
	}


## A new track for a hole first seen at Feel's clock `now` (its spots' turn starting by `key`), or -1
## with every track in use (that hole has no arms).
func open(now: float, key: float) -> int:
	for t in tracks:
		if _used[t] == 0:
			_used[t] = 1
			_seen[t] = 0
			_known[t] = 0
			_speed[t] = Vector2.ZERO
			_owed[t] = 0.0
			_thrown[t] = 0
			_since[t] = 0.0
			_ring[t] = 0
			# Two holes opened in one step turn and twinkle each its own way.
			_phase[t] = _hash(now + float(t), key, 4.0) * TAU
			for m in MOTES:
				_on[t * MOTES + m] = 0
			_alive[t] = 0
			_high[t] = 0
			return t
	return -1


## True while track `track` is in use (its hole drawn, or its motes still falling).
func is_open(track: int) -> bool:
	return track >= 0 and track < tracks and _used[track] == 1


## True once track `track`'s hole was drawn this step (`see`), until the step.
func is_seen(track: int) -> bool:
	return is_open(track) and _seen[track] == 1


## Track `track`'s hole drawn this step, `delta` seconds after the last: at `at`, its core `inner`
## and its spots `emit` out, throwing motes or not, drawn in hard or not, in its colours.
func see(track: int, at: Vector2, inner: float, emit: float, throwing: bool, tight: bool, source: int, core: Color, delta: float) -> void:
	if not is_open(track):
		return
	_since[track] = _since[track] + delta if _known[track] == 1 else 0.0
	if _known[track] == 1 and at != _at[track] and _since[track] > 0.0:
		_speed[track] = ((at - _at[track]) / _since[track]).limit_length(MOST_SPEED)
		_since[track] = 0.0
	_known[track] = 1
	_seen[track] = 1
	_at[track] = at
	_inner[track] = inner
	_emit[track] = emit
	_throwing[track] = 1 if throwing else 0
	_tight[track] = 1 if tight else 0
	_source[track] = source
	_core[track] = core


## A track just opened and seen at `now`: its motes run on for WARM_TIME before it (its hole still),
## `many` of them at most, so it is born already sucking motes in.
func warm(track: int, now: float, many: int) -> void:
	if not is_open(track):
		return
	var step: float = WARM_TIME / WARM_STEPS
	for n in WARM_STEPS:
		var at: float = now - WARM_TIME + step * (n + 1)
		if _kernel == null or not _kernel.call(&"hole_arms_step", self, at, step, many, track):
			_step_track(track, at, step, many)


## A step of every track at Feel's clock `now`, `delta` seconds on, `many` motes a hole at most: each
## seen one throws, each one's motes fall; a track not seen this step falls in hard to where its hole
## was and is let go once empty. Then each waits to be seen again.
func step(now: float, delta: float, many: int) -> void:
	if _kernel != null and _kernel.call(&"hole_arms_step", self, now, delta, many, -1):
		return
	alive = 0
	for t in tracks:
		if _used[t] == 0:
			continue
		if _seen[t] == 0:
			_throwing[t] = 0
			_tight[t] = 1
			_speed[t] = Vector2.ZERO
		_step_track(t, now, delta, many)
		var left: int = alive_of(t)
		if _seen[t] == 0 and left == 0:
			_used[t] = 0
		alive += left
		_seen[t] = 0


## Every mote gone (particles off): the tracks stay, their rings empty.
func clear_motes() -> void:
	_on.fill(0)
	_alive.fill(0)
	_high.fill(0)
	alive = 0


## Track `track`'s motes alive.
func alive_of(track: int) -> int:
	return _alive[track]


## Every mote alive drawn into `placed` (begun this frame) as kind `kind`, its shade by how near its
## hole's rim it is (`FAR_AGE` at its spots, white-hot at the rim).
func draw(placed: PlacedMotesScript, kind: int) -> void:
	placed.hold(alive)
	if _kernel != null and _kernel.call(&"hole_arms_draw", self, placed, kind):
		return
	for t in tracks:
		if _used[t] == 0 or _alive[t] == 0:
			continue
		var inner: float = _inner[t]
		var span: float = maxf(_emit[t] - inner, 1.0)
		var at: Vector2 = _at[t]
		var source: int = _source[t]
		var core: Color = _core[t]
		var first: int = t * MOTES
		for m in _high[t]:
			var i: int = first + m
			if _on[i] == 0:
				continue
			var place: Vector2 = _place[i]
			var out: float = clampf((place.distance_to(at) - inner) / span, 0.0, 1.0)
			placed.put(place, kind, source, core, FAR_AGE * out, _twinkle[i], LIFE, true)


## Mote `m` of track `track`: whether alive, where and its speed (for tests).
func mote(track: int, m: int) -> Vector4:
	var i: int = track * MOTES + m
	return Vector4(_place[i].x, _place[i].y, _velocity[i].x, _velocity[i].y) if _on[i] == 1 else Vector4(INF, INF, 0.0, 0.0)


## Track `track` at `now`, `delta` on: its spots throw what is owed (one each in turn, into the next
## free place of its ring, `many` places; none while all are falling), then its motes fall.
func _step_track(t: int, now: float, delta: float, many: int) -> void:
	if _throwing[t] == 1 and many > 0:
		_owed[t] += delta * float(many) / FALL_TIME
		var places: int = mini(many, MOTES)
		while _owed[t] >= 1.0:
			var i: int = -1
			for k in places:
				var place: int = (_ring[t] + k) % places
				if _on[t * MOTES + place] == 0:
					i = t * MOTES + place
					_ring[t] = (place + 1) % places
					break
			if i < 0:
				_owed[t] = 0.0
				break
			_owed[t] -= 1.0
			_throw(t, i, now)
	else:
		_owed[t] = 0.0
	if _alive[t] == 0:
		return
	var steer: float = 1.0 - exp(-STEER * delta * (TIGHT if _tight[t] == 1 else 1.0))
	var tight: bool = _tight[t] == 1
	var at: Vector2 = _at[t]
	var speed: Vector2 = _speed[t]
	var inner: float = _inner[t]
	var emit: float = _emit[t]
	var first: int = t * MOTES
	var reach: float = maxf(emit - inner, 1.0)
	for m in _high[t]:
		var i: int = first + m
		if _on[i] == 0:
			continue
		var offset: Vector2 = _place[i] - at
		# `fall`, written out here: a call a mote a frame was much of a hole's cost (the owner's
		# 2026-12-16 storm of holes); tests/gameplay/feel/test_hole_looks.gd holds the two together.
		var distance: float = maxf(offset.length(), 0.001)
		var falling: float = lerpf(FALL_NEAR, FALL_FAR, clampf((distance - inner) / reach, 0.0, 1.0))
		var inward: Vector2 = -offset / distance
		var wanted: Vector2 = inward * falling * TIGHT if tight else (inward + Vector2(offset.y, -offset.x) / distance * SWIRL) * falling
		var velocity: Vector2 = _velocity[i].lerp(wanted + speed, steer)
		_velocity[i] = velocity
		var next: Vector2 = offset + velocity * delta
		# In at its core, through its middle in one step, or too old: gone.
		if next.length() <= inner or next.dot(offset) <= 0.0 or now - _born[i] > MOTE_LIFE:
			_on[i] = 0
			_alive[t] -= 1
			continue
		_place[i] += velocity * delta


## A mote thrown into ring place `i` of track `t` at `now`: at the next spot in turn, jittered.
func _throw(t: int, i: int, now: float) -> void:
	var n: int = _thrown[t]
	_thrown[t] += 1
	var angle: float = spot_angle(n % ARMS, _phase[t], now)
	var jitter := Vector2(_hash(float(n), _phase[t], 5.0) - 0.5, _hash(float(n), _phase[t], 6.0) - 0.5) * 2.0 * JITTER
	var offset: Vector2 = Vector2(cos(angle), sin(angle)) * _emit[t] + jitter
	_on[i] = 1
	_alive[t] += 1
	_high[t] = maxi(_high[t], i - t * MOTES + 1)
	_twinkle[i] = _hash(float(i - t * MOTES), _phase[t], 3.0)
	_place[i] = _at[t] + offset
	_velocity[i] = birth_velocity(offset, _emit[t])
	_born[i] = now


## The motes each of `holes` holes drawn at once throws at most, `many` a hole on its own (the Effects
## row's share of MOTES): all of `many` up to SHARED_HOLES holes, then `many * SHARED_HOLES / holes`
## each (the owner, 2026-12-17: "Shared budget"), so a storm of holes steps and draws about as many arm
## motes as SHARED_HOLES holes. A hole's motes already falling go on falling: only its throws are fewer.
static func share_of(many: int, holes: int) -> int:
	if holes <= SHARED_HOLES:
		return many
	return mini(many, (many * SHARED_HOLES) / holes)


## How far out a hole of hit size `reach` (as drawn) has its spots.
static func emit_of(reach: float) -> float:
	return EMIT_FROM + EMIT_REACH * reach


## The angle of spot `arm` at Feel's clock `now`, its turn starting at `phase` (radians): ARMS of them a
## share of the round apart, going round ARM_SPIN turns a second the way the angle falls.
static func spot_angle(arm: int, phase: float, now: float) -> float:
	return phase - now * ARM_SPIN * TAU + float(arm) * TAU / ARMS


## The way round a hole its spots go, at `offset` from its middle (a unit vector; the angle falling).
static func spin_way(offset: Vector2) -> Vector2:
	return Vector2(offset.y, -offset.x) / maxf(offset.length(), 0.001)


## A mote's speed as it is thrown at `offset` from its hole's middle, its spots `emit` out: BIRTH_SPIN
## of its spot's turn, and FALL_FAR in. It leaves the hole's own drift behind (a moving hole trails its arms).
static func birth_velocity(offset: Vector2, emit: float) -> Vector2:
	var inward: Vector2 = -offset / maxf(offset.length(), 0.001)
	return spin_way(offset) * ARM_SPIN * TAU * emit * BIRTH_SPIN + inward * FALL_FAR


## A falling mote's next speed, at `offset` from its hole's middle with speed `velocity`, its hole
## moving at `hole_speed` with its core `inner` and its spots `emit` out; `steer` the share of the way
## turned this step to the speed it falls at there (FALL_FAR at its spots up to FALL_NEAR at the rim,
## SWIRL of it round the spots' way, on top of the hole's drift); `tight` (imploding or gone) TIGHT times
## as fast and straight in.
static func fall(offset: Vector2, velocity: Vector2, hole_speed: Vector2, inner: float, emit: float, steer: float, tight: bool) -> Vector2:
	var distance: float = maxf(offset.length(), 0.001)
	var out: float = clampf((distance - inner) / maxf(emit - inner, 1.0), 0.0, 1.0)
	var speed: float = lerpf(FALL_NEAR, FALL_FAR, out)
	var inward: Vector2 = -offset / distance
	var wanted: Vector2 = inward * speed * TIGHT if tight else (inward + spin_way(offset) * SWIRL) * speed
	return velocity.lerp(wanted + hole_speed, steer)


## A number in [0, 1) from three numbers: the same every frame for the same ones.
static func _hash(a: float, b: float, c: float) -> float:
	var s: float = sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453
	return s - floorf(s)
