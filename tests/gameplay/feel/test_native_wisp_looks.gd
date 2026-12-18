extends "res://tests/support/suite.gd"
## The wisps' look's native loop against its GDScript (native/README.md; `MoteKernel.wisp_rows`,
## native/src/wisp_looks.cpp): two looks, one running the kernel and one the GDScript
## (`WispLooks.set_native`), each with births of its own seeded alike, are handed the same view frame
## after frame: wisps new, moving (trails), standing, fading in and out, spent (no trail), unseen,
## of elements and of none (their caster's ramp), of casters past the table and of many casters,
## wisps whose rows grow past the lists, rows taken over by a new wisp, a wisp leaping to infinity,
## frames whose births run out, births already part filled when the wisps' look is drawn, and frames
## with no births at all. Past the frames whose rows grow, a frame hands back at most a wisp a
## caster (and the spare slot's changes). After every frame the two looks'
## rows and lists, and the births' rows, counters and random state, must be equal byte for byte.
##
## Without the native module the test only says so (SPELLMERGE_NATIVE=required fails it).
const WispLooksScript := preload("res://gameplay/feel/wisp_looks.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const NativeScript := preload("res://core/native/native.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

const FRAMES: int = 40
const WISPS: int = 700
## The look's members compared after every frame.
const LISTS: Array[StringName] = [&"_count", &"_frame", &"_row_id", &"_row_frame", &"_row_at", &"_ramp", &"_ramp_frame", &"_ramp_colour", &"_spare_caster"]
## The casters in the table the view's wisps have, and how many more a frame may hand back: the
## spare slot's changes of caster past the table.
const CASTERS: int = 10
const SPARE_CHANGES: int = 16


## A caster's ramp, as Feel's `_swing_ramp` answers: the hats' for 0 to 3, anything else for others.
static func _ramp_of(caster: int) -> int:
	return posmod(caster, 7) - 1


func _look(native: bool) -> WispLooksScript:
	var look: WispLooksScript = own(WispLooksScript.new()) as WispLooksScript
	root.add_child(look)
	look.set_native(native)
	return look


## The view of frame `frame`: WISPS wisps, a share of them new each frame (a new id at its row).
func _fill(view: WispView, frame: int, rng: RandomNumberGenerator) -> void:
	var wisps: int = WISPS - (frame % 7) * 40
	view.hold(WISPS)
	view.wisps = wisps
	for r in wisps:
		# Each wisp keeps its row while it lasts; every 9th row takes a new wisp now and then, and
		# the rows reach further as the frames go (the look's lists grow).
		var row: int = r * (1 + frame / 10)
		var reborn: bool = (r % 9 == frame % 9)
		var id: int = r * 1000 + (frame if reborn else 0) + 17
		view.id[r] = id
		view.row[r] = row
		var base: Vector2 = Vector2(float(r % 40) * 23.0, float(r / 40) * 19.0)
		# Most drift; every 5th stands; every 11th leaps far (a long trail); one leaps to infinity.
		var drift: Vector2 = Vector2(DMath.cos(float(frame) * 0.3 + r), DMath.sin(float(frame) * 0.21 + r * 0.5)) * rng.randf_range(0.5, 9.0)
		if r % 5 == 0:
			drift = Vector2.ZERO
		elif r % 11 == 0:
			drift *= 40.0
		view.at[r] = base + drift * float(frame)
		if r == 13 and frame == 20:
			view.at[r] = Vector2(INF, 4.0)
		view.vel[r] = drift
		view.age[r] = rng.randf_range(0.0, 0.3) if r % 4 == 0 else float(frame) * 0.05 + float(r % 13) * 0.4
		if r % 17 == 0:
			view.age[r] = 0.0
		view.fade[r] = 0.0 if r % 6 != 0 else rng.randf_range(0.0, 1.2)
		# Casters 0 to 9, now and then none (-1) or, more rarely, one past the table.
		var caster: int = r % CASTERS
		if r % 97 == 50:
			caster = ProjectilesScript.ACTORS + 3
		elif r % 23 == 0:
			caster = -1
		view.caster[r] = caster
		view.tag[r] = (r % 6) * 5 + (int(r % 4) << ProjectilesScript.SPARK_TAG_BITS) - (1 if r % 31 == 0 else 0)
		view.look[r] = (1 << (r % 5)) | ((r % 3) << ProjectilesScript.SPARK_FLAG_SHIFT)
		# White (no element), white but for a rounding (still none) or with another alpha, or a colour.
		view.core[r] = Color.WHITE if r % 3 == 0 else Color(rng.randf(), rng.randf(), rng.randf(), 0.5)
		if r % 19 == 1:
			view.core[r] = Color(0.9999999, 1.0, 1.0, 0.3)
		view.radius[r] = 1.0
		# Each size a size card makes (none, Bigger, four Bigger) and an odd one between.
		view.grown[r] = [1.0, 1.6, 6.5536, 0.7531][r % 4]


func _compare(a: WispLooksScript, b: WispLooksScript, ba: BirthsScript, bb: BirthsScript, when: String) -> bool:
	var same: bool = true
	for name in LISTS:
		if a.get(name) != b.get(name):
			check(false, "%s: the look's %s differs" % [when, name])
			same = false
	var rows_a: PackedFloat32Array = a.get(&"_rows")
	var rows_b: PackedFloat32Array = b.get(&"_rows")
	if rows_a.to_byte_array() != rows_b.to_byte_array():
		check(false, "%s: the batch's rows differ" % when)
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


func test_the_kernel_draws_the_wisps_as_the_gdscript_does() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	var a: WispLooksScript = _look(true)
	var b: WispLooksScript = _look(false)
	check(a.get(&"_kernel") != null, "the native side runs the kernel")
	check(b.get(&"_kernel") == null, "the other runs the GDScript")
	var births_a := BirthsScript.new(77)
	var births_b := BirthsScript.new(77)
	var view := WispView.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4412
	var ramp_of: Callable = _ramp_of
	var drawn: int = 0
	var natively: int = 0
	var dropped: int = 0
	var born: int = 0
	for frame in FRAMES:
		_fill(view, frame, rng)
		# Most frames start with births others laid (Feel's swings, lobs and saws draw first).
		if frame % 3 != 2:
			births_a.clear()
			births_b.clear()
		for n in frame % 4 * 30:
			var at := Vector2(float(n), float(frame))
			births_a.add(at, Vector2.UP, 1, 2, 3, Color.RED, n)
			births_b.add(at, Vector2.UP, 1, 2, 3, Color.RED, n)
		# Every 8th frame has no births (motes off).
		var off: bool = frame % 8 == 5
		a.step(view, ramp_of, null if off else births_a)
		b.step(view, ramp_of, null if off else births_b)
		if not _compare(a, b, births_a, births_b, "frame %d" % frame):
			return
		drawn += int(a.get(&"_count"))
		natively += view.wisps - a.handed
		if frame % 10 != 0:
			check(a.handed <= CASTERS + SPARE_CHANGES, "frame %d: %d wisps handed back" % [frame, a.handed])
		dropped += births_a.dropped
		born += births_a.count
	check(drawn > 0 and drawn < FRAMES * WISPS, "wisps drawn and wisps not seen: %d" % drawn)
	check(natively > FRAMES * WISPS / 2, "most wisps were drawn by the kernel: %d" % natively)
	check(born > 0, "trails laid: %d births" % born)
	check(dropped > 0, "a frame ran out of births: %d dropped" % dropped)
