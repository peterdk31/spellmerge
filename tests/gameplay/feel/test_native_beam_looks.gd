extends "res://tests/support/suite.gd"
## The live beams' look's native loop against its GDScript (native/README.md; `MoteKernel.beam_rows`,
## native/src/beam_looks.cpp): two looks, one running the kernel and one the GDScript
## (`BeamLooks.set_native`), each with unions and births of its own (seeded alike), are handed the
## same view frame after frame: beams off and on, of no point, one, two and many (past
## LIVE_BEAM_POINTS, thinned: turns all equal, random and square, points that stand still), from
## infinity, of no reach, cut short and drawn whole, of many casters (an enemy's ramp too) and many
## spells (none, white, coloured, of an exact colour, many infusions, growing, by cards whose looks
## are drawn by unions of their own: once more unions than a call holds), flaring, flickering,
## fading and not, frames whose births run out, start part filled or are off, frames of no time, and
## unions that start small and grow. A frame hands back a beam a spell and caster, and one a union
## that grows. After every frame the two looks' pairs, the unions' lists and data images, and the
## births' rows, counters and random state, must be equal byte for byte.
##
## Without the native module the test only says so (SPELLMERGE_NATIVE=required fails it).
const BeamLooksScript := preload("res://gameplay/feel/beam_looks.gd")
const BeamUnionScript := preload("res://gameplay/feel/beam_union.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const NativeScript := preload("res://core/native/native.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const PLAIN: Shader = preload("res://core/projectiles/shot_beam.gdshader")

const FRAMES: int = 40
const ROWS: int = 70
const STRIDE: int = 120
## The frames whose spells' cards are drawn by more unions than one call of the kernel holds.
const MANY_FROM: int = 30
const CARDS: int = 3
const MANY_CARDS: int = 10
## The look's members compared after every frame.
const PAIR_LISTS: Array[StringName] = [&"_pairs", &"_pair_caster", &"_pair_ramp", &"_pair_tint", &"_pair_look", &"_pair_infusions", &"_pair_radius", &"_pair_growth", &"_pair_size", &"_pair_mix", &"_pair_kind"]
## A union's members compared after every frame (its image's bytes, below).
const UNION_LISTS: Array[StringName] = [&"beams", &"segments", &"_points_used", &"_beam_room", &"_segment_room", &"starts", &"ends", &"lengths", &"fades", &"swells", &"widths", &"cores", &"players", &"looks", &"glows", &"infusions", &"first_segments", &"segment_counts", &"path_points", &"first_points", &"point_counts"]

var _spells: Array[CompiledSpell] = []
var _many: Array[CompiledSpell] = []


## A caster's ramp as the shader takes it, as Feel's `_swing_ramp` answers: a hat's 0 to 3, the
## enemies' -1.
static func _ramp_of(caster: int) -> int:
	return caster if caster >= 0 and caster < 4 else -1


func _spell(card: StringName, tint: Color, look: int, infusions: int, radius: float, growth: float, size: float = 1.0) -> CompiledSpell:
	var spell := CompiledSpell.new()
	spell.radius_scale = size
	spell.carrier_card_id = card
	spell.tint = tint
	spell.look = look
	spell.radius = radius
	for n in infusions:
		spell.infusion_looks.append(Color(0.1 * float(n % 10), 0.5, 0.9 - 0.05 * float(n), float((n * 3) % 31 + 1) / 255.0))
	spell.behaviours.resize(ModifierBase.Behaviour.GROWTH + 1)
	spell.behaviours[ModifierBase.Behaviour.GROWTH] = growth
	return spell


func _make_spells() -> void:
	var fire := Color(0.878, 0.349, 0.184)
	var exact: int = BeamUnionScript.LOOK_EXACT
	var enemy: int = BeamUnionScript.LOOK_ENEMY_RAMP
	_spells = [
		null,
		_spell(&"card0", Color.WHITE, 0, 0, 8.0, 0.0),
		_spell(&"card1", fire, 0b10101, 3, 6.0, 1.4, 1.6),
		_spell(&"card2", Color(0.2, 0.9, 0.3), exact | 0b11, 11, 0.0, 2.0),
		_spell(&"card0", Color.WHITE, 0b1001 | enemy, 1, 10.0, 2.0, 6.5536),
		_spell(&"card1", Color(0.3, 0.3, 0.9, 0.4), 0b110, 0, 5.0, 0.5),
		_spell(&"card2", fire, 1 << 4, 2, 4.0, 3.0, 0.64),
	]
	_many = []
	for n in MANY_CARDS:
		_many.append(_spell(StringName("many%d" % n), fire if n % 2 == 0 else Color.WHITE, 0b111 >> (n % 3), n % 4, 6.0, 1.0 + 0.1 * float(n)))


## The unions of one look, by card, made the first time asked (each starting small, so frames grow
## them).
func _unions() -> Dictionary:
	return {}


func _union_of(unions: Dictionary, card: StringName) -> BeamUnion:
	var union: BeamUnion = unions.get(card) as BeamUnion
	if union == null:
		union = BeamUnionScript.new(PLAIN, 0, 8.0)
		unions[card] = union
	return union


func _fill(view: BeamView, frame: int, rng: RandomNumberGenerator) -> void:
	view.clock = 10.0 + float(frame) * 0.05
	view.fade_share = 0.25 if frame % 5 != 3 else 0.0
	# A room as wide as all (no growth clamped), one that clamps the growth, and one narrower than a
	# beam is at rest (it keeps its own width).
	view.room = [INF, 30.0, 2.0, INF][frame % 4]
	var spells: Array[CompiledSpell] = _many if frame >= MANY_FROM else _spells
	for r in ROWS:
		view.on[r] = 0 if (r + frame) % 13 == 0 else 1
		var all: int = 3 + (r * 7 + frame) % 38
		if r % 11 == 0:
			all = 0
		elif r % 11 == 1:
			all = 1
		elif r % 11 == 2:
			all = 2
		elif r % 5 == 0:
			all = FeelScript.LIVE_BEAM_POINTS + 1 + (r * 3 + frame) % (STRIDE - FeelScript.LIVE_BEAM_POINTS - 1)
		view.count[r] = all
		var at: Vector2 = Vector2(float(r % 10) * 90.0 + float(frame) * 1.5, float(r / 10) * 70.0 - 40.0)
		var heading: float = float(r) * 0.37 + float(frame) * 0.05
		for n in all:
			view.points[r * STRIDE + n] = at
			# Turns all equal (an arc), random, or straight with square corners (ties of none).
			if r % 3 == 0:
				heading += 0.3
			elif r % 3 == 1:
				heading += rng.randf_range(-1.2, 1.2)
			elif n % 4 == 0:
				heading += PI / 2.0
			var step: float = 0.0 if n % 9 == 4 else rng.randf_range(4.0, 70.0)
			at += Vector2(DMath.cos(heading), DMath.sin(heading)) * step
		if r == 7 and all > 0:
			view.points[r * STRIDE] = Vector2(INF, 0.0)
		view.reach[r] = rng.randf_range(10.0, 2500.0)
		if r % 7 == 3:
			view.reach[r] = 0.0
		elif r % 7 == 4:
			view.reach[r] = 1.0e6
		# A path of whole steps along the axes, its reach ending exactly at one of its points.
		if r % 10 == 6 and all > 2:
			var walked: float = 0.0
			var on_at: Vector2 = Vector2(float(r), float(frame))
			for n in all:
				view.points[r * STRIDE + n] = on_at
				var step: float = float(5 + n % 7)
				if n < 1 + r % 3:
					walked += step
				on_at += Vector2(step, 0.0) if n % 2 == 0 else Vector2(0.0, step)
			view.reach[r] = walked
		view.caster[r] = r % 7 - 1
		view.tag[r] = r * 3 + ((r % 4) << ProjectilesScript.SPARK_TAG_BITS)
		var since: float = fmod(float(r) * 0.13 + float(frame) * 0.02, 2.0) - 0.1
		# Hit a moment ago (the flare's least span counts, with no share of it).
		if r % 10 == 9:
			since = 0.0005 * float(frame % 3)
		view.hit_at[r] = view.clock - since
		view.span[r] = 3.0
		if r % 6 == 0:
			view.span[r] = 0.0
		elif r % 6 == 1:
			view.span[r] = SpellLimits.HOLD_LIFETIME
		view.life[r] = view.span[r] * fmod(float(r) * 0.07 + float(frame) * 0.01, 1.0)
		view.spell[r] = spells[(r + frame / 7) % spells.size()]


func _compare(a: BeamLooksScript, b: BeamLooksScript, unions_a: Dictionary, unions_b: Dictionary, ba: BirthsScript, bb: BirthsScript, when: String) -> bool:
	var same: bool = true
	for name in PAIR_LISTS:
		if a.get(name) != b.get(name):
			check(false, "%s: the look's %s differs" % [when, name])
			same = false
	if unions_a.keys() != unions_b.keys():
		check(false, "%s: the unions differ: %s against %s" % [when, unions_a.keys(), unions_b.keys()])
		return false
	for card: StringName in unions_a:
		var ua: BeamUnion = unions_a[card]
		var ub: BeamUnion = unions_b[card]
		for name in UNION_LISTS:
			var va: Variant = ua.get(name)
			var vb: Variant = ub.get(name)
			# Floats as bytes (a NaN is itself), the rest as values.
			if typeof(va) == TYPE_PACKED_FLOAT32_ARRAY or typeof(va) == TYPE_PACKED_VECTOR2_ARRAY or typeof(va) == TYPE_PACKED_VECTOR3_ARRAY or typeof(va) == TYPE_PACKED_COLOR_ARRAY:
				if var_to_bytes(va) != var_to_bytes(vb):
					check(false, "%s: union %s's %s differs" % [when, card, name])
					same = false
			elif va != vb:
				check(false, "%s: union %s's %s differs" % [when, card, name])
				same = false
		if ua._image.get_data() != ub._image.get_data():
			check(false, "%s: union %s's data image differs" % [when, card])
			same = false
	if ba.count != bb.count or ba.dropped != bb.dropped:
		check(false, "%s: births native %d (%d dropped), GDScript %d (%d dropped)" % [when, ba.count, ba.dropped, bb.count, bb.dropped])
		same = false
	if ba.rows.to_byte_array() != bb.rows.to_byte_array():
		check(false, "%s: the births' rows differ" % when)
		same = false
	if ba.get(&"_rng").state != bb.get(&"_rng").state:
		check(false, "%s: the births' random state differs" % when)
		same = false
	return same


func test_the_kernel_draws_the_beams_as_the_gdscript_does() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	_make_spells()
	var a := BeamLooksScript.new()
	var b := BeamLooksScript.new()
	b.set_native(false)
	check(a.get(&"_kernel") != null, "the native side runs the kernel")
	check(b.get(&"_kernel") == null, "the other runs the GDScript")
	var unions_a: Dictionary = {}
	var unions_b: Dictionary = {}
	var union_a: Callable = func(card: StringName) -> BeamUnion: return _union_of(unions_a, card)
	var union_b: Callable = func(card: StringName) -> BeamUnion: return _union_of(unions_b, card)
	var births_a := BirthsScript.new(91)
	var births_b := BirthsScript.new(91)
	var preset: FeelPreset = FeelPresetScript.new()
	var view := BeamView.new()
	view.hold_own()
	view.hold(ROWS, STRIDE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var natively: int = 0
	var handed: int = 0
	var drawn: int = 0
	var dropped: int = 0
	var born: int = 0
	var thinned: int = 0
	for frame in FRAMES:
		_fill(view, frame, rng)
		# Most frames start with births others laid; some nearly full.
		births_a.clear()
		births_b.clear()
		var laid: int = [0, 300, BirthsScript.MOST - 40][frame % 3]
		for n in laid:
			var at := Vector2(float(n), float(frame))
			births_a.add(at, Vector2.UP, 1, 2, 3, Color.RED, n)
			births_b.add(at, Vector2.UP, 1, 2, 3, Color.RED, n)
		var off: bool = frame % 8 == 5
		var delta: float = 0.0 if frame % 10 == 7 else 1.0 / 60.0 + float(frame % 3) * 0.004
		preset.beam_flicker_depth = 0.25 if frame % 2 == 0 else 0.0
		preset.beam_flare_share = 0.0 if frame % 3 == 1 else 0.25
		for union: BeamUnion in unions_a.values():
			union.begin()
		for union: BeamUnion in unions_b.values():
			union.begin()
		a.step(view, preset, union_a, _ramp_of, null if off else births_a, delta)
		b.step(view, preset, union_b, _ramp_of, null if off else births_b, delta)
		if not _compare(a, b, unions_a, unions_b, births_a, births_b, "frame %d" % frame):
			break
		var beams: int = 0
		for union: BeamUnion in unions_b.values():
			beams += union.beams
		drawn += beams
		handed += a.handed
		natively += beams - a.handed
		if frame >= 3 and frame < MANY_FROM:
			# A beam a pair, and one a union that grows (once the first frames have grown them, at
			# most once a union in a frame).
			check(a.handed <= a.get(&"_pairs") + CARDS, "frame %d: %d beams handed back of %d pairs" % [frame, a.handed, a.get(&"_pairs")])
		dropped += births_a.dropped
		born += births_a.count - laid
		for r in ROWS:
			if view.on[r] != 0 and view.count[r] > FeelScript.LIVE_BEAM_POINTS:
				thinned += 1
	for union: BeamUnion in unions_a.values():
		union.node.free()
	for union: BeamUnion in unions_b.values():
		union.node.free()
	# (And the spell-less beams' card, none.)
	check(unions_a.size() == CARDS + MANY_CARDS + 1, "every card's union was drawn: %d" % unions_a.size())
	check(drawn > FRAMES * ROWS / 3, "beams drawn: %d" % drawn)
	check(natively > drawn / 2, "most beams were drawn by the kernel: %d of %d" % [natively, drawn])
	check(thinned > 0, "long paths thinned: %d" % thinned)
	check(born > 0, "motes laid: %d births" % born)
	check(dropped > 0, "a frame ran out of births: %d dropped" % dropped)


## The kernel refuses numbers that are missing or do not fit the union's layout, and the look then
## runs the GDScript.
func test_numbers_that_do_not_fit_are_refused() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	var kernel: Object = NativeScript.mote_kernel()
	check(kernel.call(&"configure_beams", BeamLooksScript.native_numbers()), "the look's numbers are taken")
	var missing: Dictionary = BeamLooksScript.native_numbers()
	missing.erase("SOFT")
	check(not kernel.call(&"configure_beams", missing), "a number missing is refused")
	var outside: Dictionary = BeamLooksScript.native_numbers()
	outside["B_INFUSIONS"] = BeamUnionScript.ROW
	check(not kernel.call(&"configure_beams", outside), "an infusion's texel past the row is refused")
