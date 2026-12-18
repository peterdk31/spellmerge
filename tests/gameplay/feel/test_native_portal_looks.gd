extends "res://tests/support/suite.gd"
## The portals' look's native loop against its GDScript (native/README.md; `MoteKernel.portal_rows`,
## native/src/portal_looks.cpp): two looks, one running the kernel and one the GDScript
## (`PortalLook.set_native`), are handed the same view frame after frame: portals opening (tall, then
## wide), open, closing and held open (no end), and too thin yet to draw; of no infusion, of a few and
## of more than a gate's loose motes; of many casters and looks (the pairs asked once a frame); with
## one exit or several, with no mouth, with no gates; gates facing every way (their up turned) and
## facing nowhere, of many sizes; lines short, long (more than a row of dots) and too short to draw;
## gates in no view, in one view, in either of two, and with every view (and frames of no gate in
## a view, the room for the motes' rows not grown by them); casters of their own ramps; and frames with the motes
## off. The motes' rows start with little room, so portals are handed back while they grow. After
## every frame the two looks' lens rows, counts and pairs, and their motes' rows and counts, must be
## equal byte for byte.
##
## Without the native module the test only says so (SPELLMERGE_NATIVE=required fails it).
const PortalLookScript := preload("res://gameplay/feel/portal_look.gd")
const PortalMotesScript := preload("res://gameplay/feel/portal_motes.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const NativeScript := preload("res://core/native/native.gd")

const FRAMES: int = 40
const PORTALS: int = 120
## The look's members compared after every frame (its lens rows as bytes, below).
const LISTS: Array[StringName] = [&"gates_drawn", &"gates_unseen", &"_pairs", &"_pair_caster", &"_pair_look", &"_pair_colour", &"_pair_source"]
## Its motes' members compared (their rows as bytes, below).
const MOTE_LISTS: Array[StringName] = [&"rows", &"motes"]
## The casters and looks the view's portals have: a frame hands back at most a portal a pair, and a
## few more while the motes' rows grow.
const CASTERS: int = 6
const LOOKS: int = 3
const GROWTHS: int = 8
const FIRE := Color("e0592f")
const FROST := Color("7fd4f0")
const STORM := Color("c8b8ff")


## The look with each caster's ramp of its own, as Feel's actor table answers: the hats' for 0 to
## 3, anything else for others (so the pairs' colours hang on the caster, not the look alone).
class RampedLook extends "res://gameplay/feel/portal_look.gd":
	func _ramp_of(caster: int, _table: ActorsView) -> int:
		return posmod(caster, 7) - 1


func _look(native: bool) -> PortalLookScript:
	var look: PortalLookScript = own(RampedLook.new()) as PortalLookScript
	root.add_child(look)
	look.set_native(native)
	return look


## The infusions of portal `n`: none, one, two, three, or twelve (more than a gate's loose motes).
static func _infusions(n: int) -> PackedColorArray:
	match n % 5:
		0:
			return PackedColorArray()
		1:
			return PackedColorArray([FIRE])
		2:
			return PackedColorArray([FIRE, FROST])
		3:
			return PackedColorArray([FROST, STORM, FIRE])
	var many := PackedColorArray()
	for i in 12:
		many.append(Color(float(i) / 12.0, 0.5, 1.0 - float(i) / 12.0))
	return many


## The view of frame `frame`: up to PORTALS portals, each of up to five gates.
func _fill(view: PortalView, frame: int, tints: Array[PackedColorArray]) -> void:
	var portals: int = PORTALS - (frame % 5) * 17
	view.hold_portals(PORTALS)
	view.hold_gates(PORTALS * 5)
	view.portals = portals
	var g: int = 0
	for n in portals:
		view.key[n] = n * 7919 + frame * 3 - (40000 if n % 13 == 0 else 0)
		view.caster[n] = (n + frame) % CASTERS - (1 if n % 11 == 0 else 0)
		view.look[n] = (n % LOOKS) << 2
		view.core[n] = Color(0.2 + float(n % 7) * 0.1, 0.4, 0.9, 0.7)
		view.infusions[n] = tints[n % tints.size()]
		# Opening (a frame at a time), open, closing, held, and just opened (too thin to draw).
		var age: float = float(frame) * 0.021 + float(n % 9) * 0.07
		view.since[n] = 0.0 if n % 17 == 3 else age
		view.left[n] = INF if n % 4 == 0 else 2.0 - float(frame) * 0.05 - float(n % 6) * 0.11
		var count: int = 0 if n % 19 == 7 else 1 + n % 5
		view.first_gate[n] = g
		view.gate_count[n] = count
		var base := Vector2(float(n % 12) * 160.0 - 300.0, float(n / 12) * 140.0 - 200.0)
		for i in count:
			# The first is its mouth, but for every 23rd portal (no mouth).
			view.mouth[g] = 1 if i == 0 and n % 23 != 5 else 0
			# Exits near (a short line), far (more than a row of dots) or on the mouth (none).
			var reach: float = [0.0, 70.0, 400.0, 5.0, 130.0][i] + float(frame) * 1.5
			var turn: float = float(n) * 0.9 + float(i) * 1.7 + float(frame) * 0.05
			view.centre[g] = base + Vector2(DMath.cos(turn), DMath.sin(turn)) * reach
			view.face[g] = Vector2.ZERO if (n + i) % 10 == 4 else Vector2(DMath.cos(turn * 1.3), DMath.sin(turn * 1.3)) * (0.5 + float(i))
			view.radius[g] = 6.0 + float((n + i) % 5) * 3.5
			g += 1
	view.gates = g


## The views of frame `frame`: none (every gate), one box, two boxes, one with no area, and one far
## from every gate.
static func _seen(frame: int, boxes: ViewBoxesScript) -> ViewBoxesScript:
	match frame % 5:
		0:
			return null
		1:
			boxes.set_one(Rect2(-100.0 + float(frame) * 10.0, -50.0, 900.0, 500.0))
		2:
			boxes.set_one(Rect2(0.0, 0.0, 600.0, 400.0))
			boxes.add(Rect2(1000.0, 900.0, 400.0, 300.0))
		3:
			boxes.set_one(Rect2())
		4:
			boxes.set_one(Rect2(90000.0, 90000.0, 600.0, 400.0))
	return boxes


func _compare(a: PortalLookScript, b: PortalLookScript, when: String) -> bool:
	var same: bool = true
	for name in LISTS:
		if a.get(name) != b.get(name):
			check(false, "%s: the look's %s differs (%s, %s)" % [when, name, a.get(name), b.get(name)])
			same = false
	var rows_a: PackedFloat32Array = a.get(&"_rows")
	var rows_b: PackedFloat32Array = b.get(&"_rows")
	if rows_a.to_byte_array() != rows_b.to_byte_array():
		check(false, "%s: the lenses' rows differ" % when)
		same = false
	var motes_a: PortalMotesScript = a.get(&"_motes")
	var motes_b: PortalMotesScript = b.get(&"_motes")
	for name in MOTE_LISTS:
		if motes_a.get(name) != motes_b.get(name):
			check(false, "%s: the motes' %s differs (%s, %s)" % [when, name, motes_a.get(name), motes_b.get(name)])
			same = false
	var buffer_a: PackedFloat32Array = motes_a.get(&"_buffer")
	var buffer_b: PackedFloat32Array = motes_b.get(&"_buffer")
	if buffer_a.to_byte_array() != buffer_b.to_byte_array():
		check(false, "%s: the motes' rows differ" % when)
		same = false
	return same


func test_the_kernel_draws_the_portals_as_the_gdscript_does() -> void:
	if not NativeScript.loaded():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var kinds: Array[MoteKind] = []
	for kind: Resource in registry.get_all(&"motes"):
		kinds.append(kind as MoteKind)
	var pool: MotesScript = own(MotesScript.new(256, 0, kinds)) as MotesScript
	root.add_child(pool)
	var a: PortalLookScript = _look(true)
	var b: PortalLookScript = _look(false)
	check(a.get(&"_kernel") != null, "the native side runs the kernel")
	check(b.get(&"_kernel") == null, "the other runs the GDScript")
	var tints: Array[PackedColorArray] = []
	for n in 5:
		tints.append(_infusions(n))
	var view := PortalView.new()
	var boxes_a := ViewBoxesScript.new()
	var boxes_b := ViewBoxesScript.new()
	var drawn: int = 0
	var unseen: int = 0
	var placed: int = 0
	var natively: int = 0
	for frame in FRAMES:
		_fill(view, frame, tints)
		# Every 7th frame the motes are off.
		var motes: MotesScript = null if frame % 7 == 6 else pool
		var clock: float = float(frame) / 60.0
		a.step(view, null, motes, clock, _seen(frame, boxes_a))
		b.step(view, null, motes, clock, _seen(frame, boxes_b))
		if not _compare(a, b, "frame %d" % frame):
			return
		drawn += a.gates_drawn
		unseen += a.gates_unseen
		placed += a.motes_placed
		natively += view.portals - a.handed
		check(a.handed <= (CASTERS + 1) * LOOKS + GROWTHS, "frame %d: %d portals handed back" % [frame, a.handed])
	check(drawn > 0, "lenses drawn: %d" % drawn)
	check(unseen > 0, "gates left out, in no view: %d" % unseen)
	check(placed > 0, "motes placed: %d" % placed)
	check(natively > FRAMES * PORTALS / 2, "most portals were drawn by the kernel: %d" % natively)
