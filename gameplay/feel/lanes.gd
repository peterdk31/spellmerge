extends Node2D
## Telegraph lanes: a cue's `lane` parts (`CueBase`, "part": "lane"; docs/milestones/cast-timing.md,
## T6b). While a cast winds up, a lane runs from its caster's staff tip along its live aim (the aim
## follows the caster until the cast leaves, owner 2026-11-06), as long as its carrier reaches and
## as wide as it hits (widening to its cone's width at its far end for a cone, a spray's:
## `Spells.carrier_lane`; as wide as its caster's body strikes and that much longer for a move
## that strikes what its body meets, a dash's pass: `Spells.carrier_pass`, the owner 2026-11-18),
## in the cast's tint: its arrowhead grows and
## the lane brightens as the wind-up runs out (`telegraph.gdshader`). It ends the step the cast
## leaves or is cancelled (`Spells.is_winding`), so it always shows a cast that comes: its ending
## begins then ("A lane never comes or goes in one frame", below). A carrier
## that is not aimed (a nova, an orbit) shows none, but a beam that goes round its caster (Orbit; the
## owner's boss, docs/milestones/graveyard.md): a lane for each copy of it (Mirror's, Nova's, Split's;
## `SpellsView.carrier_lanes`, eight at most), each where that copy will start, out from its
## caster's staff tip, its arrowhead pointing the way it will turn. They are lanes like any other, which
## open, follow the aim, flash, break and end together. A move that strikes only where it sets its
## caster down (a leap; `Spells.carrier_landing`) shows a ring on the floor there in place of a
## lane, as wide as it will strike (the owner, 2026-11-30: "a ring on the floor where the enemy will
## land"): it follows the aim while the cast winds up, a second ring closing on its edge, and stays,
## whole, where the jump really goes (a homing one's target) until its caster lands, moving there by
## whole pixels (`RING_SPEED`). A leap whose landing only its leaving picks (a homing one,
## `SpellsView.carrier_lands_on_target`) has none to mark while it winds up, and the ring never shows
## a false one (the owner, 2026-12-02): the same ring is round its caster's feet then, closing as the
## wind-up runs out, and as the cast leaves it runs to the landing by whole pixels, over at least
## `CHANGE_FRAMES` frames. When its caster's AI locks its aim (`beat`, boss plan OB14) the lane
## flashes for BEAT_TIME, and from then on it no longer turns.
##
## A lane never comes or goes in one frame (docs/STYLE.md, "Smooth"; the owner, 2026-12-02), by
## whole pixels, its own art and no fade:
## - It opens as its wind-up begins, over `END_TIME` or `OPEN_SHARE` of its wind-up if that is
##   shorter, and at least `END_FRAMES` frames: a ring (a landing's, and the one round a homing
##   leap's feet) from its middle out to its width, the ring that closes as the wind-up runs out
##   inside it all the while; a lane from its caster's end out to its reach, its arrowhead at its
##   front, still following the aim.
## - It ends when its cast leaves (a ring: when its caster lands), or its cast is cancelled, its
##   caster dies or is freed, the runtime is cleared, or a new cast of the same staff takes its
##   place: over `END_TIME` and at least `END_FRAMES` frames, where it is. A ring closes onto its
##   middle, the whole ring smaller each frame. A lane's tail runs forward into its arrowhead: it is
##   a shorter lane from further along (a cone's edges where they were, its dots too: by `DOT`
##   pixels; its gradient from its caster's end is the shorter lane's own, so it starts where the
##   tail is now), as if what was cast takes it along, and its arrowhead stays where it is to the
##   last. An opening lane is a shorter lane likewise, its gradient over half of what is drawn.
##   One that ends while it opens ends from what it had reached.
## - The lane of a caster that strikes with itself (`SpellsView.carrier_lands_itself`) ends `LANDS_EARLY`
##   seconds before its cast leaves: it is gone as the body comes down on it, and never lies over that.
## - A lane that ends answers for no caster any more and asks nothing of the runtime, so the next
##   lane of the same caster and staff (a second hop's ring, a second shot's lane) opens beside it.
## - Only a new world stops them at once (`clear`: Feel, as a run's first room is entered or the
##   menu is asked for), since what they marked is gone and nothing covers the picture then.
##
## It reads the runtime (`Spells`: where the caster holds its staff and aims, the carrier's reach,
## whether it still winds up) and keeps nothing the simulation reads. Feel owns one and steps it once
## a frame. Allocation-free after its sprites are made.

const DarkHallsScript := preload("res://gameplay/feel/dark_halls.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const TELEGRAPH_SHADER: Shader = preload("res://gameplay/feel/telegraph.gdshader")
const RING_SHADER: Shader = preload("res://gameplay/feel/telegraph_ring.gdshader")
const BEAM_TEXTURE: Texture2D = preload("res://art/vfx/beam.svg")

## The most lanes at once; one more takes the place of the oldest.
const MOST: int = 64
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
## How far past its edge the arrow of a lane that turns reaches at most (the shader's `TURN_OUT` and
## its head).
const TURN_REACH: float = 9.0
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
## A lane that ends does so over this long (a ring closes onto its middle, a lane's tail runs into
## its arrowhead), and never in fewer frames than `END_FRAMES` ("Smooth": at least 3 frames between
## two looks), a whole pixel or more smaller each frame (a lane: `DOT` or more); it goes once it
## would be smaller than `END_LEAST` (the least the shaders draw). One under `END_LEAST +
## END_FRAMES` pixels (a lane: `DOT` times that) has fewer whole steps to end by than that, so fewer
## frames (no leap's ring is: a landing strikes far wider). And with `MOST` lanes under way one more
## still takes the oldest's place at once, as ever, ending or not.
const END_TIME: float = 0.12
const END_FRAMES: int = 4
const END_LEAST: float = 2.0
## A lane opens over `END_TIME`, or this share of its wind-up if that is shorter (a short wind-up
## is not eaten by its opening), and never in fewer frames than `END_FRAMES`.
const OPEN_SHARE: float = 0.25
## A lane's edge is dotted every this many pixels from its start (`telegraph.gdshader`): an ending
## lane's start moves on by so many, and its dots stay where they are.
const DOT: float = 3.0
## A broken wind-up's lane (`break_apart`) ends over this long instead: it stays where it is and
## breaks apart (`telegraph.gdshader`'s `telegraph_break`), in at least `END_FRAMES` frames.
const BREAK_TIME: float = 0.3

## How long before its cast leaves the lane of a caster that strikes with itself ends (s): its body is down a little
## before that (`BodyPose.LANDED`), and the lane takes `END_TIME` and a few frames to go.
const LANDS_EARLY: float = 0.24

## The spell runtime (`Spells`), never asked itself: everything a lane asks is asked of its view
## (`_seen`; tests/core/test_view_reads_spells.gd).
var spells: Node = null
## What answers a lane: the staffs' numbers each frame (a wind-up, its seconds left, a caster's
## aim), what it asks of its spell (its reach, its radius), and of its caster's body, how wide it
## strikes as it starts (`carrier_pass`) and each frame where its landing ring goes
## (`carrier_landing`): the runtime's view (`SpellsView.seen_of`), taken as a lane starts and each step (`play`, `step`: the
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
## 1 once the lane's own cast has left its staff (`left`, told by its `cast_left`): from then on a
## ring asks where its move goes (`SpellsView.carrier_goal`) and is no wind-up's, whatever its staff
## winds up next. A lane never told (a test's, played with no Feel) reads it of its staff, as ever.
var _left: PackedByteArray = PackedByteArray()
var _ring_step: PackedFloat32Array = PackedFloat32Array()
## For the lane of a beam that goes round its caster: the way it will turn (1 or -1; 0 for any other
## lane, which starts at the staff's tip) and how far off its caster's aim it points (radians).
var _round: PackedFloat32Array = PackedFloat32Array()
var _off: PackedFloat32Array = PackedFloat32Array()
## A lane's own shape (not a ring's), whole: how long it is drawn (its reach less `START`) and how
## wide either side at its caster's end and at its far end.
var _run: PackedFloat32Array = PackedFloat32Array()
var _near: PackedFloat32Array = PackedFloat32Array()
var _far: PackedFloat32Array = PackedFloat32Array()
## How wide the body's pass it marks strikes either side (0: no body's pass), as last read (`_widen`).
var _pass: PackedFloat32Array = PackedFloat32Array()
## How much longer each is drawn than its carrier reaches (`play`'s `reach`).
var _longer: PackedFloat32Array = PackedFloat32Array()
## How much of each lane is drawn now, in pixels: a ring's width, a lane's length from its caster's
## end. It opens from `END_LEAST` to the whole (`_whole_of`), and stays as it was once it ends.
var _shown: PackedFloat32Array = PackedFloat32Array()
## For a lane that ends: how much of `_shown` is left drawn (0: it does not end): a ring's width now,
## a lane's length now, its far end where it was. Such a lane answers for no caster (`_at_of`) and
## asks nothing of the runtime.
var _end: PackedFloat32Array = PackedFloat32Array()
## Seconds left of each lane's beat (0: none).
var _beat: PackedFloat32Array = PackedFloat32Array()
## 1 for a lane whose wind-up was broken (`break_apart`): it ends by breaking apart where it is.
var _broken: PackedByteArray = PackedByteArray()
## Seconds before its cast leaves it ends (`LANDS_EARLY`; 0: as that leaves).
var _early: PackedFloat32Array = PackedFloat32Array()
## Whose each lane is (`play`'s `kind`, `TelegraphLanes.Kind`), which says the setting it follows.
var _kind: PackedByteArray = PackedByteArray()
## 1 for a lane whose caster stood in a dark hall as it opened (`dark_halls`): over the dark, not on the
## floor under it, and shown whatever the settings below say.
var _over_dark: PackedByteArray = PackedByteArray()
## The dark halls of the world (gameplay/feel/dark_halls.gd, Feel's; null: none). There nothing else says
## where a blow will fall, so every lane shows.
var dark_halls: DarkHallsScript = null
## The "Enemy attack warnings" and "Boss attack warnings" settings (`TelegraphLanes`): a kind that is off
## opens no lane but in a dark hall, and the ones it has end as any lane ends (`set_shown`). Drawing only.
var show_enemies: bool = TelegraphLanes.DEFAULT_ENEMIES
var show_bosses: bool = TelegraphLanes.DEFAULT_BOSSES


func _ready() -> void:
	# Compiled before the first room, as every shader is (core/README.md, "The shot shaders").
	ShaderWarmupScript.want(TELEGRAPH_SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(RING_SHADER, ShaderWarmupScript.RECT)
	_tag.resize(MOST)
	_ring.resize(MOST)
	_ring_at.resize(MOST)
	_feet.resize(MOST)
	_left.resize(MOST)
	_ring_step.resize(MOST)
	_round.resize(MOST)
	_off.resize(MOST)
	_run.resize(MOST)
	_near.resize(MOST)
	_pass.resize(MOST)
	_longer.resize(MOST)
	_far.resize(MOST)
	_shown.resize(MOST)
	_end.resize(MOST)
	_caster.resize(MOST)
	_staff.resize(MOST)
	_total.resize(MOST)
	_reach.resize(MOST)
	_beat.resize(MOST)
	_broken.resize(MOST)
	_early.resize(MOST)
	_kind.resize(MOST)
	_over_dark.resize(MOST)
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
## as its carrier reaches; for a beam that goes round its caster, one for each copy. A new lane of the
## same caster's staff ends its old ones and opens beside them. `landing` is
## its landing ring (`Spells.carrier_landing`) as the wind-up was sent; INF reads it now. `pass_wide`
## is how wide its body's pass strikes (`Spells.carrier_pass`) as it was sent; under 0 reads it now.
## Both are handed by a wind-up's event (`FeelCasts._winding_moment`): a wind-up that ended in the
## tick it began has no row in a detached view by the time its lane is played.
func play(caster: int, tag: int, seconds: float, tint: Color, reach: float, landing: Vector3 = Vector3.INF, pass_wide: float = -1.0, kind: TelegraphLanes.Kind = TelegraphLanes.Kind.ENEMY) -> void:
	if spells == null or seconds <= 0.0 or _sprites.is_empty():
		return
	_seen = SpellsView.seen_of(spells)
	var over_dark: bool = dark_halls != null and dark_halls.any and dark_halls.holds(_seen.call(&"aim_origin_of", caster) as Vector2)
	if not over_dark and not _shows(kind):
		return
	# A body's pass (a dash's) strikes as wide as the body all along its way, and as far past its end.
	var wide: float = pass_wide if pass_wide >= 0.0 else float(_seen.call("carrier_pass", tag, caster))
	var length: float = float(_seen.call("carrier_reach", tag)) * maxf(reach, 0.0)
	if wide > 0.0:
		length = (float(_seen.call("carrier_pass_length", tag)) + wide) * maxf(reach, 0.0)
	# A move that strikes where it lands shows a ring there, whatever its reach along the aim.
	if not landing.is_finite():
		landing = _seen.call("carrier_landing", tag, caster)
	if landing.z <= 0.0 and length <= START:
		return
	var staff: int = SpellTag.staff_of(tag)
	# Lanes taken over end where they are, and the new ones are others (a second hop's wind-up).
	for i in range(count - 1, -1, -1):
		if _answers(i, caster, staff) and not _begin_end(i):
			_remove(i)
	var copies: int = int(_seen.call(&"carrier_lanes", tag)) if landing.z <= 0.0 and _seen.has_method(&"carrier_lanes") else 0
	if copies == 0:
		_open(caster, tag, seconds, tint, length, landing, wide, kind, over_dark, 0.0, 0.0, maxf(reach, 0.0))
		return
	var way: float = float(_seen.call(&"carrier_lane_way", tag))
	for n in copies:
		_open(caster, tag, seconds, tint, length, landing, wide, kind, over_dark, way, float(_seen.call(&"carrier_lane_turn", tag, n)))


## One lane of `play`, `length` pixels long; `way`, `off` and `longer` as `_round`, `_off` and
## `_longer` hold them.
func _open(caster: int, tag: int, seconds: float, tint: Color, length: float, landing: Vector3, wide: float, kind: TelegraphLanes.Kind, over_dark: bool, way: float, off: float, longer: float = 1.0) -> void:
	var at: int = 0
	if count < MOST:
		at = count
		count += 1
	var staff: int = SpellTag.staff_of(tag)
	_round[at] = way
	_off[at] = off
	_caster[at] = caster
	_staff[at] = staff
	_total[at] = seconds
	_reach[at] = length
	_beat[at] = 0.0
	_broken[at] = 0
	_kind[at] = kind
	_early[at] = minf(LANDS_EARLY, seconds * OPEN_SHARE) if _seen.has_method(&"carrier_lands_itself") and bool(_seen.call(&"carrier_lands_itself", tag)) else 0.0
	_over_dark[at] = 1 if over_dark else 0
	_tag[at] = tag
	_ring[at] = landing.z
	_ring_at[at] = Vector2(landing.x, landing.y)
	_feet[at] = 0
	_left[at] = 0
	_ring_step[at] = 0.0
	_end[at] = 0.0
	_run[at] = 0.0
	_near[at] = 0.0
	_far[at] = 0.0
	_pass[at] = wide if landing.z <= 0.0 else 0.0
	_longer[at] = longer
	if landing.z > 0.0:
		_feet[at] = 1 if bool(_seen.call("carrier_lands_on_target", tag)) else 0
		_shown[at] = minf(END_LEAST, landing.z)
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
	_set_z(at, wide > 0.0)
	# Tall enough for its widest end and its glow, its middle kept on the texture's middle row.
	var high: float = _high_of(far)
	if way != 0.0:
		high = maxf(high, 2.0 * ceilf(far + TURN_REACH))
	sprite.region_rect = Rect2(0.0, (HEIGHT - high) * 0.5, run, high)
	_run[at] = run
	_near[at] = near
	_far[at] = minf(far, LANE_MOST)
	_shown[at] = minf(END_LEAST, run)
	var material: ShaderMaterial = sprite.material as ShaderMaterial
	material.shader = TELEGRAPH_SHADER
	material.set_shader_parameter(&"ramp_base", tint)
	material.set_shader_parameter(&"ramp_light", tint.lerp(Color.WHITE, LIGHTER))
	material.set_shader_parameter(&"telegraph_progress", 0.0)
	material.set_shader_parameter(&"telegraph_beat", 0.0)
	material.set_shader_parameter(&"telegraph_turn", way)
	_shape(at)
	_place(at)


## Lane `at` drawn on the floor, under every body (`on_floor`), or at this node's own z: a shot's, and any
## over a dark hall's dark, which would hide the floor.
func _set_z(at: int, on_floor: bool) -> void:
	var low: bool = on_floor and _over_dark[at] == 0
	_sprites[at].z_as_relative = not low
	_sprites[at].z_index = floor_z if low else 0


## Lane `at` is a landing ring `_ring[at]` pixels wide, in `tint`: its sprite a square round it, on
## the floor under the bodies.
func _play_ring(at: int, tint: Color) -> void:
	var sprite: Sprite2D = _sprites[at]
	var side: float = 2.0 * ceilf(_ring[at] + GLOW)
	_set_z(at, true)
	sprite.rotation = 0.0
	sprite.offset = Vector2(-side * 0.5, -side * 0.5)
	sprite.region_rect = Rect2(0.0, 0.0, side, side)
	var material: ShaderMaterial = sprite.material as ShaderMaterial
	material.shader = RING_SHADER
	material.set_shader_parameter(&"ramp_base", tint)
	material.set_shader_parameter(&"ramp_light", tint.lerp(Color.WHITE, LIGHTER))
	material.set_shader_parameter(&"ring_radius", _shown[at])
	material.set_shader_parameter(&"ring_side", side)
	material.set_shader_parameter(&"telegraph_progress", 0.0)
	material.set_shader_parameter(&"telegraph_beat", 0.0)
	# A strike from the sky (a thunderbolt): a cloud's shadow gathers inside its ring.
	var sky: bool = _seen != null and _seen.has_method(&"carrier_from_sky") and bool(_seen.call(&"carrier_from_sky", _tag[at]))
	material.set_shader_parameter(&"ring_cloud", 1.0 if sky else 0.0)
	_place_ring(at, 0.0)


## Once a frame, `delta` real seconds on: each lane follows its caster's staff tip and aim and
## shows how far its wind-up has run, opening first (`_grow`), and its beat fades; one whose cast
## left, or was cancelled, ends (`_begin_end`, `_close`) and then goes.
func step(delta: float = 0.0) -> void:
	var i: int = 0
	_seen = SpellsView.seen_of(spells)
	while i < count:
		var shown: bool = false
		if _end[i] > 0.0:
			shown = _close(i, delta)
		else:
			if spells != null:
				# A ring stays until its caster has landed; a lane ends as its cast leaves.
				shown = _place_ring(i, delta) if _ring[i] > 0.0 else _winds_on(i) and _place(i)
				if shown:
					_grow(i, delta)
			# Its first closing frame is this one: where it was, already smaller.
			shown = shown or (_begin_end(i) and _close(i, delta))
		if not shown:
			_remove(i)
			continue
		if _beat[i] > 0.0:
			_beat[i] = maxf(_beat[i] - delta, 0.0)
			(_sprites[i].material as ShaderMaterial).set_shader_parameter(&"telegraph_beat", _beat[i] / BEAT_TIME)
		i += 1


## Whether lane `i` still shows its wind-up: until its cast leaves, or a little less (`_early`).
func _winds_on(i: int) -> bool:
	if not bool(_seen.call("is_winding", _caster[i], _staff[i])):
		return false
	return _early[i] <= 0.0 or float(_seen.call("cooldown_left", _caster[i], _staff[i])) > _early[i]


## The cast `caster`'s staff `staff` wound up has left (`cast_left`): its lane's own wind-up is
## over, so its ring follows its move from now (`_place_ring`), though the staff wind up another
## cast at once. Nothing for a cast with no lane. (A lane that is no ring is marked too and reads
## nothing of it: it ends as its staff stops winding, as ever. Only `_place_ring` reads `_left`.)
func left(caster: int, staff: int) -> void:
	for i in count:
		if _answers(i, caster, staff):
			_left[i] = 1


## The aim of `caster`'s cast of staff `staff` locked (`aim_locked`): its lane flashes. Nothing
## for a cast with no lane.
func beat(caster: int, staff: int) -> void:
	for i in count:
		if _answers(i, caster, staff):
			_beat[i] = BEAT_TIME
			(_sprites[i].material as ShaderMaterial).set_shader_parameter(&"telegraph_beat", 1.0)


## The wind-up of `caster`'s cast of staff `staff` was broken (`cast_interrupted`, a stagger): its
## lane ends from now by breaking apart where it is, over `BREAK_TIME` (a ring closes as any).
## Nothing for a cast with no lane.
func break_apart(caster: int, staff: int) -> void:
	for i in count:
		if not _answers(i, caster, staff):
			continue
		_broken[i] = 1
		if _ring[i] <= 0.0 and _begin_end(i):
			_shape(i)


## True while the lane of `caster` breaks apart (for tests).
func is_breaking(caster: int) -> bool:
	for i in count:
		if _caster[i] == caster and _broken[i] != 0 and _end[i] > 0.0:
			return true
	return false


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


## The directions, in radians, of the lanes on screen of `caster` that go round it, and which way each
## will turn (for tests).
func round_lanes_of(caster: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in count:
		if _answers(i, caster) and _round[i] != 0.0 and _sprites[i].visible:
			out.append(Vector2(_sprites[i].rotation, _round[i]))
	return out


## Lane `i` is one of `caster`'s (of its staff `staff`; -1: of any) and still answers for it: a lane
## that ends (`_end`) is no caster's any more.
func _answers(i: int, caster: int, staff: int = -1) -> bool:
	return _caster[i] == caster and _end[i] <= 0.0 and (staff < 0 or _staff[i] == staff)


## The (first) lane of `caster` (of its staff `staff`; -1: any of its staffs) that still answers for it
## (`_answers`), or -1.
func _at_of(caster: int, staff: int = -1) -> int:
	for i in count:
		if _answers(i, caster, staff):
			return i
	return -1


## Every lane goes now, with no ending: what they marked is gone with its world (Feel, as a run's
## first room is entered or the menu is asked for; nothing covers the picture then).
func clear() -> void:
	for i in count:
		_sprites[i].visible = false
	count = 0


## How much of lane `i` there is to draw, whole: a ring's width, a lane's length.
func _whole_of(i: int) -> float:
	return _ring[i] if _ring[i] > 0.0 else _run[i]


## How many pixels a lane `size` pixels whole opens or ends by in a frame of `delta` seconds: its
## share of `seconds`, no more than an END_FRAMES-th of its size over `END_LEAST`, and a whole pixel
## at least.
func _pace(size: float, delta: float, seconds: float) -> float:
	var by: float = floorf((size - END_LEAST) / float(END_FRAMES))
	if delta > 0.0 and seconds > 0.0:
		by = minf(by, size * delta / seconds)
	return maxf(by, 1.0)


## Lane `i` drawn as much as it is shown now: a ring that wide; a lane the stretch of its run that is
## left (from its caster's end to `_shown`; ending, the last `_end` pixels of that), as a shorter
## lane from further along: as wide there, its arrowhead at its far end.
func _shape(i: int) -> void:
	var sprite: Sprite2D = _sprites[i]
	var material: ShaderMaterial = sprite.material as ShaderMaterial
	if _ring[i] > 0.0:
		material.set_shader_parameter(&"ring_radius", _end[i] if _end[i] > 0.0 else _shown[i])
		return
	var to: float = _shown[i]
	var from: float = to - _end[i] if _end[i] > 0.0 else 0.0
	var breaking: float = 0.0
	if _broken[i] != 0 and _end[i] > 0.0:
		# A broken lane stays whole where it is and breaks apart as its end runs.
		breaking = clampf(1.0 - _end[i] / maxf(_shown[i], 1.0), 0.0, 1.0)
		from = 0.0
	material.set_shader_parameter(&"telegraph_break", breaking)
	var region: Rect2 = sprite.region_rect
	region.size.x = to - from
	sprite.region_rect = region
	sprite.offset = Vector2(START + from, -region.size.y * 0.5)
	material.set_shader_parameter(&"beam_length", to - from)
	material.set_shader_parameter(&"telegraph_lane", lerpf(_near[i], _far[i], from / _run[i]))
	material.set_shader_parameter(&"telegraph_lane_end", lerpf(_near[i], _far[i], to / _run[i]))


## The body whose pass lane `i` marks strikes `wide` either side now, more than as its wind-up was sent: a
## body that winds up in the very tick it comes to stand (a boss out of the ground) is no target yet, so its
## pass was read as the least one's. The lane is as wide as it strikes, and as much longer.
func _widen(i: int, wide: float) -> void:
	if wide <= _pass[i]:
		return
	var more: float = (wide - _pass[i]) * _longer[i]
	_reach[i] += more
	_run[i] += more
	_pass[i] = wide
	_near[i] = minf(wide, LANE_MOST)
	_far[i] = _near[i]
	var high: float = _high_of(_far[i])
	_sprites[i].region_rect = Rect2(0.0, (HEIGHT - high) * 0.5, _sprites[i].region_rect.size.x, high)


## How tall a lane's sprite is for its widest end `far` and its glow.
static func _high_of(far: float) -> float:
	return HEIGHT if far <= NEAR_MOST else maxf(HEIGHT, 2.0 * ceilf(minf(far, LANE_MOST) + GLOW))


## The opening lane `i` a frame on: a whole pixel or more larger, up to the whole of it. Nothing
## for one that is whole.
func _grow(i: int, delta: float) -> void:
	if _shown[i] >= _whole_of(i):
		return
	if _pass[i] > 0.0:
		_widen(i, float(_seen.call("carrier_pass", _tag[i], _caster[i])))
	var whole: float = _whole_of(i)
	_shown[i] = minf(roundf(_shown[i] + _pace(whole, delta, minf(END_TIME, _total[i] * OPEN_SHARE))), whole)
	_shape(i)


## True when lanes of `kind` show now: by their setting, or always.
func _shows(kind: TelegraphLanes.Kind) -> bool:
	match kind:
		TelegraphLanes.Kind.ALWAYS:
			return true
		TelegraphLanes.Kind.BOSS:
			return show_bosses
	return show_enemies


## The setting of the lanes of `kind` (ENEMY or BOSS; no setting is ALWAYS's) is now `on`. Off, the lanes of that kind
## on screen end as any lane ends (no pop), and one not yet drawn goes. On, the lanes that start
## from now on show (a wind-up already under way shows none, as it is not drawn half way). One over a
## dark hall's dark stays: there every lane shows.
func set_shown(kind: TelegraphLanes.Kind, on: bool) -> void:
	if kind == TelegraphLanes.Kind.BOSS:
		show_bosses = on
	else:
		show_enemies = on
	if on:
		return
	var i: int = count - 1
	while i >= 0:
		if _kind[i] == kind and _over_dark[i] == 0 and not _begin_end(i) and _end[i] <= 0.0:
			_remove(i)
		i -= 1


## Lane `i` ends. True for one on screen, which ends from now on, from what is drawn of it
## (`_close`); false for one never drawn, which goes at once.
func _begin_end(i: int) -> bool:
	if _shown[i] < END_LEAST or _end[i] > 0.0 or not _sprites[i].visible:
		return false
	_end[i] = _shown[i]
	return true


## The ending lane `i` a frame on: where it was, smaller by its share of END_TIME and no more than
## an END_FRAMES-th of what it ends by; a ring a whole pixel or more narrower, a lane `DOT` pixels or
## more shorter from its caster's end. False once it has gone.
func _close(i: int, delta: float) -> bool:
	var by: float = _pace(_shown[i], delta, BREAK_TIME if _broken[i] != 0 else END_TIME)
	if _ring[i] > 0.0:
		_end[i] = roundf(_end[i] - by)
	elif _broken[i] != 0:
		_end[i] -= by
	else:
		_end[i] -= maxf(floorf(by / DOT), 1.0) * DOT
	if _end[i] < END_LEAST:
		return false
	_shape(i)
	return true


## Lane `i` where its caster holds its staff and aims now, and its progress; false when its caster
## has no aim any more. One of a beam that goes round its caster points as its own copy of it will.
func _place(i: int) -> bool:
	var origin: Vector2 = SpellsView.cast_from(_seen, _caster[i], _staff[i])
	var way: Vector2 = SpellsView.cast_along(_seen, _caster[i], _staff[i])
	if not origin.is_finite() or not way.is_finite():
		return false
	if _round[i] != 0.0:
		way = way.rotated(_off[i])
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
	# Its own cast left: where its move goes, and no wind-up's (its staff may wind up the next).
	var gone: bool = _left[i] != 0
	var landing: Vector3 = _seen.call("carrier_goal", _tag[i], _caster[i]) if gone else _seen.call("carrier_landing", _tag[i], _caster[i])
	if landing.z <= 0.0:
		return false
	var goal := Vector2(landing.x, landing.y)
	var winding: bool = not gone and bool(_seen.call("is_winding", _caster[i], _staff[i]))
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
		if _caster[i] == caster and _end[i] > 0.0 and _ring[i] > 0.0:
			return Vector3(_ring_at[i].x, _ring_at[i].y, _end[i])
	return Vector3.ZERO


## The stretch of its run the lane (not a ring) `caster`'s cast left behind is still drawn over, its
## tail running into its arrowhead: from (x) and to (y), in pixels along it (ZERO for none), for tests.
func closing_lane_of(caster: int) -> Vector2:
	for i in range(count - 1, -1, -1):
		if _caster[i] == caster and _end[i] > 0.0 and _ring[i] <= 0.0:
			return Vector2(_shown[i] - _end[i], _shown[i])
	return Vector2.ZERO


## How much of the lane of `caster` is drawn now, opening: a ring's width, a lane's length (0 for
## none), for tests.
func shown_of(caster: int) -> float:
	var i: int = _at_of(caster)
	return _shown[i] if i >= 0 else 0.0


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
		_left[i] = _left[last]
		_ring_step[i] = _ring_step[last]
		_round[i] = _round[last]
		_off[i] = _off[last]
		_run[i] = _run[last]
		_near[i] = _near[last]
		_pass[i] = _pass[last]
		_longer[i] = _longer[last]
		_far[i] = _far[last]
		_shown[i] = _shown[last]
		_end[i] = _end[last]
		_broken[i] = _broken[last]
		_early[i] = _early[last]
		_kind[i] = _kind[last]
		_over_dark[i] = _over_dark[last]
	_broken[last] = 0
	count = last
