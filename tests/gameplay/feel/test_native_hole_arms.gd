extends "res://tests/support/suite.gd"
## A black hole's arms' native step and draw against their GDScript (native/README.md;
## `MoteKernel.hole_arms_step`, `hole_arms_draw`, native/src/hole_looks.cpp): two `HoleArms`, one
## running the kernel and one the GDScript (`HoleArms.set_native`), are handed the same holes frame
## after frame: holes opened (two in one frame), warmed up, still and moving (and jumping far, past
## the speed counted), throwing and imploding, not seen for a while (falling in hard, let go once
## empty), more holes than tracks, a budget of motes from none to all of them (their rings full),
## frames of no time and long frames (motes too old), and each frame's motes drawn into a placed
## motes' batch after rows of others. After every frame the two arms' every list and their batches'
## rows must be equal byte for byte.
##
## Without the native module the test only says so (SPELLMERGE_NATIVE=required fails it).
const HoleArmsScript := preload("res://gameplay/feel/hole_arms.gd")
const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const NativeScript := preload("res://core/native/native.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")

const FRAMES: int = 160
const TRACKS: int = 12
const HOLES: int = 16
## The arms' members compared after every frame (the float lists as bytes).
const LISTS: Array[StringName] = [&"tracks", &"alive", &"_used", &"_seen", &"_known", &"_throwing", &"_tight", &"_source", &"_core", &"_thrown", &"_ring", &"_alive", &"_high", &"_on"]
const BYTES: Array[StringName] = [&"_at", &"_speed", &"_inner", &"_emit", &"_phase", &"_owed", &"_since", &"_place", &"_velocity", &"_born", &"_twinkle"]


func _placed() -> PlacedMotesScript:
	return own(PlacedMotesScript.new(16, "Placed", 8)) as PlacedMotesScript


## The bytes of a packed array (a float list compared to the bit, NaN and -0 too).
static func _bytes(list: Variant) -> PackedByteArray:
	if list is PackedFloat32Array:
		return (list as PackedFloat32Array).to_byte_array()
	if list is PackedVector2Array:
		return (list as PackedVector2Array).to_byte_array()
	return PackedByteArray()


func _compare(a: HoleArmsScript, b: HoleArmsScript, when: String) -> bool:
	for name in LISTS:
		if a.get(name) != b.get(name):
			check(false, "%s: the arms' %s differs" % [when, name])
			return false
	for name in BYTES:
		if _bytes(a.get(name)) != _bytes(b.get(name)):
			check(false, "%s: the arms' %s differs" % [when, name])
			return false
	return true


func test_the_kernel_steps_and_draws_the_arms_as_the_gdscript_does() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	var a := HoleArmsScript.new(TRACKS)
	var b := HoleArmsScript.new(TRACKS)
	b.set_native(false)
	check(a.get(&"_kernel") != null, "the native side runs the kernel")
	check(b.get(&"_kernel") == null, "the other runs the GDScript")
	var placed_a: PlacedMotesScript = _placed()
	var placed_b: PlacedMotesScript = _placed()
	var track_a: PackedInt32Array = PackedInt32Array()
	var track_b: PackedInt32Array = PackedInt32Array()
	track_a.resize(HOLES)
	track_b.resize(HOLES)
	track_a.fill(-1)
	track_b.fill(-1)
	var now: float = 3.25
	var most_alive: int = 0
	var drawn: int = 0
	var let_go: int = 0
	var full: int = 0
	for frame in FRAMES:
		# Mostly a frame's time; now and then none, or a long one (motes too old to go on).
		var delta: float = 1.0 / 60.0 + float(frame % 3) * 0.003
		if frame % 17 == 9:
			delta = 0.0
		elif frame % 41 == 30:
			delta = 0.9
		now += delta
		# The budget a hole: all of MOTES, a share, a few (rings full), none.
		var many: int = [HoleArmsScript.MOTES, 40, 7, 0, HoleArmsScript.MOTES, 23][(frame / 13) % 6]
		for h in HOLES:
			# Hole h is drawn in windows of frames of its own; out of them it is gone (its track falls in).
			var shown: bool = ((frame + h * 7) / (11 + h % 5)) % 3 != 2
			if not shown:
				if track_a[h] >= 0:
					let_go += 1
				track_a[h] = -1
				track_b[h] = -1
				continue
			var fresh: bool = not a.is_open(track_a[h]) or a.is_seen(track_a[h])
			check_equal(fresh, not b.is_open(track_b[h]) or b.is_seen(track_b[h]), "frame %d hole %d: both tracks alike" % [frame, h])
			if fresh:
				track_a[h] = a.open(now, 17.0 if h % 2 == 0 else 0.0)
				track_b[h] = b.open(now, 17.0 if h % 2 == 0 else 0.0)
				if track_a[h] < 0:
					continue
			var way: Vector2 = Vector2(DMath.cos(float(h) * 1.3), DMath.sin(float(h) * 1.3))
			var at: Vector2 = Vector2(80.0 + float(h % 4) * 90.0, 60.0 + float(h / 4) * 70.0) + way * float(frame) * (0.3 + float(h % 3) * 0.9)
			# Hole 5 jumps far now and then (its speed counted at most MOST_SPEED); hole 3 stands still.
			if h == 5 and frame % 19 == 4:
				at += Vector2(400.0, -150.0)
			elif h == 3:
				at = Vector2(200.0, 200.0)
			var reach: float = 6.0 + float(h % 6) * 2.5
			var imploding: bool = (frame + h) % 29 > 22
			var inner: float = reach * (0.3 if imploding else 1.0)
			var emit: float = maxf(HoleArmsScript.emit_of(reach), inner + 1.0)
			var core: Color = Color(0.2 + 0.05 * float(h), 0.9, 0.4 + 0.03 * float(frame % 11), 1.0)
			a.see(track_a[h], at, inner, emit, not imploding, imploding, h * 3 - 2, core, delta)
			b.see(track_b[h], at, inner, emit, not imploding, imploding, h * 3 - 2, core, delta)
			if fresh and not imploding and many > 0:
				a.warm(track_a[h], now, many)
				b.warm(track_b[h], now, many)
				if not _compare(a, b, "frame %d hole %d warmed" % [frame, h]):
					return
		a.step(now, delta, many)
		b.step(now, delta, many)
		if not _compare(a, b, "frame %d stepped" % frame):
			return
		most_alive = maxi(most_alive, a.alive)
		for t in TRACKS:
			if a.is_open(t) and many > 0 and many < HoleArmsScript.MOTES and a.alive_of(t) >= many:
				full += 1
		# Drawn after a few rows of others' (now and then none), at a batch's clock of its own.
		for placed: PlacedMotesScript in [placed_a, placed_b]:
			placed.rows = frame % 3
			placed.hold(placed.rows)
			placed.set(&"_now", now + 0.125)
		var kind: int = frame % 5
		a.draw(placed_a, kind)
		b.draw(placed_b, kind)
		check_equal(placed_a.rows, placed_b.rows, "frame %d: rows drawn" % frame)
		var rows_a: PackedFloat32Array = placed_a.get(&"_buffer")
		var rows_b: PackedFloat32Array = placed_b.get(&"_buffer")
		if rows_a.slice(0, placed_a.rows * MotesScript.DRAW_STRIDE).to_byte_array() != rows_b.slice(0, placed_b.rows * MotesScript.DRAW_STRIDE).to_byte_array():
			check(false, "frame %d: the drawn rows differ" % frame)
			return
		drawn += placed_a.rows - frame % 3
		# Every 50th frame the motes go (particles off), the tracks stay.
		if frame % 50 == 49:
			a.clear_motes()
			b.clear_motes()
	check(most_alive > TRACKS * 20, "many motes fell at once: %d" % most_alive)
	check(drawn > 0, "motes drawn: %d" % drawn)
	check(let_go > 0, "holes went: %d" % let_go)
	check(full > 0, "rings full: %d" % full)
