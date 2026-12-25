extends "res://tests/support/suite.gd"
## The lobs' look's native loop against its GDScript (native/README.md; `MoteKernel.lob_rows`,
## native/src/lob_looks.cpp): two looks, one running the kernel and one the GDScript
## (`LobLooks.set_native`), each with births of its own seeded alike, are handed the same view frame
## after frame: lobs new, flying (trails, and their fuse's smoke listed), standing (none), landing
## and hopping (a new throw), thrown long and short (high and low arcs) and past their landing
## (their share past 1), of elements and of none (their caster's ramp), of casters past the table and
## of many casters, lobs that come and go and change their order, a lob thrown to infinity, frames
## whose births run out, births already part filled when the lobs' look is drawn, frames with no
## births at all. A frame hands back at most a lob a caster (and the spare slot's changes). After
## every frame the two looks' colours, lists and smoke, and the births' rows, counters and random
## state, must be equal byte for byte.
##
## Without the native module the test only says so (SPELLMERGE_NATIVE=required fails it).
const LobLooksScript := preload("res://gameplay/feel/lob_looks.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const NativeScript := preload("res://core/native/native.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

const FRAMES: int = 40
const LOBS: int = 400
## The look's members compared after every frame (its float lists as bytes, below).
const LISTS: Array[StringName] = [&"_frame", &"_hint", &"_last_count", &"_last_id", &"_ramp", &"_ramp_frame", &"_ramp_colour", &"_spare_caster", &"_plumes"]
const BYTES: Array[StringName] = [&"_last_at", &"_colour", &"_plume_at", &"_plume_back"]
## The casters in the table the view's lobs have, and how many more a frame may hand back: the
## spare slot's changes of caster past the table.
const CASTERS: int = 10
const SPARE_CHANGES: int = 16


## A caster's ramp, as Feel's `_swing_ramp` answers: the hats' for 0 to 3, anything else for others.
static func _ramp_of(caster: int) -> int:
	return posmod(caster, 7) - 1


func _look(native: bool) -> LobLooksScript:
	var look: LobLooksScript = own(LobLooksScript.new()) as LobLooksScript
	root.add_child(look)
	look.set_native(native)
	return look


## The view of frame `frame`: up to LOBS lobs; some land and new ones are thrown each frame, and every
## 6th frame the lobs come in another order (the look's search of last frame's lists goes round).
func _fill(view: LobView, frame: int, rng: RandomNumberGenerator) -> void:
	var lobs: int = LOBS - (frame % 7) * 30
	view.hold(LOBS)
	view.lobs = lobs
	for n in lobs:
		# Mostly in order; every 6th frame from the middle round, and now and then two swapped.
		var r: int = n
		if frame % 6 == 3:
			r = (n + lobs / 2) % lobs
		elif frame % 5 == 1 and n % 13 == 0 and n + 1 < lobs:
			r = n + 1
		elif frame % 5 == 1 and n % 13 == 1:
			r = n - 1
		# Every 9th lob is a new one now and then.
		var reborn: bool = (n % 9 == frame % 9)
		view.id[r] = n * 1000 + (frame if reborn else 0) + 17
		var from: Vector2 = Vector2(float(n % 40) * 23.0, float(n / 40) * 19.0) + Vector2(0.25, 0.75) * float(n % 4)
		var way: Vector2 = Vector2(DMath.cos(float(n) * 0.7), DMath.sin(float(n) * 0.7))
		# Thrown short and long; every 5th lies still on the floor (thrown nowhere, its share stuck).
		view.from[r] = from
		view.to[r] = from + way * rng.randf_range(10.0, 220.0)
		view.seconds[r] = rng.randf_range(0.2, 1.4)
		var share: float = fmod(float(frame) * 0.031 + float(n % 50) * 0.02, 1.0)
		if n % 5 == 0:
			view.to[r] = from
			share = 0.5
		# Every 17th is past its landing; every 23rd hops (a new throw from where it landed).
		elif n % 17 == 0:
			share = 1.0 + float(frame % 3) * 0.2
		elif n % 23 == 0 and frame % 4 == 2:
			share = 0.0
		view.share[r] = share
		# Lob 13 is thrown to infinity for a frame (a trail to infinity, then from it).
		if n == 13 and (frame == 20 or frame == 21):
			view.to[r] = Vector2(INF, 4.0)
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
		view.radius[r] = 12.0 + float(n % 7) * 3.0
		view.grown[r] = [1.0, 1.6, 6.5536, 0.7531][n % 4]


## The bytes of a packed array (a float list compared to the bit).
static func _bytes(list: Variant) -> PackedByteArray:
	if list is PackedVector2Array:
		return (list as PackedVector2Array).to_byte_array()
	if list is PackedColorArray:
		return (list as PackedColorArray).to_byte_array()
	return PackedByteArray()


func _compare(a: LobLooksScript, b: LobLooksScript, ba: BirthsScript, bb: BirthsScript, when: String) -> bool:
	var same: bool = true
	for name in LISTS:
		if a.get(name) != b.get(name):
			check(false, "%s: the look's %s differs" % [when, name])
			same = false
	for name in BYTES:
		if _bytes(a.get(name)) != _bytes(b.get(name)):
			check(false, "%s: the look's %s differs" % [when, name])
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


func test_the_kernel_draws_the_lobs_as_the_gdscript_does() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	var a: LobLooksScript = _look(true)
	var b: LobLooksScript = _look(false)
	check(a.get(&"_kernel") != null, "the native side runs the kernel")
	check(b.get(&"_kernel") == null, "the other runs the GDScript")
	var births_a := BirthsScript.new(77)
	var births_b := BirthsScript.new(77)
	var view := LobView.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4412
	var ramp_of: Callable = _ramp_of
	var drawn: int = 0
	var natively: int = 0
	var dropped: int = 0
	var born: int = 0
	var smoke: int = 0
	for frame in FRAMES:
		_fill(view, frame, rng)
		# Most frames start with births others laid (Feel's swings draw first).
		if frame % 3 != 2:
			births_a.clear()
			births_b.clear()
		for n in frame % 4 * 30:
			var at := Vector2(float(n), float(frame))
			births_a.add(at, Vector2.UP, 1, 2, 3, Color.RED, n)
			births_b.add(at, Vector2.UP, 1, 2, 3, Color.RED, n)
		# Every 8th frame has no births (motes off).
		var off: bool = frame % 8 == 5
		a.step(view, ramp_of, null if off else births_a, 1.0 / 60.0)
		b.step(view, ramp_of, null if off else births_b, 1.0 / 60.0)
		if not _compare(a, b, births_a, births_b, "frame %d" % frame):
			return
		drawn += a.drawn()
		natively += view.lobs - a.handed
		smoke += int(a.get(&"_plumes"))
		check(a.handed <= CASTERS + SPARE_CHANGES, "frame %d: %d lobs handed back" % [frame, a.handed])
		dropped += births_a.dropped
		born += births_a.count
	check(drawn > 0, "lobs drawn: %d" % drawn)
	check(natively > FRAMES * LOBS / 2, "most lobs were drawn by the kernel: %d" % natively)
	check(born > 0, "trails laid: %d births" % born)
	check(smoke > 0, "fuses smoked: %d" % smoke)
	check(dropped > 0, "a frame ran out of births: %d dropped" % dropped)
