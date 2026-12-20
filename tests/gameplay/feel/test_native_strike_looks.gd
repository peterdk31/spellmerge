extends "res://tests/support/suite.gd"
## The thunderbolts' look's native rows against its GDScript (native/README.md;
## `MoteKernel.strike_rows`, native/src/strike_looks.cpp): two looks, one running the kernel and one
## the GDScript (`ThunderboltLooks.set_native`), are handed the same view frame after frame: bolts
## new (growing down from the sky), whole, flickering (two shapes cross-faded) and fading, past their
## life, bare (their caster's ramp) and of one, two and three infusions (a braid), stacked 1 to 6
## (more than `STACK_MOST`), grown 0.75 to 6.5 times, of casters past the table and of many casters,
## bolts that come and go and change their order. A frame hands back at most a bolt a caster (and the
## spare slot's changes). After every frame the two looks' colours, brightness, segments and triangle
## lists (`MoteKernel.strike_tris` against `_tris`: the glow, the core, the light, the flash and the
## rings) must be equal byte for byte.
##
## Without the native module the test only says so (SPELLMERGE_NATIVE=required fails it).
const LooksScript := preload("res://gameplay/feel/thunderbolt_looks.gd")
const NativeScript := preload("res://core/native/native.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

const FRAMES: int = 40
const BOLTS: int = 60
## The look's members compared after every frame (its float lists as bytes, below).
const LISTS: Array[StringName] = [&"_frame", &"_segs", &"_ramp", &"_ramp_frame", &"_ramp_colour", &"_spare_caster",
	&"_glow_made", &"_core_made", &"_light_made", &"_flash_made", &"_ring_made"]
const BYTES: Array[StringName] = [&"_seg_a", &"_seg_b", &"_seg_glow", &"_seg_core", &"_seg_wide", &"_seg_thin", &"_colour", &"_bright",
	&"_glow_at", &"_glow_col", &"_glow_idx", &"_core_at", &"_core_col", &"_core_idx", &"_light_at", &"_light_col", &"_light_idx",
	&"_flash_at", &"_flash_col", &"_flash_idx", &"_ring_at", &"_ring_col", &"_ring_idx"]
const CASTERS: int = 10
const SPARE_CHANGES: int = 16
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"lightning", &"void", &"oil", &"water", &"storm", &"mend"]


## A caster's ramp, as Feel's `_swing_ramp` answers: the hats' for 0 to 3, anything else for others.
static func _ramp_of(caster: int) -> int:
	return posmod(caster, 7) - 1


func _look(native: bool) -> LooksScript:
	var look: LooksScript = own(LooksScript.new()) as LooksScript
	root.add_child(look)
	look.set_native(native)
	return look


## The view of frame `frame`: up to BOLTS bolts of every age, size, stack and braid, in another order
## every 6th frame.
func _fill(view: ThunderboltView, frame: int, rng: RandomNumberGenerator) -> void:
	var bolts: int = BOLTS - (frame % 5) * 7
	view.hold(BOLTS)
	view.bolts = bolts
	for n in bolts:
		var r: int = (n + bolts / 2) % bolts if frame % 6 == 3 else n
		view.id[r] = n * 1000 + (frame if n % 9 == frame % 9 else 0) + 17
		view.at[r] = Vector2(float(n % 10) * 61.0 + 0.25, float(n / 10) * 47.0 + 0.75) + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
		# Every age: growing, whole, flickering, cross-fading, fading and past its life.
		view.age[r] = fmod(float(frame) * (1.0 / 60.0) + float(n % 23) * 0.017, 0.42)
		view.life[r] = [0.3, 0.3, 0.6, 0.08][n % 4]
		view.stack[r] = 1 + n % 6
		var caster: int = n % CASTERS
		if n % 29 == 14:
			caster = ProjectilesScript.ACTORS + 3
		elif n % 11 == 0:
			caster = -1
		view.caster[r] = caster
		view.tag[r] = n
		view.look[r] = 1 << (n % 5)
		view.radius[r] = 18.0 + float(n % 7) * 4.0
		view.grown[r] = [1.0, 1.6, 6.5536, 0.75][n % 4]
		var elements: Array[StringName] = []
		var looks := PackedColorArray()
		for k in n % 5:
			elements.append(ELEMENTS[(n + k * 3) % ELEMENTS.size()])
			looks.append(Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		view.set_strands(r, elements, looks)
		view.core[r] = looks[0] if not looks.is_empty() else Color.WHITE


static func _bytes(list: Variant) -> PackedByteArray:
	if list is PackedVector2Array:
		return (list as PackedVector2Array).to_byte_array()
	if list is PackedColorArray:
		return (list as PackedColorArray).to_byte_array()
	if list is PackedFloat32Array:
		return (list as PackedFloat32Array).to_byte_array()
	if list is PackedInt32Array:
		return (list as PackedInt32Array).to_byte_array()
	return PackedByteArray()


func _compare(a: LooksScript, b: LooksScript, when: String) -> bool:
	var same: bool = true
	for name in LISTS:
		if a.get(name) != b.get(name):
			check(false, "%s: the look's %s differs (%s, %s)" % [when, name, a.get(name), b.get(name)] if name == &"_segs" else "%s: the look's %s differs" % [when, name])
			same = false
	for name in BYTES:
		if _bytes(a.get(name)) != _bytes(b.get(name)):
			check(false, "%s: the look's %s differs" % [when, name])
			same = false
	return same


func test_the_kernel_makes_the_bolts_as_the_gdscript_does() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	var a: LooksScript = _look(true)
	var b: LooksScript = _look(false)
	check(a.get(&"_kernel") != null, "the native side runs the kernel")
	check(b.get(&"_kernel") == null, "the other runs the GDScript")
	var view := ThunderboltView.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2012
	var ramp_of: Callable = _ramp_of
	var segs: int = 0
	var natively: int = 0
	for frame in FRAMES:
		_fill(view, frame, rng)
		a.step(view, ramp_of)
		b.step(view, ramp_of)
		segs += a.segment_count()
		natively += view.bolts - a.handed
		check(a.handed <= CASTERS + 1 + SPARE_CHANGES, "frame %d hands back at most a bolt a caster (%d)" % [frame, a.handed])
		if not _compare(a, b, "frame %d" % frame):
			return
	check(segs > FRAMES * BOLTS * 10, "it made segments (%d)" % segs)
	check(natively > FRAMES * BOLTS / 2, "most bolts were made natively (%d)" % natively)
	check(a.get(&"_light_at").size() == view.bolts * LooksScript.DISC_POINTS and a.get(&"_ring_idx").size() == view.bolts * 2 * LooksScript.RING_INDICES, "a disc and two rings a bolt")
