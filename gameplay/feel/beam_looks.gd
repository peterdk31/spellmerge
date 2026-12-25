class_name BeamLooks
extends RefCounted
## The live beams' look: each live beam of a frame's `BeamView` drawn along its curve, as far as it
## got, into the merged shape of its card's look shader (`BeamUnion.add`), in its owner's tint with
## its element's colour in the core, and its motes laid into the frame's births (`motes`). A live
## beam flares on each hit, flickers a little and fades over the last quarter of its life. Feel's
## beams job runs it every frame (`FeelBeams._draw_live_beams`); the beams shown whole, the unions'
## frame and the beams' sounds are the job's. View only: nothing here feeds back into the game.
##
## A path longer than LIVE_BEAM_POINTS keeps the points that shape it most (`_thin`).
##
## The loop of `step` runs in the native module where it is built (`MoteKernel.beam_rows`,
## native/src/beam_looks.cpp; the owner, 2026-12-17: "Anything that can be moved into native code
## and yield better performance should do so"): it draws each beam whose spell and caster this
## frame has asked of the scripts already (`_pair_of`: the beam's union, its caster's ramp and its
## spell's colours), and hands back each beam that needs this script (its pair not asked yet this
## frame, or a union without room for it, which `BeamUnion.add` grows), drawn here by `_one`, about
## one a spell and caster a frame. The GDScript stays the reference and the fallback (`native`;
## tests/gameplay/feel/test_native_beam_looks.gd compares the two).

const FeelScript := preload("res://gameplay/feel/feel.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const NativeScript := preload("res://core/native/native.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BeamUnionScript := preload("res://gameplay/feel/beam_union.gd")

## The preset's numbers a frame is drawn with, in `_numbers` (`step` writes them).
const N_FLARE: int = 0
const N_SECONDS: int = 1
const N_FLARE_SHARE: int = 2
const N_FLICKER_DEPTH: int = 3
const N_FLICKER_RATE: int = 4
const N_ALPHA: int = 5
const NUMBERS: int = 6

## Each live beam's path as it is drawn (x, y and how far along the beam), by its row, made as more
## rows are seen and kept.
var _paths: Array[PackedVector3Array] = []
## Scratch of `_thin`: the points of a long path (read once, drawn from here), which of them are
## drawn, how sharply it turns at each, and those turns sorted.
var _thin_points: PackedVector2Array = PackedVector2Array()
var _thin_keep: PackedByteArray = PackedByteArray()
var _thin_turn: PackedFloat32Array = PackedFloat32Array()
var _thin_sorted: PackedFloat32Array = PackedFloat32Array()
## This frame's preset numbers (N_*).
var _numbers: PackedFloat64Array = PackedFloat64Array()
## This frame's pairs of a spell and a caster, asked once a frame (`_pair_of`): the first `_pairs`
## of the lists (grown, never shrunk). The spell (compared, never read: the view answers for it),
## the union that draws its card, the caster's ramp as the shader takes it (0-3 a hat ramp, -1 the
## enemies'), the spell's tint, look and infusions' looks, its radius, growth and size (`BeamView.radius`,
## `grows`, `size`), and the ramp and look kind its union draws it in at a junction (`BeamUnion.ramp_of`,
## `first_kind_of`).
var _pairs: int = 0
var _pair_spell: Array[CompiledSpell] = []
var _pair_caster: PackedInt32Array = PackedInt32Array()
var _pair_union: Array[BeamUnion] = []
var _pair_ramp: PackedInt32Array = PackedInt32Array()
var _pair_tint: PackedColorArray = PackedColorArray()
var _pair_look: PackedInt32Array = PackedInt32Array()
var _pair_infusions: Array[PackedColorArray] = []
var _pair_radius: PackedFloat64Array = PackedFloat64Array()
var _pair_growth: PackedFloat64Array = PackedFloat64Array()
var _pair_size: PackedFloat64Array = PackedFloat64Array()
var _pair_mix: PackedInt32Array = PackedInt32Array()
var _pair_kind: PackedInt32Array = PackedInt32Array()
## Whether the loop runs in the native module when it is loaded (`set_native`); the kernel (a
## `MoteKernel`), or null for the GDScript.
var native: bool = true
var _kernel: Object = null
## The beams the kernel handed back to `_one` last frame (tests).
var handed: int = 0


func _init() -> void:
	_numbers.resize(NUMBERS)
	for i in FeelScript.LIVE_BEAMS:
		_paths.append(_new_path())
	set_native(native)


## Runs the loop in the native kernel when `on` and the module is loaded, else in GDScript. The
## kernel is handed the numbers it needs and checks the members it reads.
func set_native(on: bool) -> void:
	native = on
	_kernel = null
	var kernel: Object = NativeScript.mote_kernel() if on else null
	if kernel == null:
		return
	var union: BeamUnion = BeamUnionScript.new(null, 0, 0.0)
	var wrong: PackedStringArray = kernel.call(&"check_beam_fields", self, BeamView.new(), union, BirthsScript.new())
	union.node.free()
	if not kernel.call(&"configure_beams", native_numbers()):
		wrong.append("its numbers")
	if not wrong.is_empty():
		push_error("BeamLooks: the native MoteKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
		return
	_kernel = kernel


## The numbers the native loop is handed (`MoteKernel.configure_beams`).
static func native_numbers() -> Dictionary:
	return {
		"POINTS": FeelScript.LIVE_BEAM_POINTS, "WIDTH": FeelScript.BEAM_WIDTH,
		"SPLASH_RATE": FeelScript.BEAM_SPLASH_RATE, "SPLASH_FADE": FeelScript.BEAM_SPLASH_FADE,
		"PARTICLE_RATE": FeelScript.BEAM_PARTICLE_RATE, "PARTICLES_MOST": FeelScript.BEAM_PARTICLES_MOST,
		"EMITTING_MASK": ProjectilesScript.EMITTING_MASK, "HOLD_LIFETIME": SpellLimits.HOLD_LIFETIME,
		"N_FLARE": N_FLARE, "N_SECONDS": N_SECONDS, "N_FLARE_SHARE": N_FLARE_SHARE,
		"N_FLICKER_DEPTH": N_FLICKER_DEPTH, "N_FLICKER_RATE": N_FLICKER_RATE, "N_ALPHA": N_ALPHA,
		"NUMBERS": NUMBERS,
		"ROW": BeamUnionScript.ROW, "B_ENDS": BeamUnionScript.B_ENDS, "B_SHAPE": BeamUnionScript.B_SHAPE,
		"B_CORE": BeamUnionScript.B_CORE, "B_LOOK": BeamUnionScript.B_LOOK, "B_KIND": BeamUnionScript.B_KIND,
		"B_INFUSIONS": BeamUnionScript.B_INFUSIONS, "INFUSIONS_MOST": BeamUnionScript.INFUSIONS_MOST,
		"SEG_TEXELS": BeamUnionScript.SEG_TEXELS, "SEGS_A_ROW": BeamUnionScript.SEGS_A_ROW,
		"S_ENDS": BeamUnionScript.S_ENDS, "S_SHAPE": BeamUnionScript.S_SHAPE, "S_WHO": BeamUnionScript.S_WHO,
		"S_WIDTH": BeamUnionScript.S_WIDTH, "SOFT": BeamUnionScript.SOFT, "FADE_GIVES": BeamUnionScript.FADE_GIVES,
		"PIECE_MOST": BeamUnionScript.PIECE_MOST, "F_FIRST": BeamUnionScript.F_FIRST, "F_LAST": BeamUnionScript.F_LAST,
		"F_CUT_BEFORE": BeamUnionScript.F_CUT_BEFORE, "F_CUT_AFTER": BeamUnionScript.F_CUT_AFTER,
		"LOOK_CHANNEL_BITS": ProjectilesScript.LOOK_CHANNEL_BITS,
		"BIRTH_STRIDE": BirthsScript.STRIDE, "BIRTHS_MAX": BirthsScript.MOST,
		"SPARK_X": ProjectilesScript.SPARK_X, "SPARK_Y": ProjectilesScript.SPARK_Y,
		"SPARK_BACK_X": ProjectilesScript.SPARK_BACK_X, "SPARK_BACK_Y": ProjectilesScript.SPARK_BACK_Y,
		"SPARK_KIND": ProjectilesScript.SPARK_KIND, "SPARK_RAMP": ProjectilesScript.SPARK_RAMP,
		"SPARK_LOOK": ProjectilesScript.SPARK_LOOK, "SPARK_CORE": ProjectilesScript.SPARK_CORE,
		"SPARK_TAG": ProjectilesScript.SPARK_TAG, "SPARK_TAG_BITS": ProjectilesScript.SPARK_TAG_BITS,
		"SPARK_FLAG_STEP": ProjectilesScript.SPARK_FLAG_STEP, "SPARK_FLAG_SHIFT": ProjectilesScript.SPARK_FLAG_SHIFT,
		"SPARK_LAYER_MASK": ProjectilesScript.SPARK_LAYER_MASK, "SPARK_TAIL": ProjectilesScript.SPARK_TAIL,
		"TAIL_KINDS": ProjectilesScript.TAIL_KINDS,
	}


func _new_path() -> PackedVector3Array:
	var path := PackedVector3Array()
	path.resize(FeelScript.LIVE_BEAM_POINTS)
	return path


## Draws every live beam of `beams` (null: none) where it is this frame, `real_delta` seconds after
## the last, by `preset`'s numbers: each into the union `union_of` gives its carrier card (a
## `BeamUnion`), in the ramp `ramp_of` gives its caster (the shader's: 0-3 a hat ramp, -1 the
## enemies'), its motes into `births` (null: none). Nothing is allocated once the paths and the
## pairs' lists hold the most seen.
func step(beams: BeamView, preset: FeelPreset, union_of: Callable, ramp_of: Callable, births: BirthsScript, real_delta: float) -> void:
	handed = 0
	_pairs = 0
	if beams == null:
		return
	_numbers[N_FLARE] = preset.beam_flare
	_numbers[N_SECONDS] = preset.beam_seconds
	_numbers[N_FLARE_SHARE] = preset.beam_flare_share
	_numbers[N_FLICKER_DEPTH] = preset.beam_flicker_depth
	_numbers[N_FLICKER_RATE] = preset.beam_flicker_rate
	_numbers[N_ALPHA] = preset.beam_alpha
	while _paths.size() < beams.rows:
		_paths.append(_new_path())
	var i: int = 0
	while i < beams.rows:
		if _kernel != null:
			i = int(_kernel.call(&"beam_rows", self, beams, births, i, real_delta))
			if i >= beams.rows:
				break
			handed += 1
		_one(beams, i, union_of, ramp_of, births, real_delta)
		i += 1


## Live beam `i` of `beams`, if it is on and has a path: its path up to where it got (whole pieces,
## then the last one cut short, each point with how far along the beam it is; the shader draws it
## BEAM_LEAD past each end, so the flares there are whole) into its union, and its motes.
func _one(beams: BeamView, i: int, union_of: Callable, ramp_of: Callable, births: BirthsScript, real_delta: float) -> void:
	if beams.on[i] == 0:
		return
	var all: int = beams.count[i]
	var first: int = i * beams.stride
	var points: int = mini(all, FeelScript.LIVE_BEAM_POINTS)
	# A longer path keeps the points that shape it most (`_thin`).
	var thin: bool = all > FeelScript.LIVE_BEAM_POINTS
	if thin:
		_thin(beams, i, all)
	var reach: float = beams.reach[i]
	var origin: Vector2 = beams.points[first] if points > 0 else Vector2.INF
	if reach <= 0.0 or points < 2 or not origin.is_finite():
		return
	var pair: int = _pair_of(beams, i, union_of, ramp_of)
	var path: PackedVector3Array = _paths[i]
	var walked: float = 0.0
	var prev: Vector2 = origin
	var used: int = 1
	var end_at: Vector2 = origin
	path[0] = Vector3(origin.x, origin.y, 0.0)
	for n in range(1, all):
		if used == FeelScript.LIVE_BEAM_POINTS:
			break
		if thin and _thin_keep[n] == 0:
			continue
		var point: Vector2 = _thin_points[n] if thin else beams.points[first + n]
		var piece: float = prev.distance_to(point)
		if walked + piece >= reach:
			end_at = prev.move_toward(point, reach - walked)
			walked = reach
			path[used] = Vector3(end_at.x, end_at.y, walked)
			used += 1
			break
		walked += piece
		path[used] = Vector3(point.x, point.y, walked)
		end_at = point
		used += 1
		prev = point
	var before: Vector3 = path[used - 2]
	var end_dir: Vector2 = Vector2(before.x, before.y).direction_to(end_at)
	var since: float = beams.since_hit(i)
	# It dissolves at its end as its carrier says (`Carrier.fade_left`), when it acts no more.
	var fade: float = beams.fade(i)
	var flare: float = 1.0 + _numbers[N_FLARE] * maxf(1.0 - since / maxf(_numbers[N_SECONDS] * _numbers[N_FLARE_SHARE], 0.001), 0.0)
	var flicker: float = 1.0 - _numbers[N_FLICKER_DEPTH] * float(int(since * _numbers[N_FLICKER_RATE]) % 2)
	# Drawn across a fixed width; flare, flicker and fade swell and dissolve its pixels instead of
	# stretching them. A growing beam is drawn wider as it hits wider (growth, rules R4f), and a
	# bigger one (a size card, a bigger body: `BeamView.size`) as many times wider as its hits are:
	# its look at rest scaled across by `grown` (BeamUnion's `size`; the owner, 2026-12-18: "Draw
	# it as wide as it hits"), its core, rim and glow alike, so its swell is the look's at rest.
	var grown: float = beams.growth(i) * _pair_size[pair]
	var swell: float = maxf(fade, 0.35) * flare * flicker
	var tint: Color = _pair_tint[pair]
	var ramp: int = _pair_ramp[pair]
	var look: int = _pair_look[pair]
	# Every infusion on it, in slot order, for a look that shows each (the beam card's strands).
	_pair_union[pair].add(path, used, origin, end_at, walked, Color(tint.r, tint.g, tint.b, 1.0), ramp, look, _pair_infusions[pair], fade, swell, FeelScript.BEAM_WIDTH * grown, _numbers[N_ALPHA], grown)
	motes(births, path, used, walked, end_at, end_dir, fade, ramp, look, tint, beams.tag[i], real_delta)


## The pair of beam `i`'s spell and caster in this frame's pairs (`_pairs`), its union, ramp and
## colours asked the first time this frame.
func _pair_of(beams: BeamView, i: int, union_of: Callable, ramp_of: Callable) -> int:
	var spell: CompiledSpell = beams.spell[i]
	var caster: int = beams.caster[i]
	for p in _pairs:
		if _pair_spell[p] == spell and _pair_caster[p] == caster:
			return p
	if _pairs >= _pair_caster.size():
		var room: int = maxi(8, _pairs * 2)
		_pair_spell.resize(room)
		_pair_caster.resize(room)
		_pair_union.resize(room)
		_pair_ramp.resize(room)
		_pair_tint.resize(room)
		_pair_look.resize(room)
		_pair_infusions.resize(room)
		_pair_radius.resize(room)
		_pair_growth.resize(room)
		_pair_size.resize(room)
		_pair_mix.resize(room)
		_pair_kind.resize(room)
	var p: int = _pairs
	_pairs += 1
	var tint: Color = beams.tint(i)
	var core: Color = Color(tint.r, tint.g, tint.b, 1.0)
	var ramp: int = ramp_of.call(caster)
	var look: int = beams.look(i)
	var infusions: PackedColorArray = beams.infusions(i)
	_pair_spell[p] = spell
	_pair_caster[p] = caster
	_pair_union[p] = union_of.call(beams.carrier_card(i)) as BeamUnion
	_pair_ramp[p] = ramp
	_pair_tint[p] = tint
	_pair_look[p] = look
	_pair_infusions[p] = infusions
	_pair_radius[p] = beams.radius(i)
	_pair_growth[p] = beams.grows(i)
	_pair_size[p] = beams.size(i)
	_pair_mix[p] = BeamUnionScript.ramp_of(core, ramp, look)
	_pair_kind[p] = BeamUnionScript.first_kind_of(core, look, infusions)
	return p


## Marks in `_thin_keep` which of the `all` points of live beam `i` to draw when it has more than
## LIVE_BEAM_POINTS: its two ends and the LIVE_BEAM_POINTS - 2 points where it turns most (a wall
## it bounces off turns it sharply, a target it bends at less, a point of a gentle curve hardly),
## the first of equal ones; the points of its gentlest curves are dropped. Only a path that long
## (many pierce cards on a homing beam, many bounces) comes here; its scratch grows to the
## longest path seen.
func _thin(beams: BeamView, i: int, all: int) -> void:
	if _thin_keep.size() < all:
		_thin_keep.resize(all)
		_thin_turn.resize(all)
		_thin_points.resize(all)
	_thin_sorted.resize(all - 2)
	var first: int = i * beams.stride
	for n in all:
		_thin_points[n] = beams.points[first + n]
	var prev: Vector2 = _thin_points[0]
	var here: Vector2 = _thin_points[1]
	for n in range(1, all - 1):
		var next: Vector2 = _thin_points[n + 1]
		var into: Vector2 = here - prev
		var out: Vector2 = next - here
		var turn: float = 0.0 if into.is_zero_approx() or out.is_zero_approx() else absf(into.angle_to(out))
		# A turn at a point past the world (no number) is none, so the sort is whole.
		if not is_finite(turn):
			turn = 0.0
		_thin_turn[n] = turn
		_thin_sorted[n - 1] = turn
		prev = here
		here = next
	_thin_sorted.sort()
	var room: int = FeelScript.LIVE_BEAM_POINTS - 2
	var least: float = _thin_sorted[all - 2 - room]
	var above: int = 0
	for n in range(1, all - 1):
		if _thin_turn[n] > least:
			above += 1
	var equal_room: int = room - above
	_thin_keep[0] = 1
	_thin_keep[all - 1] = 1
	for n in range(1, all - 1):
		var keep: bool = _thin_turn[n] > least
		if not keep and _thin_turn[n] == least and equal_room > 0:
			keep = true
			equal_room -= 1
		_thin_keep[n] = 1 if keep else 0


## The motes a beam gives off over `seconds` (see Feel's BEAM_SPLASH_RATE) into `births` (null:
## none): its path is the first `points` of `path` (x, y and how far along), `length` pixels long,
## landing at `end_at` going `end_dir`, `fade` whole (1 to 0), of the shader ramp `ramp` (0-3 a hat
## ramp, -1 the enemies'), the look `look`, the tint `tint`, the spell of `tag`.
static func motes(births: BirthsScript, path: PackedVector3Array, points: int, length: float, end_at: Vector2, end_dir: Vector2, fade: float, ramp: int, look: int, tint: Color, tag: int, seconds: float) -> void:
	if births == null or seconds <= 0.0 or points < 2:
		return
	var core: Color = Color(tint.r, tint.g, tint.b, 1.0)
	if fade > FeelScript.BEAM_SPLASH_FADE:
		for n in births.roll(FeelScript.BEAM_SPLASH_RATE * seconds):
			if not births.add(end_at, -end_dir, 0, ramp, look, core, tag):
				return
	var kinds: int = BirthsScript.emitting_count(look)
	if kinds == 0 or length <= 0.0:
		return
	for n in births.roll(float(mini(4 + 2 * kinds, FeelScript.BEAM_PARTICLES_MOST)) * FeelScript.BEAM_PARTICLE_RATE * seconds):
		var along: float = length * births.dice()
		var k: int = 1
		while k < points - 1 and path[k].z < along:
			k += 1
		var a: Vector2 = Vector2(path[k - 1].x, path[k - 1].y)
		var b: Vector2 = Vector2(path[k].x, path[k].y)
		var span: float = path[k].z - path[k - 1].z
		var at: Vector2 = a.lerp(b, clampf((along - path[k - 1].z) / span, 0.0, 1.0)) if span > 0.0 else a
		var way: Vector2 = a.direction_to(b)
		var out: Vector2 = Vector2(-way.y, way.x) * (1.0 if births.dice() < 0.5 else -1.0)
		if not births.add(at, out, births.emitting_layer(look), ramp, look, core, tag):
			return
