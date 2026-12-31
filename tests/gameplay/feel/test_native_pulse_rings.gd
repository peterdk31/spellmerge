extends "res://tests/support/suite.gd"
## The Pulses' rings' native loop against its GDScript (native/README.md; `MoteKernel.pulse_ring`,
## native/src/pulse_looks.cpp): two of them, one running the kernel and one the GDScript
## (`PulseRings.set_native`), each with births of its own seeded alike, are handed the same rings frame after
## frame: rings going out and coming home, new and standing still, at nothing, with segments stopped short, of
## looks with no particles, one kind and several, casters of every ramp, rings that come and go, and frames whose
## births run out. After every frame what they keep, and the births' rows, counters and random state, must be equal
## byte for byte.
##
## Without the native module the test only says so (SPELLMERGE_NATIVE=required fails it).
const RingsScript := preload("res://gameplay/feel/pulse_rings.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const NativeScript := preload("res://core/native/native.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

const FRAMES: int = 90
const RINGS: int = 7
const LISTS: Array[StringName] = [&"_last_count", &"_last_id", &"_last_radius"]


static func _ramp_of(caster: int) -> int:
	return posmod(caster, 6) - 1


## The rings of frame `frame`: the first goes out fast and wide, as the hub's third (its band alone fills a frame's
## births), the next come home, stand and start at nothing.
func _fill(view: PulseView, frame: int, rng: RandomNumberGenerator) -> void:
	view.hold(RINGS)
	view.rings = 1 + frame % RINGS
	for r in view.rings:
		var age: float = float((frame + r * 5) % 30)
		view.id[r] = r * 100 + (frame + r * 5) / 30
		view.centre[r] = Vector2(800.25, 440.5) + Vector2(37.3, -12.9) * float(r)
		view.radius[r] = [age * 17.0, 120.0 - age * 3.7, 40.0, maxf(age - 10.0, 0.0) * 2.3][r % 4]
		view.caster[r] = r - 1
		view.tag[r] = r * 7 + ((r % 3) << ProjectilesScript.SPARK_TAG_BITS)
		var kinds: int = [0, 1, 0b10110][r % 3]
		view.look[r] = (kinds & ProjectilesScript.EMITTING_MASK) | ((r % 2) << ProjectilesScript.SPARK_FLAG_SHIFT)
		view.core[r] = Color(rng.randf(), rng.randf(), rng.randf(), 0.4)
		for k in PulseView.SEGMENTS:
			view.stop[r * PulseView.SEGMENTS + k] = rng.randf_range(5.0, 200.0) if rng.randf() < 0.3 else INF


func test_the_kernel_rolls_the_rings_motes_as_the_gdscript_does() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	var a := RingsScript.new()
	var b := RingsScript.new()
	b.set_native(false)
	check(a._kernel != null and b._kernel == null, "one runs the kernel, the other the GDScript")
	var births_a := BirthsScript.new(77)
	var births_b := BirthsScript.new(77)
	var view := PulseView.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var born: int = 0
	var dropped: int = 0
	var kinds: Dictionary[int, bool] = {}
	for frame in FRAMES:
		_fill(view, frame, rng)
		births_a.clear()
		births_b.clear()
		var delta: float = 1.0 / 60.0 + float(frame % 3) * 0.004
		a.step(view, delta, _ramp_of, births_a)
		b.step(view, delta, _ramp_of, births_b)
		for name in LISTS:
			check_equal(a.get(name), b.get(name), "frame %d: %s" % [frame, name])
		check_equal([births_a.count, births_a.dropped], [births_b.count, births_b.dropped], "frame %d: births and those dropped" % frame)
		check(births_a.rows.to_byte_array() == births_b.rows.to_byte_array(), "frame %d: the births' rows are the same bytes" % frame)
		check_equal(births_a._rng.state, births_b._rng.state, "frame %d: the dice" % frame)
		if not _failures.is_empty():
			return
		born += births_a.count
		dropped += births_a.dropped
		for n in births_a.count:
			kinds[int(births_a.rows[n * BirthsScript.STRIDE + ProjectilesScript.SPARK_KIND])] = true
	check(born > 1000 and dropped > 0, "motes given off (%d), and frames that ran out (%d dropped)" % [born, dropped])
	check(kinds.has(0) and kinds.size() >= 5, "trails, sparks and several kinds of particles: %s" % [kinds.keys()])
