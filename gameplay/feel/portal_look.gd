extends Node2D
## The portals' gates while they are open (docs/milestones/portal.md, "Looks and sound";
## docs/milestones/carrier-looks-fixes.md, phase 2): Feel's portal look (`Carrier.LOOK_PORTAL`), drawn
## every frame from one typed read of the open portals (the spell runtime's view's, `SpellsView.portals`: a `PortalView`).
##
## Each gate is a mote rift (the owner's pick, 2026-11-09: "use motes for everything you can"):
##  - its lens is its card's look: one quad a gate in a batch drawn by the portal card's shader
##    (`CarrierCard.look_shader`, `content/spells/carriers/portal/portal.gdshader`: a dark lens, its stars
##    drifting through it), or the plain one (`core/projectiles/shot_portal.gdshader`), the quad
##    sized by how open it is (`shot_portal.gdshaderinc` says what a quad carries);
##  - its lips are two streams of real `ward` motes, up one side and down the other, two deep: the
##    first lip in its first infusion, the second in its second (the first's with one);
##  - loose motes spiral into a mouth and are thrown out of an exit, each infusion in turn;
##  - a faint dotted line of motes joins a mouth to each of its exits, so anybody can read where a
##    shot will come out (pillar 4).
## The motes are placed on the GPU (the owner, 2026-12-17: "Portal look on the GPU"): the look hands
## `portal_motes.gd` a row a stream (a lip, a gate's loose motes of one infusion, a stretch of a line:
## where the gate is, how open, its key, its colours) and `portal_motes.gdshader` places and draws
## each mote, as the motes draw one. A gate out of every view (`ViewBoxes`) is not drawn at all.
## It opens tall, then wide, and closes the other way (`opening`): the lens's quad and the lips are
## placed by the same numbers. With no infusion, everything is in its caster's colours (the core
## colour and the caster's ramp, as any of its spells' motes). Its opening and closing are its
## card's cues too (`portal_open`, `portal_close`). Drawn only: nothing here feeds back into the game.
##
## The loop of `step` runs in the native module where it is built (`MoteKernel.portal_rows`,
## native/src/portal_looks.cpp; the owner, 2026-12-17: "Anything that can be moved into native code
## and yield better performance should do so"): it writes the lenses' rows and the motes' rows
## (`portal_motes.gd`'s) of each portal, and hands back each portal that needs this script (its
## caster's colours not yet asked this frame, or more motes' rows than there is room for), drawn
## here by `_portal`, about one a caster and look a frame. The GDScript stays the reference and the
## fallback (`native`; tests/gameplay/feel/test_native_portal_looks.gd compares the two).

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const PortalMotesScript := preload("res://gameplay/feel/portal_motes.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const NativeScript := preload("res://core/native/native.gd")

## The lens of a portal whose card names no shader of its own.
const PLAIN_SHADER: Shader = preload("res://core/projectiles/shot_portal.gdshader")

## Seconds it takes to open tall, and to open wide after a beat; seconds before its end it starts to
## close (narrowing, then shrinking).
const OPEN_TALL: float = 0.3
const OPEN_WIDE_FROM: float = 0.2
const OPEN_WIDE: float = 0.3
const CLOSE: float = 0.65
const CLOSE_WIDE: float = 0.3
const CLOSE_TALL: float = 0.35
## A gate of radius RADIUS is a lens HALF_TALL pixels up and down and HALF_WIDE across (it scales).
const RADIUS: float = 12.0
const HALF_TALL: float = 12.0
const HALF_WIDE: float = 4.2
## Pixels round the lens inside its quad (GATE_PAD in shot_portal.gdshaderinc; test_portal_look
## compares them).
const GATE_PAD: float = 2.0
## The mote kind the lips, the loose motes and the line are made of (content/motes/ward.tres).
const KIND: StringName = &"ward"
## Each lip's motes: how many a stream, two streams deep, and how fast they run (lap a second).
const LIP_MOTES: int = 22
const LIP_ROWS: int = 2
const LIP_RUN: float = 0.45
## Loose motes round a gate, and how far out they start (a mouth) or end (an exit).
const LOOSE: int = 10
const LOOSE_REACH: float = 12.0
## Pixels between the line's motes.
const LINE_STEP: float = 6.0
## A placed mote's life (s), the ages it twinkles between (its shade by its age: white-hot or light
## while it twinkles), and a back row's or a loose mote's age (dimmer), and the line's (its base).
## The shader places the motes by these (`portal_motes.gdshader`; test_portal_look compares them).
const ROW_LIFE: float = 1.0
const TWINKLE_FROM: float = 0.06
const TWINKLE_SPAN: float = 0.4
const DIM_AGE: float = 0.35
const LINE_AGE: float = 0.6
## Pixels round a gate its motes and their glow may reach past its loose motes' reach: a gate this
## far out of every view is not drawn.
const SEEN_MARGIN: float = 12.0
## Portals draw where beams do: above the room, under the shots and the flashes; the motes on them.
const PORTAL_Z: int = 17
## The lens quads room is made for at first (it doubles).
const FIRST_ROOM: int = 8
const SIDES: Array[int] = [-1, 1]

## Gates drawn last frame, and the motes the shader placed for them (for tests).
var gates_drawn: int = 0
var motes_placed: int = 0
## Gates left out last frame, out of every view (for tests).
var gates_unseen: int = 0

var _lens: MultiMeshInstance2D = null
var _rows: PackedFloat32Array = PackedFloat32Array()
var _room: int = 0
var _motes: PortalMotesScript = null
## Each (caster, look) pair's colours this frame, asked once a frame (`_pair_of`): the first `_pairs`
## of the lists (grown, never shrunk), the lens's colour and the motes' source.
var _pairs: int = 0
var _pair_caster: PackedInt32Array = PackedInt32Array()
var _pair_look: PackedInt32Array = PackedInt32Array()
var _pair_colour: PackedColorArray = PackedColorArray()
var _pair_source: PackedInt32Array = PackedInt32Array()
## Whether the loop runs in the native module when it is loaded (`set_native`); the kernel (a
## `MoteKernel`), or null for the GDScript.
var native: bool = true
var _kernel: Object = null
## The portals the kernel handed back to `_portal` last frame (tests).
var handed: int = 0


func _init() -> void:
	z_index = PORTAL_Z
	_lens = MultiMeshInstance2D.new()
	_lens.name = "Lenses"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	_lens.multimesh = multimesh
	var material := ShaderMaterial.new()
	material.shader = PLAIN_SHADER
	_lens.material = material
	_lens.top_level = true
	_lens.z_index = PORTAL_Z
	_lens.visible = false
	add_child(_lens)
	_fit(FIRST_ROOM)
	_motes = PortalMotesScript.new(PORTAL_Z, FIRST_ROOM * 4)
	add_child(_motes)


func _ready() -> void:
	set_native(native)


## Runs the loop in the native kernel when `on` and the module is loaded, else in GDScript. The
## kernel is handed the numbers it needs and checks the members it reads.
func set_native(on: bool) -> void:
	native = on
	_kernel = null
	var kernel: Object = NativeScript.mote_kernel() if on else null
	if kernel == null:
		return
	var wrong: PackedStringArray = kernel.call(&"check_portal_fields", self, _motes, PortalView.new(), ViewBoxesScript.new())
	if not kernel.call(&"configure_portals", native_numbers()):
		wrong.append("its numbers")
	if not wrong.is_empty():
		push_error("PortalLook: the native MoteKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
		return
	_kernel = kernel


## The numbers the native loop is handed (`MoteKernel.configure_portals`).
static func native_numbers() -> Dictionary:
	return {
		"STRIDE": ProjectilesScript.DRAW_STRIDE, "OPEN_TALL": OPEN_TALL, "OPEN_WIDE_FROM": OPEN_WIDE_FROM,
		"OPEN_WIDE": OPEN_WIDE, "CLOSE": CLOSE, "CLOSE_WIDE": CLOSE_WIDE, "CLOSE_TALL": CLOSE_TALL,
		"RADIUS": RADIUS, "HALF_TALL": HALF_TALL, "HALF_WIDE": HALF_WIDE, "GATE_PAD": GATE_PAD,
		"LOOSE": LOOSE, "LOOSE_REACH": LOOSE_REACH, "LINE_STEP": LINE_STEP, "SEEN_MARGIN": SEEN_MARGIN,
		"MOTE_STRIDE": PortalMotesScript.STRIDE, "QUADS": PortalMotesScript.QUADS,
		"LOOSE_MOTES": PortalMotesScript.LOOSE_MOTES, "ROW_LIP": PortalMotesScript.LIP,
		"ROW_LOOSE": PortalMotesScript.LOOSE, "ROW_LINE": PortalMotesScript.LINE,
		"ROW_MOUTH": PortalMotesScript.MOUTH, "ROW_RIGHT": PortalMotesScript.RIGHT,
		"ROW_FLIP": PortalMotesScript.FLIP, "KEY_SPAN": PortalMotesScript.KEY_SPAN,
		"SOURCE_CODE": MotesScript.SOURCE_CODE, "KIND_CODE": MotesScript.KIND_CODE,
	}


## Draws every lens by the shader of the card whose carrier opens portals, if it names one
## (`SpellRuntime.look_shaders(Carrier.LOOK_PORTAL)`), or by PLAIN_SHADER. Every lens is drawn in one
## batch, so by one shader: more than one card with a portal look of its own is warned of (the first
## is used). Once, when Feel knows Spells; no card id is named here.
func use_shaders(shaders: Array[Shader]) -> void:
	if shaders.size() > 1:
		push_warning("Feel: %d cards draw portals by shaders of their own, but every lens is drawn in one batch: only %s is used" % [shaders.size(), shaders[0].resource_path])
	var wanted: Shader = shaders[0] if not shaders.is_empty() else PLAIN_SHADER
	ShaderWarmupScript.want(wanted, ShaderWarmupScript.BATCH)
	var material := _lens.material as ShaderMaterial
	if material.shader != wanted:
		material.shader = wanted


## The shader every lens is drawn by now.
func lens_shader() -> Shader:
	return (_lens.material as ShaderMaterial).shader


## Feel's step: draw the open portals of `view` (filled this frame; null for none) at Feel's `clock`,
## their ramps from the actor `table`, their motes in `pool`'s look (null: particles off, no motes),
## only the gates in one of the views `seen` (null or empty: every gate).
func step(view: PortalView, table: ActorsScript, pool: MotesScript, clock: float, seen: ViewBoxesScript = null) -> void:
	gates_drawn = 0
	gates_unseen = 0
	handed = 0
	_pairs = 0
	(_lens.material as ShaderMaterial).set_shader_parameter(&"sim_time", clock)
	var placing: bool = _motes.begin(pool, clock)
	var kind: int = pool.kind_index(KIND) if placing else -1
	var boxes: ViewBoxesScript = seen if seen != null and not seen.is_empty() else null
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var actors: ActorsView = table.view if table != null else null
	if view != null:
		_fit(view.gates)
		var p: int = 0
		while p < view.portals:
			if _kernel != null:
				p = int(_kernel.call(&"portal_rows", self, _motes, view, boxes, kind, p))
				if p >= view.portals:
					break
				handed += 1
			_portal(view, p, actors, kind, boxes)
			p += 1
	_motes.finish()
	motes_placed = _motes.motes
	_lens.multimesh.visible_instance_count = gates_drawn
	if gates_drawn > 0:
		_lens.multimesh.buffer = _rows
	_lens.visible = gates_drawn > 0


## How open a gate is `age` seconds after it opened with `left` seconds to go: (tall, wide), each 0
## to 1. It opens tall, then wide (a little past, settling back), and closes narrowing, then shrinking.
static func opening(age: float, left: float) -> Vector2:
	var tall: float = 1.0 - pow(1.0 - clampf(age / OPEN_TALL, 0.0, 1.0), 2.0)
	var k: float = clampf((age - OPEN_WIDE_FROM) / OPEN_WIDE, 0.0, 1.0) - 1.0
	var wide: float = 1.0 + 2.70158 * k * k * k + 1.70158 * k * k
	if left < CLOSE:
		var narrow: float = clampf((CLOSE - left) / CLOSE_WIDE, 0.0, 1.0)
		wide = minf(wide, 1.0 - narrow * narrow)
		tall = minf(tall, 1.0 - clampf((CLOSE - CLOSE_WIDE - left) / CLOSE_TALL, 0.0, 1.0))
	return Vector2(maxf(tall, 0.0), maxf(wide, 0.0))


## Half the lens's width `n` (-1 to 1) of the way up it, for a lens `wide` across.
static func lens_width(n: float, wide: float) -> float:
	return wide * sqrt(maxf(0.0, 1.0 - n * n))


## Portal `p` of `view`: its gates' lenses, lips, loose motes and lines, those in a box of `boxes`
## (null: all).
func _portal(view: PortalView, p: int, table: ActorsView, kind: int, boxes: ViewBoxesScript) -> void:
	var count: int = view.gate_count[p]
	if count == 0:
		return
	var first: int = view.first_gate[p]
	var pair: int = _pair_of(view.caster[p], view.look[p], table)
	var colour: Color = _pair_colour[pair]
	var source: int = _pair_source[pair]
	var infusions: PackedColorArray = view.infusions[p]
	var open: Vector2 = opening(view.since[p], view.left[p])
	var key: int = int(view.key[p] % 4096)
	var mouth: Vector2 = Vector2.INF
	for g in range(first, first + count):
		if view.mouth[g] == 1:
			mouth = view.centre[g]
	for n in count:
		var g: int = first + n
		var is_mouth: bool = view.mouth[g] == 1
		var size: float = view.radius[g] / RADIUS
		var tall: float = HALF_TALL * size * open.x
		var wide: float = HALF_WIDE * size * open.y
		if tall < 0.5:
			continue
		var reach: float = maxf(tall, LOOSE_REACH * size + 2.0) + SEEN_MARGIN
		var gate_seen: bool = boxes == null or boxes.intersects(Rect2(view.centre[g] - Vector2(reach, reach), Vector2(reach, reach) * 2.0))
		var line_seen: bool = not is_mouth and mouth.is_finite() and (boxes == null or boxes.intersects(Rect2(mouth, Vector2.ZERO).expand(view.centre[g]).grow(SEEN_MARGIN)))
		if not gate_seen and not line_seen:
			gates_unseen += 1
			continue
		var across: Vector2 = view.face[g].normalized() if view.face[g].length_squared() > 0.0001 else Vector2.RIGHT
		var up := Vector2(-across.y, across.x)
		if up.y > 0.0:
			up = -up
		if gate_seen:
			var seed: float = fposmod(float(key * 13 + n * 7) * 0.618, 1.0)
			_write_lens(view.centre[g], across, up, tall, wide, colour, view.core[p], is_mouth, seed)
		if kind < 0:
			continue
		if line_seen:
			_line(mouth, view.centre[g], kind, source, _core_of(infusions, 0, view.core[p]), open.y)
		if not gate_seen:
			continue
		var gate_key: float = PortalMotesScript.gate_key(key, n)
		for side: int in SIDES:
			var lip: Color = _core_of(infusions, 0 if side < 0 else 1, view.core[p])
			_motes.lips(view.centre[g], across, up, tall, wide, side > 0, is_mouth, kind, source, lip, gate_key)
		if open.y > 0.5:
			# Each infusion's loose motes a row (every that-many-th of them; the spell's colour with none).
			var turns: int = mini(maxi(infusions.size(), 1), LOOSE)
			for slot in turns:
				_motes.loose(view.centre[g], across, up, size, is_mouth, slot, turns, kind, source, _core_of(infusions, slot, view.core[p]), gate_key)


## The pair of `caster` and `look` in this frame's pairs (`_pairs`), its colours asked of `table`'s
## ramp of the caster (null: ramp 0) the first time this frame.
func _pair_of(caster: int, look: int, table: ActorsView) -> int:
	for i in _pairs:
		if _pair_caster[i] == caster and _pair_look[i] == look:
			return i
	if _pairs >= _pair_caster.size():
		var room: int = maxi(8, _pairs * 2)
		_pair_caster.resize(room)
		_pair_look.resize(room)
		_pair_colour.resize(room)
		_pair_source.resize(room)
	var ramp: int = _ramp_of(caster, table)
	_pair_caster[_pairs] = caster
	_pair_look[_pairs] = look
	_pair_colour[_pairs] = ProjectilesScript.look_color(ramp, 1, look)
	_pair_source[_pairs] = MotesScript.spell_source(ramp, look)
	_pairs += 1
	return _pairs - 1


## The ramp of `caster` in `table` (null: ramp 0).
func _ramp_of(caster: int, table: ActorsView) -> int:
	return table.ramp_of(caster) if table != null else 0


## Gate quad: one row of the lens batch (`shot_portal.gdshaderinc` says what it carries).
func _write_lens(centre: Vector2, across: Vector2, up: Vector2, tall: float, wide: float, colour: Color, core: Color, is_mouth: bool, seed: float) -> void:
	var i: int = gates_drawn * ProjectilesScript.DRAW_STRIDE
	var x_axis: Vector2 = across * (2.0 * (wide + GATE_PAD))
	var y_axis: Vector2 = up * (2.0 * (tall + GATE_PAD))
	_rows[i] = x_axis.x
	_rows[i + 1] = y_axis.x
	_rows[i + 2] = 0.0
	_rows[i + 3] = centre.x
	_rows[i + 4] = x_axis.y
	_rows[i + 5] = y_axis.y
	_rows[i + 6] = 0.0
	_rows[i + 7] = centre.y
	_rows[i + 8] = colour.r
	_rows[i + 9] = colour.g
	_rows[i + 10] = colour.b
	_rows[i + 11] = colour.a
	_rows[i + 12] = core.r
	_rows[i + 13] = core.g
	_rows[i + 14] = core.b
	_rows[i + 15] = (0.5 if is_mouth else 0.0) + seed * 0.49
	gates_drawn += 1


## The core colour of the `slot`th infusion in turn (`infusions` in slot order, rgb its tint), or
## `core` (the spell's) for none: a mote's core picks its ramp, as a shot's does.
static func _core_of(infusions: PackedColorArray, slot: int, core: Color) -> Color:
	if infusions.is_empty():
		return core
	var tint: Color = infusions[posmod(slot, infusions.size())]
	return Color(tint.r, tint.g, tint.b)


## A dotted line of motes from `a` to `b`, its ends left clear of the gates, as it opens (`wide`).
func _line(a: Vector2, b: Vector2, kind: int, source: int, core: Color, wide: float) -> void:
	var length: float = a.distance_to(b)
	if length < 8.0 or wide < 0.5:
		return
	var dots: int = int(length / LINE_STEP)
	_motes.line(a, (b - a) / length * LINE_STEP, 2, dots - 1, kind, source, core)


## Room for `wanted` lenses: doubles, never shrinks.
func _fit(wanted: int) -> void:
	if wanted <= _room:
		return
	_room = maxi(wanted, _room * 2)
	_rows.resize(_room * ProjectilesScript.DRAW_STRIDE)
	_lens.multimesh.instance_count = _room
