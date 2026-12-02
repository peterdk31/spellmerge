extends Node2D
## Telegraph lanes: a cue's `lane` parts (`CueBase`, "part": "lane"; docs/milestones/cast-timing.md,
## T6b). While a cast winds up, a lane runs from its caster's staff tip along its live aim (the aim
## follows the caster until the cast leaves, owner 2026-11-06), as long as its carrier reaches and
## as wide as it hits (widening to its cone's width at its far end for a cone, a spray's:
## `Spells.carrier_lane`; as wide as its caster's body strikes and that much longer for a move
## that strikes what its body meets, a dash's pass: `Spells.carrier_pass`, the owner 2026-11-18),
## in the cast's tint: its arrowhead grows and
## the lane brightens as the wind-up runs out (`telegraph.gdshader`). It ends the step the cast
## leaves or is cancelled (`Spells.is_winding`), so it always shows a cast that comes. A carrier
## that is not aimed (a nova, an orbit) shows none. A move that strikes only where it sets its
## caster down (a leap; `Spells.carrier_landing`) shows a ring on the floor there in place of a
## lane, as wide as it will strike (the owner, 2026-11-30: "a ring on the floor where the enemy will
## land"): it follows the aim while the cast winds up, a second ring closing on its edge, and stays,
## whole, where the jump really goes (a homing one's target) until its caster lands, moving there by
## whole pixels (`RING_SPEED`). A leap whose landing only its leaving picks (a homing one,
## `SpellsView.carrier_lands_on_target`) has none to mark while it winds up, and the ring never shows
## a false one (the owner, 2026-12-02): the same ring is round its caster's feet then, closing as the
## wind-up runs out, and as the cast leaves it runs to the landing by whole pixels, over at least
## `CHANGE_FRAMES` frames. A ring never goes in one frame (docs/STYLE.md, "Smooth"; the owner,
## 2026-12-02): when its caster lands, or its cast is cancelled, its caster dies or is freed, or a
## new cast of the same staff takes its place, it closes where it is, the whole ring smaller by
## whole pixels each frame onto its middle, over `END_TIME` and at least `END_FRAMES` frames, and
## only then goes; a ring that closes answers for no caster any more, so the next ring of the same
## caster (a second hop's) opens beside it. When its caster's AI locks its aim (`beat`,
## boss plan OB14) the lane flashes for BEAT_TIME, and from then on it no longer turns.
##
## It reads the runtime (`Spells`: where the caster holds its staff and aims, the carrier's reach,
## whether it still winds up) and keeps nothing the simulation reads. Feel owns one and steps it once
## a frame. Allocation-free after its sprites are made.

const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const TELEGRAPH_SHADER: Shader = preload("res://gameplay/feel/telegraph.gdshader")
const RING_SHADER: Shader = preload("res://gameplay/feel/telegraph_ring.gdshader")
const BEAM_TEXTURE: Texture2D = preload("res://art/vfx/beam.svg")

## The most lanes at once; one more takes the place of the oldest.
const MOST: int = 32
## The lane starts this far past the staff tip, so it never covers the caster's own hand.
const START: float = 4.0
## A sprite's region height (its texture's), with the lane in its middle; a cone's wider than
## `NEAR_MOST` is taller, up to twice `LANE_MOST` and its glow.
const HEIGHT: float = 32.0
## The widest a lane is drawn either side of its middle (pixels; the shader's `LANE_MOST`).
const LANE_MOST: float = 72.0
## The widest a lane is at its caster's end (pixels either side; as ever, before cones), but a
## body's pass, which is as wide all along (up to `LANE_MOST`).
const NEAR_MOST: float = 14.0
## Pixels of glow drawn past a lane's edge.
const GLOW: float = 4.0
## The lane is the hit width of what is coming plus this margin, either side half of it.
const LANE_MARGIN: float = 8.0
## How much lighter than the tint the lane's light shade is.
const LIGHTER: float = 0.45
## Seconds the beat of a lock flashes the lane (`beat`).
const BEAT_TIME: float = 0.2
## How fast a landing ring moves to where its jump goes once that is known (pixels a second).
const RING_SPEED: float = 720.0
## The fewest frames a ring round its caster's feet takes to its landing as the cast leaves
## (docs/STYLE.md, "Smooth": at least 3 frames between two looks).
const CHANGE_FRAMES: int = 4
## A ring that ends closes onto its middle over this long, and never in fewer frames than
## `END_FRAMES` ("Smooth": at least 3 frames between two looks), a whole pixel or more smaller each
## frame; it goes once it would be narrower than `END_LEAST` (the least the shader draws). A ring
## under `END_LEAST + END_FRAMES` pixels wide has fewer whole pixels to close by than that, so fewer
## frames (no leap's is: a landing strikes far wider). And with `MOST` lanes under way one more still
## takes the oldest's place at once, as ever, closing or not.
const END_TIME: float = 0.12
const END_FRAMES: int = 4
const END_LEAST: float = 2.0

## The spell runtime (`Spells`), read only: asked as a lane starts how wide its caster's body
## strikes (`carrier_pass`), and each frame where its landing ring goes (`carrier_landing`). What
## the lane asks of the spell alone (its reach, its radius) is asked of the runtime's view (`_seen`).
var spells: Node = null
## What answers the staffs' numbers each frame (a wind-up, its seconds left, a caster's aim): the
## runtime's view (`SpellsView.seen_of`), taken as a lane starts and each step (`play`, `step`: the
## only callers of `_place` and `_place_ring`, which ask it).
var _seen: Object = null
## The z a lane of a body's pass (a dash's) is drawn at: on the floor, under every body, as if
## painted on the ground its caster will cross (the owner, 2026-11-18). Feel sets it (its marks'
## z). Any other lane, a shot's, is drawn at this node's own z, over the bodies.
var floor_z: int = 0

## The lanes under way: the first `count` of each list.
var count: int = 0
var _sprites: Array[Sprite2D] = []
var _caster: PackedInt32Array = PackedInt32Array()
var _staff: PackedInt32Array = PackedInt32Array()
var _total: PackedFloat32Array = PackedFloat32Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
## Each lane's cast, and for a landing ring how wide it is (0: a lane) and where it is drawn now.
var _tag: PackedInt64Array = PackedInt64Array()
var _ring: PackedFloat32Array = PackedFloat32Array()
var _ring_at: PackedVector2Array = PackedVector2Array()
## For a ring: 1 while it is round its caster's feet, its landing not picked yet (a homing leap
## winding up); and the most pixels a frame it moves (0: no such limit), set as it leaves for its
## landing.
var _feet: PackedByteArray = PackedByteArray()
var _ring_step: PackedFloat32Array = PackedFloat32Array()
## For a ring that ends: how wide it is drawn now, closing (0: it does not end). Such a lane answers
## for no caster (`_at_of`) and asks nothing of the runtime.
var _end: PackedFloat32Array = PackedFloat32Array()
## Seconds left of each lane's beat (0: none).
var _beat: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	# Compiled before the first room, as every shader is (core/README.md, "The shot shaders").
	ShaderWarmupScript.want(TELEGRAPH_SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(RING_SHADER, ShaderWarmupScript.RECT)
	_tag.resize(MOST)
	_ring.resize(MOST)
	_ring_at.resize(MOST)
	_feet.resize(MOST)
	_ring_step.resize(MOST)
	_end.resize(MOST)
	_caster.resize(MOST)
	_staff.resize(MOST)
	_total.resize(MOST)
	_reach.resize(MOST)
	_beat.resize(MOST)
	for i in MOST:
		var sprite := Sprite2D.new()
		sprite.texture = BEAM_TEXTURE
		sprite.centered = false
		sprite.region_enabled = true
		sprite.visible = false
		var material := ShaderMaterial.new()
		material.shader = TELEGRAPH_SHADER
		sprite.material = material
		add_child(sprite)
		_sprites.append(sprite)


## A lane for the cast `tag` of `caster` winding up for `seconds`, in `tint`, `reach` times as long
## as its carrier reaches. A new lane of the same caster's staff takes over its old one. `landing` is
## its landing ring (`Spells.carrier_landing`) as the wind-up was sent; INF reads it now.
func play(caster: int, tag: int, seconds: float, tint: Color, reach: float, landing: Vector3 = Vector3.INF) -> void:
	if spells == null or seconds <= 0.0 or _sprites.is_empty():
		return
	_seen = SpellsView.seen_of(spells)
	# A body's pass (a dash's) strikes as wide as the body all along its way, and as far past its end.
	var wide: float = float(spells.call("carrier_pass", tag, caster))
	var length: float = float(_seen.call("carrier_reach", tag)) * maxf(reach, 0.0)
	if wide > 0.0:
		length = (float(_seen.call("carrier_pass_length", tag)) + wide) * maxf(reach, 0.0)
	# A move that strikes where it lands shows a ring there, whatever its reach along the aim.
	if not landing.is_finite():
		landing = spells.call("carrier_landing", tag, caster)
	if landing.z <= 0.0 and length <= START:
		return
	var staff: int = SpellTag.staff_of(tag)
	var at: int = _at_of(caster, staff)
	# A ring taken over closes where it is, and the new lane is another (a second hop's wind-up).
	if at >= 0 and _begin_end(at):
		at = -1
	if at < 0:
		if count < MOST:
			at = count
			count += 1
		else:
			at = 0
	_caster[at] = caster
	_staff[at] = staff
	_total[at] = seconds
	_reach[at] = length
	_beat[at] = 0.0
	_tag[at] = tag
	_ring[at] = landing.z
	_ring_at[at] = Vector2(landing.x, landing.y)
	_feet[at] = 0
	_ring_step[at] = 0.0
	_end[at] = 0.0
	if landing.z > 0.0:
		_feet[at] = 1 if bool(_seen.call("carrier_lands_on_target", tag)) else 0
		_play_ring(at, tint)
		return
	var sprite: Sprite2D = _sprites[at]
	var run: float = length - START
	var radius: float = float(_seen.call("carrier_radius", tag))
	var lane: float = float(_seen.call("carrier_lane", tag))
	var near: float = minf(radius + LANE_MARGIN * 0.5, NEAR_MOST)
	# Only a cone widens (its lane wider than its hit radius); any other lane is as wide all along.
	var far: float = maxf(lane + LANE_MARGIN * 0.5, near) if lane > radius else near
	if wide > 0.0:
		# Exactly its pass, no margin: its dotted edge is where it strikes.
		near = minf(wide, LANE_MOST)
		far = near
	# The sprites change places as lanes go (`_remove`), so each lane sets its own.
	sprite.z_as_relative = wide <= 0.0
	sprite.z_index = floor_z if wide > 0.0 else 0
	# Tall enough for its widest end and its glow, its middle kept on the texture's middle row.
	var high: float = HEIGHT if far <= NEAR_MOST else maxf(HEIGHT, 2.0 * ceilf(minf(far, LANE_MOST) + GLOW))
	sprite.offset = Vector2(START, -high * 0.5)
	sprite.region_rect = Rect2(0.0, (HEIGHT - high) * 0.5, run, high)
	var material: ShaderMaterial = sprite.material as ShaderMaterial
	material.shader = TELEGRAPH_SHADER
	material.set_shader_parameter(&"ramp_base", tint)
	material.set_shader_parameter(&"ramp_light", tint.lerp(Color.WHITE, LIGHTER))
	material.set_shader_parameter(&"beam_length", run)
	material.set_shader_parameter(&"telegraph_lane", near)
	material.set_shader_parameter(&"telegraph_lane_end", far)
	material.set_shader_parameter(&"telegraph_progress", 0.0)
	material.set_shader_parameter(&"telegraph_beat", 0.0)
	_place(at)


## Lane `at` is a landing ring `_ring[at]` pixels wide, in `tint`: its sprite a square round it, on
## the floor under the bodies.
func _play_ring(at: int, tint: Color) -> void:
	var sprite: Sprite2D = _sprites[at]
	var side: float = 2.0 * ceilf(_ring[at] + GLOW)
	sprite.z_as_relative = false
	sprite.z_index = floor_z
	sprite.rotation = 0.0
	sprite.offset = Vector2(-side * 0.5, -side * 0.5)
	sprite.region_rect = Rect2(0.0, 0.0, side, side)
	var material: ShaderMaterial = sprite.material as ShaderMaterial
	material.shader = RING_SHADER
	material.set_shader_parameter(&"ramp_base", tint)
	material.set_shader_parameter(&"ramp_light", tint.lerp(Color.WHITE, LIGHTER))
	material.set_shader_parameter(&"ring_radius", _ring[at])
	material.set_shader_parameter(&"ring_side", side)
	material.set_shader_parameter(&"telegraph_progress", 0.0)
	material.set_shader_parameter(&"telegraph_beat", 0.0)
	_place_ring(at, 0.0)


## Once a frame, `delta` real seconds on: each lane follows its caster's staff tip and aim and
## shows how far its wind-up has run, and its beat fades; one whose cast left, or was cancelled,
## goes: a lane at once, a ring by closing (`_begin_end`, `_close`).
func step(delta: float = 0.0) -> void:
	var i: int = 0
	_seen = SpellsView.seen_of(spells)
	while i < count:
		var shown: bool = false
		if _end[i] > 0.0:
			shown = _close(i, delta)
		else:
			if spells != null:
				# A ring stays until its caster has landed; a lane goes as its cast leaves.
				shown = _place_ring(i, delta) if _ring[i] > 0.0 else bool(_seen.call("is_winding", _caster[i], _staff[i])) and _place(i)
			# Its first closing frame is this one: where it was, already smaller.
			shown = shown or (_begin_end(i) and _close(i, delta))
		if not shown:
			_remove(i)
			continue
		if _beat[i] > 0.0:
			_beat[i] = maxf(_beat[i] - delta, 0.0)
			(_sprites[i].material as ShaderMaterial).set_shader_parameter(&"telegraph_beat", _beat[i] / BEAT_TIME)
		i += 1


## The aim of `caster`'s cast of staff `staff` locked (`aim_locked`): its lane flashes. Nothing
## for a cast with no lane.
func beat(caster: int, staff: int) -> void:
	var i: int = _at_of(caster, staff)
	if i >= 0:
		_beat[i] = BEAT_TIME
		(_sprites[i].material as ShaderMaterial).set_shader_parameter(&"telegraph_beat", 1.0)


## How much of its beat the lane of `caster` has left (0-1; 0 for none), for tests.
func beat_of(caster: int) -> float:
	var i: int = _at_of(caster)
	return _beat[i] / BEAT_TIME if i >= 0 else 0.0


## How far the lane of `caster` reaches (0 for none), for tests.
func reach_of(caster: int) -> float:
	var i: int = _at_of(caster)
	return _reach[i] if i >= 0 else 0.0


## The lane's sprite of `caster`, or null (for tests).
func sprite_of(caster: int) -> Sprite2D:
	var i: int = _at_of(caster)
	return _sprites[i] if i >= 0 else null


## The lane of `caster` (of its staff `staff`; -1: any of its staffs) that still answers for it, or
## -1: a ring that closes (`_end`) is no caster's any more.
func _at_of(caster: int, staff: int = -1) -> int:
	for i in count:
		if _caster[i] == caster and _end[i] <= 0.0 and (staff < 0 or _staff[i] == staff):
			return i
	return -1


## Lane `i` ends. True for a ring on screen, which closes from now on (`_close`); false for
## anything else, which goes at once.
func _begin_end(i: int) -> bool:
	if _ring[i] < END_LEAST or _end[i] > 0.0 or not _sprites[i].visible:
		return false
	_end[i] = _ring[i]
	return true


## The closing ring `i` a frame on: where it was, a whole pixel or more smaller, its share of
## END_TIME and no more than an END_FRAMES-th of what it closes by. False once it has closed.
func _close(i: int, delta: float) -> bool:
	var less: float = floorf((_ring[i] - END_LEAST) / float(END_FRAMES))
	if delta > 0.0:
		less = minf(less, _ring[i] * delta / END_TIME)
	_end[i] = roundf(_end[i] - maxf(less, 1.0))
	if _end[i] < END_LEAST:
		return false
	(_sprites[i].material as ShaderMaterial).set_shader_parameter(&"ring_radius", _end[i])
	return true


## Lane `i` where its caster holds its staff and aims now, and its progress; false when its caster
## has no aim any more.
func _place(i: int) -> bool:
	var origin: Vector2 = _seen.call("aim_origin_of", _caster[i])
	var way: Vector2 = _seen.call("aim_of", _caster[i])
	if not origin.is_finite() or not way.is_finite():
		return false
	var sprite: Sprite2D = _sprites[i]
	sprite.global_position = origin
	sprite.rotation = way.angle()
	sprite.visible = true
	var left: float = float(_seen.call("cooldown_left", _caster[i], _staff[i]))
	var progress: float = clampf(1.0 - left / _total[i], 0.0, 1.0) if _total[i] > 0.0 else 1.0
	(sprite.material as ShaderMaterial).set_shader_parameter(&"telegraph_progress", progress)
	return true


## Ring `i` where its cast sets its caster down now (`Spells.carrier_landing`; round its caster's
## feet while its landing is not picked, `_feet`), moving there at most RING_SPEED a second, in whole
## pixels, and its progress: its wind-up's, then whole while its caster is in the air. False when
## there is no landing to show any more (it landed, or the cast was cancelled).
func _place_ring(i: int, delta: float) -> bool:
	var landing: Vector3 = spells.call("carrier_landing", _tag[i], _caster[i])
	if landing.z <= 0.0:
		return false
	var goal := Vector2(landing.x, landing.y)
	var winding: bool = bool(_seen.call("is_winding", _caster[i], _staff[i]))
	var most: float = RING_SPEED * delta
	if _feet[i] != 0 and not winding:
		# The cast left, its landing picked: the ring runs there from the feet, never in one jump.
		_feet[i] = 0
		_ring_step[i] = maxf(_ring_at[i].distance_to(goal) / float(CHANGE_FRAMES), 1.0) if _ring_at[i].is_finite() else 0.0
	if _ring_step[i] > 0.0:
		most = minf(most, _ring_step[i])
	_ring_at[i] = _ring_at[i].move_toward(goal, most) if delta > 0.0 and _ring_at[i].is_finite() else goal
	var sprite: Sprite2D = _sprites[i]
	sprite.global_position = _ring_at[i].round()
	sprite.visible = true
	var progress: float = 1.0
	if winding:
		var left: float = float(_seen.call("cooldown_left", _caster[i], _staff[i]))
		progress = clampf(1.0 - left / _total[i], 0.0, 1.0) if _total[i] > 0.0 else 1.0
	(sprite.material as ShaderMaterial).set_shader_parameter(&"telegraph_progress", progress)
	return true


## Where the landing ring of `caster` is drawn and how wide it is (z; 0 for none, and while the ring
## is round its caster's feet, marking no landing: `feet_ring_of`), for tests.
func ring_of(caster: int) -> Vector3:
	return _ring_where(caster, 0)


## Where the ring round `caster`'s feet is drawn while its cast's landing is not picked, and how
## wide (z; 0 for none), for tests.
func feet_ring_of(caster: int) -> Vector3:
	return _ring_where(caster, 1)


func _ring_where(caster: int, feet: int) -> Vector3:
	for i in count:
		if _caster[i] == caster and _ring[i] > 0.0 and _feet[i] == feet and _end[i] <= 0.0:
			return Vector3(_ring_at[i].x, _ring_at[i].y, _ring[i])
	return Vector3.ZERO


## Where the ring `caster`'s cast left behind is closing and how wide it is drawn now (z; 0 for
## none), for tests.
func closing_ring_of(caster: int) -> Vector3:
	for i in range(count - 1, -1, -1):
		if _caster[i] == caster and _end[i] > 0.0:
			return Vector3(_ring_at[i].x, _ring_at[i].y, _end[i])
	return Vector3.ZERO


## Lane `i` goes; the last one takes its place.
func _remove(i: int) -> void:
	var last: int = count - 1
	var gone: Sprite2D = _sprites[i]
	gone.visible = false
	if i != last:
		_sprites[i] = _sprites[last]
		_sprites[last] = gone
		_caster[i] = _caster[last]
		_staff[i] = _staff[last]
		_total[i] = _total[last]
		_reach[i] = _reach[last]
		_beat[i] = _beat[last]
		_tag[i] = _tag[last]
		_ring[i] = _ring[last]
		_ring_at[i] = _ring_at[last]
		_feet[i] = _feet[last]
		_ring_step[i] = _ring_step[last]
		_end[i] = _end[last]
	count = last
