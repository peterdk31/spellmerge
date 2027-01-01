extends Node2D
## Every wind-up's gathering on the staff tip (the owner, 2026-12-07: "Can we make the enemies staff
## wind_up animation more visual and easier to read?"): for any caster, enemies, bosses, wizards and
## souls, while a cast winds up its staff tip gathers and glows, and flashes once just before it lets go.
##
## - **Gathering motes:** motes in the cast's colours (its element's, else its caster's: the mote
##   shader's ramp of the cast's tint, `Motes.spell_source`) are drawn in from round the tip and gone
##   into it, faster (`pace_at`) and denser (`density_at`) as the release nears. A carrier card's own
##   wind-up look (`wind_looks.gd`: the black hole's spiral) takes its place for its share: no gathering
##   mote is born while one shows (`quiet`), and those in flight fall on in.
## - **Glow and 'now' flash:** a soft round of light on the tip (an effect's glow, docs/STYLE.md,
##   "Smooth"; the art stays crisp), brighter and wider as the wind-up runs (`glow_at`), and a flash a
##   moment before its release (`flash_at`: FLASH_LEAD seconds before, FLASH_WIDTH wide), whiter as it
##   peaks. None of the flash with the screen-flash setting off (`flash_on`): the glow alone.
##
## Driven only by how far the wind-up has got: its seconds and what it has left (`Spells.cooldown_left`,
## asked of the runtime's view each frame as the lanes ask: a chill stretches it, a freeze holds it),
## never by its cards. Every change is eased from the last, never in one frame: its glow fades in from
## nothing, and as the cast leaves or is cancelled it fades out where the tip last was (FADE_TIME) while
## its motes in flight fall on in.
##
## **A crowd** (20 and more winding up at once): every wind-up keeps its glow (the cue that reads), and
## the motes are shared: BUDGET (the Effects row's `wind_motes` share of it) over the wind-ups winding,
## at most MOTES each, so a crowd shows fewer motes a tip rather than a haze. A mote takes its tip's
## share as it is born, so a crowd growing thins the tips as their motes come round, never at once.
## MOST wind-ups at once; one more past them shows nothing (the oldest is never cut short).
##
## View only: it reads the runtime's view (where the tip is, whether it still winds, what is left) and
## keeps nothing the simulation reads. Sized once; allocates nothing a frame. Its motes are drawn through
## `placed_motes.gd` (sub-pixel, as the spirals'), none with particles off; its glows in one batch.

const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## The glow's art (a soft round, white at its middle and nothing at its rim, GLOW_ART_PIXELS wide) and
## how it is added to what is under it.
const GLOW_ART: GradientTexture2D = preload("res://gameplay/feel/wind_glow.tres")
const GLOW_BLEND: CanvasItemMaterial = preload("res://gameplay/feel/wind_glow_blend.tres")

## The most wind-ups shown at once, and the motes of one at most.
const MOST: int = 48
const MOTES: int = 12
## The motes a frame shared by every wind-up winding (the Effects row's share of it).
const BUDGET: int = 160
## The share of a tip's motes shown at its wind-up's start and its end (`density_at`).
const DENSITY_FROM: float = 0.35
const DENSITY_TO: float = 1.0
## How many times a second a mote comes round (born at the rim, gone into the tip): PACE_FROM at the
## start, PACE_TO at the end, eased in (`pace_at`); a short wind-up at least SHORT_ROUNDS rounds over
## its seconds, so its motes reach the tip before it lets go.
const PACE_FROM: float = 1.4
const PACE_TO: float = 4.0
const SHORT_ROUNDS: float = 1.2
## Where its motes are born: REACH_FROM pixels from the tip at the start, REACH_TO by the end (it
## tightens as it nears), and how far round the tip a mote turns on its way in (radians).
const REACH_FROM: float = 15.0
const REACH_TO: float = 10.0
const SWIRL: float = 1.1
## A mote's shade (`PlacedMotes.put`): FAR_AGE of LIFE at the rim, white-hot at the tip.
const LIFE: float = 1.0
const FAR_AGE: float = 0.75
const KIND: StringName = &"hole_drift"
## The glow: its width (pixels) and strength at the start and the end (eased in, `glow_at`), and its
## flash's extra width and strength at its peak.
const GLOW_SIZE_FROM: float = 6.0
const GLOW_SIZE_TO: float = 14.0
const GLOW_FROM: float = 0.1
const GLOW_TO: float = 0.55
const FLASH_SIZE: float = 10.0
const FLASH_STRENGTH: float = 0.6
## The flash: its peak this many seconds before the release, and its half-width (seconds; a wind-up
## shorter than FLASH_SHORT has a narrower one, a share of its seconds).
const FLASH_LEAD: float = 0.06
const FLASH_WIDTH: float = 0.045
const FLASH_SHORT: float = 0.3
## How long a glow takes to fade in from nothing at a wind-up's start (seconds; a short wind-up's too).
const GLOW_IN: float = 0.08
## How long a glow takes to fade once its cast has left or was cancelled (seconds).
const FADE_TIME: float = 0.18
## A wind-up shorter than this gathers no motes (glow and flash only; seconds).
const MIN_SECONDS: float = 0.1
## The motes draw with every other mote (Spectacle's MOTE_Z), over the spell light (its LIGHT_Z, one
## under). The glow shares their z, so it is over the light too, and lies under them by tree order
## (its node is added first; Godot draws an equal z in tree order).
const MOTE_Z: int = SpectacleScript.MOTE_Z
const GLOW_Z: int = MOTE_Z

enum State { FREE, WINDING, FADING }

## Each wind-up: its state, caster and staff, seconds, how far through (0-1) and its seconds left,
## its own clock (rounds), whether a card's look shows now, its tip, colours (motes' source and core,
## the glow's), its glow and flash as last drawn, its fade (1 to 0) and its own seed.
var _state: PackedByteArray = PackedByteArray()
var _caster: PackedInt32Array = PackedInt32Array()
var _staff: PackedInt32Array = PackedInt32Array()
var _total: PackedFloat32Array = PackedFloat32Array()
var _through: PackedFloat32Array = PackedFloat32Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _clock: PackedFloat32Array = PackedFloat32Array()
var _quiet: PackedByteArray = PackedByteArray()
var _tip: PackedVector2Array = PackedVector2Array()
var _source: PackedInt32Array = PackedInt32Array()
var _core: PackedColorArray = PackedColorArray()
var _glow_colour: PackedColorArray = PackedColorArray()
var _glow: PackedFloat32Array = PackedFloat32Array()
var _flash: PackedFloat32Array = PackedFloat32Array()
var _fade: PackedFloat32Array = PackedFloat32Array()
var _seed: PackedFloat32Array = PackedFloat32Array()
## Each mote (MOTES a wind-up, wind-up * MOTES + n): the round it was last born in, and whether it
## shows in that round (decided as it is born).
var _round: PackedInt32Array = PackedInt32Array()
var _shown: PackedByteArray = PackedByteArray()
var _begins: int = 0
## Feel's clock at the last step (-1: none yet).
var _last_now: float = -1.0
var _placed: PlacedMotesScript = null
var _glows: MultiMeshInstance2D = null
var _glow_buffer: PackedFloat32Array = PackedFloat32Array()

## The spell runtime (`Spells`, or a view of it), asked whether a staff winds, what it has left and
## where its tip is.
var spells: Object = null
## Where the staff tip `tip` of `caster` is drawn: (caster, tip, staff) -> Vector2 (`FeelCasts.drawn_tip`; not set:
## where it is).
var drawn_tip: Callable = Callable()
## Whether a card's own look shows on a wind-up now: (caster, staff, seconds run) -> bool
## (`WindLooks.shows_at`); none: never.
var quiet: Callable = Callable()
## The screen-flash setting (`Feel.flash_enabled`): off, no flash, the glow alone.
var flash_on: bool = true
## The last step's counts (for tests and the owner's counts): motes drawn, glows drawn.
var motes_placed: int = 0
var glows_drawn: int = 0
## Whether no wind-up is shown, and the last step drew none (`begin` ends it).
var _rests: bool = false


func _init() -> void:
	name = "WindGathers"
	_state.resize(MOST)
	_caster.resize(MOST)
	_caster.fill(-1)
	_staff.resize(MOST)
	_staff.fill(-1)
	_total.resize(MOST)
	_through.resize(MOST)
	_left.resize(MOST)
	_clock.resize(MOST)
	_quiet.resize(MOST)
	_tip.resize(MOST)
	_source.resize(MOST)
	_core.resize(MOST)
	_glow_colour.resize(MOST)
	_glow.resize(MOST)
	_flash.resize(MOST)
	_fade.resize(MOST)
	_seed.resize(MOST)
	_round.resize(MOST * MOTES)
	_shown.resize(MOST * MOTES)
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	_glow_buffer.resize(MOST * 12)
	_glows = MultiMeshInstance2D.new()
	_glows.name = "Glows"
	_glows.multimesh = multimesh
	_glows.texture = GLOW_ART
	_glows.material = GLOW_BLEND
	_glows.top_level = true
	_glows.z_index = GLOW_Z
	_glows.visible = false
	add_child(_glows)
	# Room for every wind-up's motes at once (fading ones' too), sized once; after the glows, so drawn
	# over them at the same z.
	_placed = PlacedMotesScript.new(MOTE_Z, "GatherMotes", MOST * MOTES)
	add_child(_placed)


## A wind-up of `caster`'s staff `staff` began, `seconds` long, its tip at `at`: its motes from
## `source` (`Motes.spell_source`) in `core` (its tint), its glow in `glow` (`glow_colour`). A new
## wind-up of the same staff ends the one before it, which fades on where it is.
func begin(caster: int, staff: int, seconds: float, at: Vector2, source: int, core: Color, glow: Color) -> void:
	if caster < 0 or staff < 0 or seconds <= 0.0 or not at.is_finite():
		return
	for s in MOST:
		if _state[s] == State.WINDING and _caster[s] == caster and _staff[s] == staff:
			# The one before it is over: it fades on where it is, never cut short.
			_state[s] = State.FADING
	var slot: int = _free()
	if slot < 0:
		return
	_glow[slot] = 0.0
	_flash[slot] = 0.0
	_clock[slot] = 0.0
	_begins += 1
	_seed[slot] = fposmod(float(_begins) * 0.618034, 1.0)
	for n in MOTES:
		# Each mote is shown from its next round on, born at the rim: none appears midway.
		_round[slot * MOTES + n] = _round_of(slot, n)
		_shown[slot * MOTES + n] = 0
	_state[slot] = State.WINDING
	_rests = false
	_caster[slot] = caster
	_staff[slot] = staff
	_total[slot] = seconds
	_through[slot] = 0.0
	_left[slot] = seconds
	_quiet[slot] = 0
	_tip[slot] = at
	_source[slot] = source
	_core[slot] = core
	_glow_colour[slot] = glow
	_fade[slot] = 1.0


## A free place, else -1.
func _free() -> int:
	for s in MOST:
		if _state[s] == State.FREE:
			return s
	return -1


## Feel's step at its clock `now`: each wind-up read, its glow and motes drawn; its motes into `pool`
## (null: particles off, none drawn) at `share` of BUDGET (the Effects row's `wind_motes`).
func step(now: float, pool: MotesScript, share: float) -> void:
	var delta: float = clampf(now - _last_now, 0.0, 0.1) if _last_now >= 0.0 else 0.0
	_last_now = now
	if _rests:
		return
	var seen: Object = SpellsView.seen_of(spells)
	var winding: int = 0
	for s in MOST:
		if _state[s] == State.WINDING:
			if seen == null or not bool(seen.call(&"is_winding", _caster[s], _staff[s])):
				# It left, or was cancelled: its glow fades where the tip was, its motes fall on in.
				_state[s] = State.FADING
				continue
			winding += 1
			_left[s] = maxf(float(seen.call(&"cooldown_left", _caster[s], _staff[s])), 0.0)
			var run: float = maxf(_total[s] - _left[s], 0.0)
			_through[s] = clampf(run / _total[s], 0.0, 1.0)
			_quiet[s] = 1 if quiet.is_valid() and bool(quiet.call(_caster[s], _staff[s], run)) else 0
			var tip: Vector2 = SpellsView.cast_from(seen, _caster[s], _staff[s])
			if tip.is_finite():
				_tip[s] = drawn_tip.call(_caster[s], tip, _staff[s]) if drawn_tip.is_valid() else tip
	# The motes a tip may show, the frame's share over the wind-ups winding.
	var most: int = 0
	if pool != null and winding > 0:
		most = clampi(int(floorf(float(BUDGET) * clampf(share, 0.0, 1.0) / float(winding))), 0, MOTES)
	var drawing: bool = _placed.begin(pool, now)
	var kind: int = pool.kind_index(KIND) if drawing else -1
	glows_drawn = 0
	for s in MOST:
		if _state[s] == State.FREE:
			continue
		var winds: bool = _state[s] == State.WINDING
		if winds:
			_clock[s] += delta * pace_at(_through[s], _total[s])
			_glow[s] = glow_at(_through[s]) * smoothstep(0.0, GLOW_IN, _total[s] * _through[s])
			_flash[s] = flash_at(_left[s], _total[s]) if flash_on else 0.0
		else:
			# Falling on in at its last pace; the glow fading.
			_clock[s] += delta * pace_at(1.0, _total[s])
			_fade[s] = maxf(_fade[s] - delta / FADE_TIME, 0.0)
		var flying: int = _step_motes(s, winds, most if winds and _total[s] >= MIN_SECONDS else 0, kind)
		_put_glow(s)
		if not winds and _fade[s] <= 0.0 and flying == 0:
			_state[s] = State.FREE
			_caster[s] = -1
			_staff[s] = -1
	_placed.finish()
	motes_placed = _placed.rows
	_finish_glows()
	# Every slot free and nothing drawn: nothing to do until the next wind-up begins.
	_rests = motes_placed == 0 and glows_drawn == 0 and playing() == 0


## Wind-up `s`'s motes stepped and placed (`kind` -1: not drawn): a mote coming round to a new round
## is shown in it only while its wind-up winds, no card's look shows and it is one of its `most`
## (`density_at` of them); how many are in flight.
func _step_motes(s: int, winds: bool, most: int, kind: int) -> int:
	var shown: int = ceili(float(most) * density_at(_through[s])) if winds and _quiet[s] == 0 else 0
	var reach: float = lerpf(REACH_FROM, REACH_TO, _through[s])
	var flying: int = 0
	for n in MOTES:
		var i: int = s * MOTES + n
		var u: float = _clock[s] + _offset(s, n)
		var round_now: int = floori(u)
		if round_now != _round[i]:
			_round[i] = round_now
			_shown[i] = 1 if n < shown else 0
		if _shown[i] == 0:
			continue
		flying += 1
		if kind < 0:
			continue
		var phase: float = u - float(round_now)
		# Slow from the rim, then all at once into the tip.
		var distance: float = reach * (1.0 - phase * phase)
		var angle: float = _angle_of(s, n, round_now) + SWIRL * phase
		_placed.put(_tip[s] + Vector2.from_angle(angle) * distance, kind, _source[s], _core[s], FAR_AGE * LIFE * (1.0 - phase), _offset(s, n), LIFE, true)
	return flying


## Mote `n` of wind-up `s`'s place in its rounds (0-1): spread evenly round, each wind-up its own.
func _offset(s: int, n: int) -> float:
	return fposmod(_seed[s] + float(n) * 0.618034 + float(n) / float(MOTES), 1.0)


## The round mote `n` of wind-up `s` is in now.
func _round_of(s: int, n: int) -> int:
	return floori(_clock[s] + _offset(s, n))


## Where round `round_now` of mote `n` of wind-up `s` comes from (radians): scattered, each round anew.
func _angle_of(s: int, n: int, round_now: int) -> float:
	var h: float = sin(float(round_now) * 12.9898 + float(n) * 78.233 + _seed[s] * 37.719) * 43758.5453
	return (h - floorf(h)) * TAU


## Wind-up `s`'s glow into the batch: its strength (its fade) and flash, whiter as the flash peaks.
func _put_glow(s: int) -> void:
	var strength: float = (_glow[s] + FLASH_STRENGTH * _flash[s]) * _fade[s]
	if strength <= 0.002:
		return
	var size: float = lerpf(GLOW_SIZE_FROM, GLOW_SIZE_TO, _glow[s] / GLOW_TO) + FLASH_SIZE * _flash[s]
	var colour: Color = _glow_colour[s].lerp(Palette.WHITE_HOT, clampf(_flash[s], 0.0, 1.0) * 0.6)
	var i: int = glows_drawn * 12
	_glow_buffer[i] = size
	_glow_buffer[i + 1] = 0.0
	_glow_buffer[i + 2] = 0.0
	_glow_buffer[i + 3] = _tip[s].x
	_glow_buffer[i + 4] = 0.0
	_glow_buffer[i + 5] = size
	_glow_buffer[i + 6] = 0.0
	_glow_buffer[i + 7] = _tip[s].y
	_glow_buffer[i + 8] = colour.r
	_glow_buffer[i + 9] = colour.g
	_glow_buffer[i + 10] = colour.b
	_glow_buffer[i + 11] = clampf(strength, 0.0, 1.0)
	glows_drawn += 1


func _finish_glows() -> void:
	if glows_drawn == 0:
		_glows.visible = false
		return
	_glows.multimesh.buffer = _glow_buffer
	_glows.multimesh.visible_instance_count = glows_drawn
	_glows.visible = true


## The share of a tip's motes shown `through` its wind-up (0 to 1): denser as it nears its end.
static func density_at(through: float) -> float:
	return lerpf(DENSITY_FROM, DENSITY_TO, clampf(through, 0.0, 1.0))


## How many rounds a second its motes come `through` a wind-up of `seconds` (eased in: quicker and
## quicker as the release nears); a short wind-up's at least SHORT_ROUNDS over its seconds.
static func pace_at(through: float, seconds: float) -> float:
	var t: float = clampf(through, 0.0, 1.0)
	var from: float = maxf(PACE_FROM, SHORT_ROUNDS / maxf(seconds, 0.01))
	return lerpf(from, maxf(PACE_TO, from), t * t)


## The glow's strength `through` a wind-up (0 to 1): from GLOW_FROM to GLOW_TO, eased in (it fades in
## from nothing over its first GLOW_IN seconds, `step`).
static func glow_at(through: float) -> float:
	var t: float = clampf(through, 0.0, 1.0)
	return lerpf(GLOW_FROM, GLOW_TO, t * t)


## The 'now' flash (0 to 1) with `left` seconds of a wind-up of `seconds` to go: a smooth rise and
## fall peaking FLASH_LEAD before the release (narrower in a short wind-up), nothing far from it.
static func flash_at(left: float, seconds: float) -> float:
	var narrow: float = clampf(seconds / FLASH_SHORT, 0.25, 1.0)
	var width: float = FLASH_WIDTH * narrow
	var off: float = (maxf(left, 0.0) - FLASH_LEAD * narrow) / width
	return exp(-off * off)


## The glow's colour of a cast tinted `tint` (white: no element) by a caster of ramp `ramp` and
## packed `look`: the light shade of the palette's material nearest the element's tint, else the
## caster's own (a seat's hat ramp, the enemies' Blight).
static func glow_colour(tint: Color, ramp: int, look: int) -> Color:
	if not tint.is_equal_approx(Color.WHITE):
		var best: Color = tint
		var nearest: float = INF
		for material: StringName in Palette.MATERIALS:
			var shades: Array = Palette.MATERIALS[material]
			for shade: Color in shades:
				var d: float = Vector3(shade.r - tint.r, shade.g - tint.g, shade.b - tint.b).length_squared()
				if d < nearest:
					nearest = d
					best = shades[2] as Color
		return best
	var seat: bool = ramp >= 0 and ramp < ActorsScript.SEATS and (look & MotesScript.LOOK_ENEMY_RAMP) == 0
	return (Palette.MATERIALS[StringName("player_%d" % (ramp + 1)) if seat else &"blight"] as Array)[2] as Color


## How many wind-ups it shows now (winding, or fading), and how many still wind.
func playing() -> int:
	var count: int = 0
	for s in MOST:
		if _state[s] != State.FREE:
			count += 1
	return count


func winding() -> int:
	var count: int = 0
	for s in MOST:
		if _state[s] == State.WINDING:
			count += 1
	return count


## The place of the wind-up of `caster`'s staff `staff`: the one winding, else one fading; -1 for none.
func _slot_of(caster: int, staff: int) -> int:
	var fading: int = -1
	for s in MOST:
		if _state[s] != State.FREE and _caster[s] == caster and _staff[s] == staff:
			if _state[s] == State.WINDING:
				return s
			fading = s
	return fading


## Where the wind-up of `caster`'s staff `staff` gathers now (INF: none).
func tip_of(caster: int, staff: int) -> Vector2:
	var slot: int = _slot_of(caster, staff)
	return _tip[slot] if slot >= 0 else Vector2.INF


## The glow of the wind-up of `caster`'s staff `staff` as last drawn: Vector3(glow, flash, fade);
## Vector3.ZERO for none (for tests).
func glow_of(caster: int, staff: int) -> Vector3:
	var s: int = _slot_of(caster, staff)
	return Vector3(_glow[s], _flash[s], _fade[s]) if s >= 0 else Vector3.ZERO


## The glow's colour of the wind-up of `caster`'s staff `staff` (transparent for none; for tests).
func colour_of(caster: int, staff: int) -> Color:
	var s: int = _slot_of(caster, staff)
	return _glow_colour[s] if s >= 0 else Color.TRANSPARENT


## The motes of the wind-up of `caster`'s staff `staff` in flight now (for tests).
func motes_of(caster: int, staff: int) -> int:
	var s: int = _slot_of(caster, staff)
	if s < 0:
		return 0
	var count: int = 0
	for n in MOTES:
		count += _shown[s * MOTES + n]
	return count
