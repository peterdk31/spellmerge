extends "res://tests/support/suite.gd"
## The saw discs' look's native loop against its GDScript (native/README.md; `MoteKernel.saw_rows`,
## native/src/saw_looks.cpp): two looks, one running the kernel and one the GDScript
## (`SawLooks.set_native`), each with births of its own seeded alike, are handed the same view frame
## after frame: discs new (growing in), rolling (trails), standing, near their end (fading), grinding
## a wall on either side (sparks) and rolling free, of elements and of none (their caster's ramp), of
## casters past the table and of many casters, discs that come and go and change their order, a disc
## leaping to infinity, frames whose births run out, births already part filled when the saws' look
## is drawn, frames with no births at all, and frames of no time. A frame hands back at most a disc
## a caster (and the spare slot's changes). After every frame the two looks' rows and lists, and the
## births' rows, counters and random state, must be equal byte for byte.
##
## Without the native module the test only says so (SPELLMERGE_NATIVE=required fails it).
const SawLooksScript := preload("res://gameplay/feel/saw_looks.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const NativeScript := preload("res://core/native/native.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

const FRAMES: int = 40
const DISCS: int = 500
## The look's members compared after every frame (its rows as bytes, below).
const LISTS: Array[StringName] = [&"_frame", &"_hint", &"_last_count", &"_last_id", &"_last_at", &"_last_shown", &"_ramp", &"_ramp_frame", &"_ramp_colour", &"_spare_caster"]
## The casters in the table the view's discs have, and how many more a frame may hand back: the
## spare slot's changes of caster past the table.
const CASTERS: int = 10
const SPARE_CHANGES: int = 16


## A caster's ramp, as Feel's `_swing_ramp` answers: the hats' for 0 to 3, anything else for others.
static func _ramp_of(caster: int) -> int:
	return posmod(caster, 7) - 1


func _look(native: bool) -> SawLooksScript:
	var look: SawLooksScript = own(SawLooksScript.new()) as SawLooksScript
	root.add_child(look)
	look.set_native(native)
	return look


## The view of frame `frame`: up to DISCS discs; some end and new ones come each frame, and every
## 6th frame the discs come in another order (the look's search of last frame's lists goes round).
func _fill(view: SawView, frame: int, rng: RandomNumberGenerator) -> void:
	var discs: int = DISCS - (frame % 7) * 40
	view.hold(DISCS)
	view.discs = discs
	for n in discs:
		# Mostly in order; every 6th frame from the middle round, and now and then two swapped.
		var r: int = n
		if frame % 6 == 3:
			r = (n + discs / 2) % discs
		elif frame % 5 == 1 and n % 13 == 0 and n + 1 < discs:
			r = n + 1
		elif frame % 5 == 1 and n % 13 == 1:
			r = n - 1
		# Every 9th disc is a new one now and then.
		var reborn: bool = (n % 9 == frame % 9)
		view.id[r] = n * 1000 + (frame if reborn else 0) + 17
		var base: Vector2 = Vector2(float(n % 40) * 23.0, float(n / 40) * 19.0)
		var way: Vector2 = Vector2(DMath.cos(float(n) * 0.7), DMath.sin(float(n) * 0.7))
		# Most roll; every 5th stands; every 11th leaps far (a long trail); one leaps to infinity.
		var speed: float = rng.randf_range(0.3, 6.0)
		if n % 5 == 0:
			speed = 0.0
		elif n % 11 == 0:
			speed *= 30.0
		view.at[r] = base + way * speed * float(frame) + Vector2(0.25, 0.75) * float(n % 4)
		# Disc 13 leaps to infinity and stays one frame (a trail to infinity, then from it), grinding.
		if n == 13 and (frame == 20 or frame == 21):
			view.at[r] = Vector2(INF, 4.0)
		view.dir[r] = way
		view.side[r] = [0, 1, -1][n % 3]
		# Most grind, rolling free (side 0) too; every 4th not.
		view.grind[r] = 1 if n % 4 != 1 or n == 13 else 0
		view.turned[r] = float(frame) * 0.9 + float(n) * 0.37 - 40.0
		view.share[r] = fmod(float(frame) * 0.02 + float(n % 50) * 0.02, 1.0)
		# Casters 0 to 9, now and then none (-1) or, more rarely, one past the table.
		var caster: int = n % CASTERS
		if n % 97 == 50:
			caster = ProjectilesScript.ACTORS + 3
		elif n % 23 == 0:
			caster = -1
		view.caster[r] = caster
		view.tag[r] = (n % 6) * 5 + (int(n % 4) << ProjectilesScript.SPARK_TAG_BITS) - (1 if n % 31 == 0 else 0)
		view.look[r] = (1 << (n % 5)) | ((n % 3) << ProjectilesScript.SPARK_FLAG_SHIFT)
		# White (no element), white but for a rounding (still none), with another alpha, or a colour.
		view.core[r] = Color.WHITE if n % 3 == 0 else Color(rng.randf(), rng.randf(), rng.randf(), 0.5)
		if n % 19 == 1:
			view.core[r] = Color(0.9999999, 1.0, 1.0, 0.3)
		elif n % 19 == 2:
			view.core[r] = Color(0.9999999, 1.0, 1.0, 1.0)
		view.radius[r] = 5.0 + float(n % 7) * 1.3
		view.grown[r] = [1.0, 1.6, 6.5536, 0.7531][n % 4]


func _compare(a: SawLooksScript, b: SawLooksScript, ba: BirthsScript, bb: BirthsScript, when: String) -> bool:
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
	var shown_a: PackedFloat32Array = a.get(&"_last_shown")
	var shown_b: PackedFloat32Array = b.get(&"_last_shown")
	if shown_a.to_byte_array() != shown_b.to_byte_array():
		check(false, "%s: the discs' times shown differ" % when)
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


func test_the_kernel_draws_the_discs_as_the_gdscript_does() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	var a: SawLooksScript = _look(true)
	var b: SawLooksScript = _look(false)
	check(a.get(&"_kernel") != null, "the native side runs the kernel")
	check(b.get(&"_kernel") == null, "the other runs the GDScript")
	var births_a := BirthsScript.new(77)
	var births_b := BirthsScript.new(77)
	var view := SawView.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4412
	var ramp_of: Callable = _ramp_of
	var drawn: int = 0
	var natively: int = 0
	var dropped: int = 0
	var born: int = 0
	var sparks: int = 0
	for frame in FRAMES:
		_fill(view, frame, rng)
		# Most frames start with births others laid (Feel's swings and lobs draw first).
		if frame % 3 != 2:
			births_a.clear()
			births_b.clear()
		for n in frame % 4 * 30:
			var at := Vector2(float(n), float(frame))
			births_a.add(at, Vector2.UP, 1, 2, 3, Color.RED, n)
			births_b.add(at, Vector2.UP, 1, 2, 3, Color.RED, n)
		var before: int = births_b.count
		# Every 8th frame has no births (motes off); every 10th no time.
		var off: bool = frame % 8 == 5
		var delta: float = 0.0 if frame % 10 == 7 else 1.0 / 60.0 + float(frame % 3) * 0.004
		a.step(view, ramp_of, null if off else births_a, delta)
		b.step(view, ramp_of, null if off else births_b, delta)
		if not _compare(a, b, births_a, births_b, "frame %d" % frame):
			return
		drawn += a.drawn()
		natively += view.discs - a.handed
		check(a.handed <= CASTERS + SPARE_CHANGES, "frame %d: %d discs handed back" % [frame, a.handed])
		dropped += births_a.dropped
		born += births_a.count
		for i in range(before, births_b.count):
			if births_b.rows[i * BirthsScript.STRIDE + ProjectilesScript.SPARK_KIND] == 0.0:
				sparks += 1
	check(drawn > 0, "discs drawn: %d" % drawn)
	check(natively > FRAMES * DISCS / 2, "most discs were drawn by the kernel: %d" % natively)
	check(born > 0, "trails laid: %d births" % born)
	check(sparks > 0, "sparks thrown: %d" % sparks)
	check(dropped > 0, "a frame ran out of births: %d dropped" % dropped)
