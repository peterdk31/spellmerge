extends Node2D
## The thunderbolts (the Thunderbolt card, content/spells/carriers/thunderbolt/; the owner,
## 2026-12-20: "VFX is critical to get right (including infusion colors)!";
## docs/milestones/thunderbolt.md, "The look"), drawn by Feel from one typed read of them a frame
## (`SpellsView.bolts`, a `ThunderboltView`): nothing here is simulated, and the game plays the same
## without it.
##
## Each bolt is:
## - **its channel**, a jagged line from above the top of the picture (`SKY`) down to where it
##   struck, with 2 to 4 forks that branch off and die out short. Its shape comes from the bolt's id
##   and its flicker (`_hash`), never from dice, so a replay draws the same bolt. It grows down from
##   the sky over `GROW` seconds (docs/STYLE.md, "Smooth": no one-frame pop; the hit is at once in the
##   simulation), is whole and full bright until `FULL_END`, then flickers anew twice (`FLICK_A`,
##   `FLICK_B`: a new shape cross-faded in over `XFADE`) as it fades. A crisp near-white core over a
##   glow of two widths, by whole pixels (not added light, so a dark infusion's glow, Oil's, still
##   reads round its core): the glow in its infusion's tint, or its caster's (a seat's hat colour,
##   the enemies' Blight, as a beam's) with none. Two or three infusions braid it: one strand an element,
##   each in its tint, twisting round one another and meeting where it struck. Bolts of one cast
##   stacked on one spot (+2, +3, Mirror) are one bolt with more strands, a thicker core and a wider
##   glow (`STACK_MOST` at the most, so it never whites out the picture). Everything of it is drawn
##   as many times as wide as its spell grew (`ThunderboltView.grown`), as its circle is.
## - **its ground**: a shockwave ring that runs out to the edge of what it struck (`ring_radius`:
##   its hit circle, at any size), a glow on the floor under it, and each infusion's flourish where it
##   struck (`_flourish`): Fire's embers and hot scorch, Frost's ice shards and frosted ring, Lightning's
##   arcs crawling on the floor, Void's dark core with a bright violet rim drawn in, Oil's dark splash
##   ring with a light rim, Water's spray, Storm's gust ring, Mend's soft green bloom.
## - **its bloom**, in added light where it strikes (the owner, 2026-12-20: "crisp + additive bloom
##   at the impact"): the impact's flash and the light it throws on the ground (`_draw_flash`,
##   `_draw_ground_light`); the channel itself stays crisp.
## Its flash, light, shake, sparks, dust, scorch mark and crack are its card's `end_cue`
## (`thunderbolt_strike`), played where it struck (`carrier_ended`); the flash follows the flash
## settings as every cue's does.
##
## Its channel is drawn above everything (`AIR_Z`), its ground on the floor (`FLOOR_Z`). Nothing is
## allocated once its lists are as long as the most bolts seen.
##
## Each of its layers is one triangle list a frame, drawn in one call (`_tris`: the glow, the core,
## the light on the ground, the impact's flash and the shockwave rings; the owner, 2026-12-20: "How
## does it perform with many thunderbolts at the same time? Like 100, 200, 500?"): a segment is a
## quad as wide as its line, a disc a fan of CIRCLE sides with a soft rim (FEATHER), so 500 bolts are
## five draw calls, not one a circle and a script call a line. Only an infusion's flourish draws
## itself.
##
## The rows of `step` (each bolt's segments: where, how wide, in what colours) are made in the native
## module where it is built (`MoteKernel.strike_rows`, native/src/strike_looks.cpp; the owner,
## 2026-12-17: native by default): it hands back each bolt that needs this script (its caster's ramp
## not yet asked this frame), made here by `_one`, about one a caster a frame. The GDScript stays the
## reference and the fallback (`native`; tests/gameplay/feel/test_native_strike_looks.gd compares the
## two to the bit). Every number of a row is worked in doubles and stored as the engine's floats
## only at the end, the same in both.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const NativeScript := preload("res://core/native/native.gd")

const FlownPointsScript := preload("res://gameplay/feel/flown_points.gd")

const VIEW_ONLY: bool = true

## Where its ground is drawn (on the floor, under every body) and its channel (over everything: it
## comes from the sky).
const FLOOR_Z: int = ProjectilesScript.FLOOR_DRAW_Z
const AIR_Z: int = ProjectilesScript.DRAW_Z + 2

## How far above where it struck its channel starts (world pixels: past the top of the picture).
const SKY: float = 400.0
## Its channel's segments from the sky to the ground, and how far each bend may stray sideways
## (pixels at size 1), the top's TOP_STRAY times as far.
const STEPS: int = 24
const JAG: float = 6.0
const TOP_STRAY: float = 3.0
## How much of a bend's stray the next one keeps (a smooth zigzag, not noise).
const KEEP: float = 0.35
## Seconds it grows down from the sky to the ground; it is full bright until FULL_END; it flickers
## anew at FLICK_A and FLICK_B, the new shape cross-fading in over XFADE.
const GROW: float = 0.04
const FULL_END: float = 0.1
const FLICK_A: float = 0.13
const FLICK_B: float = 0.2
const XFADE: float = 0.03
## How bright a flicker brings it back (of full), and over how long either side.
const FLICK_BRIGHT: float = 0.6
const FLICK_SPAN: float = 0.035
## Its core's and its glow's widths, pixels at size 1, its glow's strength, and how much of its glow
## colour its near-white core takes.
const CORE: float = 1.5
const GLOW: float = 6.0
const GLOW_ALPHA: float = 0.55
const CORE_TINT: float = 0.2
## The most bolts a stack draws as more (thicker, wider, more strands), and how much each adds to
## its core's and its glow's widths.
const STACK_MOST: int = 4
const STACK_CORE: float = 0.3
const STACK_GLOW: float = 0.2
## An infusion's braid: how far its strands swing out (pixels at size 1), how many turns they make
## from the sky to the ground, how near the ground they come together (`MEET`: within 1 / MEET of
## the channel's length), how thin each strand's core and glow are of a lone channel's, and how much
## of its strand's colour each core takes.
const BRAID: float = 7.0
const TURNS: float = 7.0
const MEET: float = 6.0
const BRAID_CORE: float = 0.75
const BRAID_GLOW: float = 0.7
const BRAID_TINT: float = 0.45
## A stacked bolt's extra strand: how bright, how thin, how far it strays of the channel's JAG.
const EXTRA_ALPHA: float = 0.7
const EXTRA_CORE: float = 0.6
const EXTRA_JAG: float = 0.8
## Its forks: 2 to 2 + FORKS_MORE of them off its lower half, each FORK_STEPS segments, about FORK
## pixels long at size 1.
const FORKS_LEAST: int = 2
const FORKS_MORE: int = 3
const FORK_STEPS: int = 4
const FORK: float = 40.0
## The bend the first fork may leave from (the channel's lower half), and over how many bends after it.
const FORK_FROM: int = 12
const FORK_SPAN: int = 9
const FORK_CORE: float = 0.6
## The most segments one bolt makes: two shapes (a cross-fade), each its strands' channels and forks.
const SEG_MOST: int = 2 * ((ThunderboltView.STRANDS + STACK_MOST - 1) * STEPS + (FORKS_LEAST + FORKS_MORE - 1) * FORK_STEPS)

## Its ground: the shockwave ring runs out to its whole circle over RING_TIME, RING_LINE pixels wide
## at size 1; the glow on the floor is GROUND_GLOW of its circle and as strong as GROUND_ALPHA.
const RING_TIME: float = 0.16
const RING_LINE: float = 1.5
const GROUND_GLOW: float = 0.7
const GROUND_ALPHA: float = 0.35
## Its bloom where it strikes, in added light (the owner, 2026-12-20: "crisp + additive bloom at the
## impact"): the light it throws on the ground (GROUND_GLOW of its circle, in BLOOM_RINGS soft rings)
## and the impact's flash (FLASH of its circle, gone over FLASH_TIME), each in its glow colour taken
## BLOOM_WHITE towards white, so a dark infusion's (Oil's) still throws a warm light.
const BLOOM_RINGS: int = 4
const BLOOM_WHITE: float = 0.35
const FLASH: float = 0.4
const FLASH_TIME: float = 0.14
const FLASH_ALPHA: float = 0.8
## The ramps' slot for a caster past the actors' table (`_ramp_for`).
const SPARE: int = ProjectilesScript.ACTORS
## Its discs' and rings' sides, and the soft rim round each (world pixels): what an antialiased edge
## would be.
const CIRCLE: int = 32
const FEATHER: float = 0.75
## The light on the ground and the impact's flash fall off from their middle to their edge, as the
## soft rings they stand for summed (GROUND_GLOW of its circle in BLOOM_RINGS rings of a ring's
## strength; the flash's whole disc and its half one): how strong each is at its middle, halfway out
## and at its edge, in a ring's strength (the light) or the flash's (FLASH_ALPHA times it).
const LIGHT_MID: float = 4.0
const LIGHT_HALF: float = 2.5
const LIGHT_EDGE: float = 0.75
const FLASH_MID: float = 1.5
const FLASH_HALF: float = 1.0
const FLASH_EDGE: float = 0.3
## The shockwave's two rings: the outer in its glow colour, as strong as RING_ALPHA of its fade; the
## inner, RING_INNER of its radius, white, half as wide and RING_INNER_ALPHA of its fade squared.
const RING_ALPHA: float = 0.9
const RING_INNER: float = 0.8
const RING_INNER_ALPHA: float = 0.5
## The vertices and indices a quad (a segment), a disc and a ring take in a list.
const QUAD_POINTS: int = 4
const QUAD_INDICES: int = 6
const DISC_POINTS: int = 1 + 3 * CIRCLE
const DISC_INDICES: int = 3 * CIRCLE + 2 * 6 * CIRCLE
const RING_POINTS: int = 4 * CIRCLE
const RING_INDICES: int = 3 * 6 * CIRCLE
## How much wider a segment's outer glow is than its glow, and how strong of it.
const GLOW_OUTER: float = 1.8
const GLOW_OUTER_ALPHA: float = 0.45

## The bolts drawn this frame (the view read in `step`; the empty one for none).
var _none: ThunderboltView = ThunderboltView.new()
var _view: ThunderboltView = _none
## The nodes that draw its channel: the glow and the core over it.
var _glow: Node2D = null
var _core: Node2D = null
## The nodes that draw its bloom in added light: the light on the ground (under the bodies) and the
## impact's flash (over them, under the channel).
var _ground_light: Node2D = null
var _flash: Node2D = null
## This frame's segments (`_segs` of them): each one's ends, its glow's and its core's colour and
## width.
var _segs: int = 0
var _seg_a: PackedVector2Array = PackedVector2Array()
var _seg_b: PackedVector2Array = PackedVector2Array()
var _seg_glow: PackedColorArray = PackedColorArray()
var _seg_core: PackedColorArray = PackedColorArray()
var _seg_wide: PackedFloat32Array = PackedFloat32Array()
var _seg_thin: PackedFloat32Array = PackedFloat32Array()
## Each bolt's glow colour and brightness this frame (its ground's).
var _colour: PackedColorArray = PackedColorArray()
var _bright: PackedFloat32Array = PackedFloat32Array()
## Each caster's ramp this frame and its colour, asked once a frame (`_ramp_frame` the frame it was
## asked in, `_frame` this one); the last slot (SPARE) is for a caster past the table, the one in
## `_spare_caster`.
var _frame: int = 0
var _ramp: PackedInt32Array = PackedInt32Array()
var _ramp_frame: PackedInt32Array = PackedInt32Array()
var _ramp_colour: PackedColorArray = PackedColorArray()
var _spare_caster: int = -1
## This frame's triangle lists (`_tris`), one a layer, each exactly as long as it is drawn: points,
## their colours and the triangles' indices. The glow (each segment's outer glow, then its glow), the
## core, the light on the ground, the impact's flash and the floor's rings.
var _glow_at: PackedVector2Array = PackedVector2Array()
var _glow_col: PackedColorArray = PackedColorArray()
var _glow_idx: PackedInt32Array = PackedInt32Array()
var _core_at: PackedVector2Array = PackedVector2Array()
var _core_col: PackedColorArray = PackedColorArray()
var _core_idx: PackedInt32Array = PackedInt32Array()
var _light_at: PackedVector2Array = PackedVector2Array()
var _light_col: PackedColorArray = PackedColorArray()
var _light_idx: PackedInt32Array = PackedInt32Array()
var _flash_at: PackedVector2Array = PackedVector2Array()
var _flash_col: PackedColorArray = PackedColorArray()
var _flash_idx: PackedInt32Array = PackedInt32Array()
var _ring_at: PackedVector2Array = PackedVector2Array()
var _ring_col: PackedColorArray = PackedColorArray()
var _ring_idx: PackedInt32Array = PackedInt32Array()
## How many of each list's quads, discs or rings have their indices written: a list's indices are
## the same every frame for as many (a resize keeps those it keeps), so only the new ones are.
var _glow_made: int = 0
var _core_made: int = 0
var _light_made: int = 0
var _flash_made: int = 0
var _ring_made: int = 0
## Where each bolt struck, so a tall prop it struck behind hides its channel, from the sky down.
var _flown: FlownPointsScript = FlownPointsScript.new(Vector2(1.0, 0.0))
## A circle's sides' directions (CIRCLE of them, made once): x then y of each.
var _round: PackedFloat64Array = _make_round()
## Whether the rows are made in the native module when it is loaded (`set_native`); the kernel (a
## `MoteKernel`), or null for the GDScript.
var native: bool = true
var _kernel: Object = null
## The bolts the kernel handed back to `_one` this frame (tests).
var handed: int = 0


func _init() -> void:
	name = "ThunderboltLooks"
	z_index = FLOOR_Z
	# Its flourishes' discs are a texture drawn at any size: smooth, not the picture's nearest pixels.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow = Node2D.new()
	_glow.name = "Glow"
	_glow.z_index = AIR_Z
	_glow.z_as_relative = false
	_glow.draw.connect(_draw_glow)
	_glow.material = _flown.plain
	add_child(_glow)
	_core = Node2D.new()
	_core.name = "Core"
	_core.z_index = AIR_Z + 1
	_core.z_as_relative = false
	_core.draw.connect(_draw_core)
	_core.material = _flown.plain
	add_child(_core)
	_ground_light = _added(&"GroundLight", FLOOR_Z + 1, _draw_ground_light)
	_flash = _added(&"Flash", AIR_Z - 1, _draw_flash)
	_flash.material = _flown.added
	_ramp.resize(SPARE + 1)
	_ramp_frame.resize(SPARE + 1)
	_ramp_frame.fill(-1)
	_ramp_colour.resize(SPARE + 1)


func _ready() -> void:
	set_native(native)


## Makes the rows in the native kernel when `on` and the module is loaded, else in GDScript. The
## kernel is handed the numbers it needs and checks the members it reads.
func set_native(on: bool) -> void:
	native = on
	_kernel = null
	var kernel: Object = NativeScript.mote_kernel() if on else null
	if kernel == null or not kernel.has_method(&"strike_rows"):
		return
	var wrong: PackedStringArray = kernel.call(&"check_strike_fields", self, _none)
	if not kernel.has_method(&"strike_tris"):
		wrong.append("strike_tris")
	if not kernel.call(&"configure_strikes", native_numbers()):
		wrong.append("its numbers")
	if not wrong.is_empty():
		push_error("ThunderboltLooks: the native MoteKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
		return
	_kernel = kernel


## The numbers the native rows are handed (`MoteKernel.configure_strikes`).
static func native_numbers() -> Dictionary:
	return {
		"SKY": SKY, "STEPS": STEPS, "JAG": JAG, "TOP_STRAY": TOP_STRAY, "KEEP": KEEP,
		"GROW": GROW, "FULL_END": FULL_END, "FLICK_A": FLICK_A, "FLICK_B": FLICK_B, "XFADE": XFADE,
		"FLICK_BRIGHT": FLICK_BRIGHT, "FLICK_SPAN": FLICK_SPAN,
		"CORE": CORE, "GLOW": GLOW, "GLOW_ALPHA": GLOW_ALPHA, "CORE_TINT": CORE_TINT,
		"STACK_MOST": STACK_MOST, "STACK_CORE": STACK_CORE, "STACK_GLOW": STACK_GLOW,
		"BRAID": BRAID, "TURNS": TURNS, "MEET": MEET, "BRAID_CORE": BRAID_CORE, "BRAID_GLOW": BRAID_GLOW, "BRAID_TINT": BRAID_TINT,
		"EXTRA_ALPHA": EXTRA_ALPHA, "EXTRA_CORE": EXTRA_CORE, "EXTRA_JAG": EXTRA_JAG,
		"FORKS_LEAST": FORKS_LEAST, "FORKS_MORE": FORKS_MORE, "FORK_STEPS": FORK_STEPS, "FORK": FORK,
		"FORK_CORE": FORK_CORE, "FORK_FROM": FORK_FROM, "FORK_SPAN": FORK_SPAN, "SEG_MOST": SEG_MOST, "STRANDS": ThunderboltView.STRANDS,
		"WHITE_R": Palette.WHITE_HOT.r, "WHITE_G": Palette.WHITE_HOT.g, "WHITE_B": Palette.WHITE_HOT.b,
		"CIRCLE": CIRCLE, "FEATHER": FEATHER, "RING_TIME": RING_TIME, "RING_LINE": RING_LINE,
		"RING_ALPHA": RING_ALPHA, "RING_INNER": RING_INNER, "RING_INNER_ALPHA": RING_INNER_ALPHA,
		"GROUND_GLOW": GROUND_GLOW, "GROUND_ALPHA": GROUND_ALPHA, "BLOOM_RINGS": BLOOM_RINGS, "BLOOM_WHITE": BLOOM_WHITE,
		"LIGHT_MID": LIGHT_MID, "LIGHT_HALF": LIGHT_HALF, "LIGHT_EDGE": LIGHT_EDGE,
		"FLASH": FLASH, "FLASH_TIME": FLASH_TIME, "FLASH_ALPHA": FLASH_ALPHA,
		"FLASH_MID": FLASH_MID, "FLASH_HALF": FLASH_HALF, "FLASH_EDGE": FLASH_EDGE,
		"GLOW_OUTER": GLOW_OUTER, "GLOW_OUTER_ALPHA": GLOW_OUTER_ALPHA,
	}


## Whether the last step drew a bolt: the first step without one draws it away.
var _drew: bool = false


## Draws the bolts of `view` this frame, in the ramp `ramp_of` gives a bolt's caster.
func step(view: ThunderboltView, ramp_of: Callable) -> void:
	_view = view if view != null else _none
	_frame += 1
	_segs = 0
	handed = 0
	# With no bolt now nor the frame before, what is drawn is already nothing.
	if _view.bolts == 0 and not _drew:
		return
	_drew = _view.bolts > 0
	_hold(_view.bolts)
	var r: int = 0
	while r < _view.bolts:
		if _kernel != null:
			r = int(_kernel.call(&"strike_rows", self, _view, r))
			if r >= _view.bolts:
				break
			handed += 1
		_one(r, ramp_of)
		r += 1
	_size_tris()
	if _kernel == null or not _kernel.call(&"strike_tris", self, _view):
		_tris()
	if _view.bolts > 0:
		_flown.clear()
		for bolt in mini(_view.bolts, FlownPointsScript.MOST):
			_flown.add(_view.at[bolt], _view.at[bolt].y)
		_flown.hand()
	queue_redraw()
	_glow.queue_redraw()
	_ground_light.queue_redraw()
	_flash.queue_redraw()
	_core.queue_redraw()


## Room for `bolts` bolts in this frame's lists.
func _hold(bolts: int) -> void:
	if _colour.size() < bolts:
		_colour.resize(bolts)
		_bright.resize(bolts)
	var segs: int = bolts * SEG_MOST
	if _seg_a.size() < segs:
		_seg_a.resize(segs)
		_seg_b.resize(segs)
		_seg_glow.resize(segs)
		_seg_core.resize(segs)
		_seg_wide.resize(segs)
		_seg_thin.resize(segs)


## Bolt `r` of the view: its glow colour (its first infusion's, else its caster's ramp's), its
## brightness and its segments.
func _one(r: int, ramp_of: Callable) -> void:
	var ramp: int = _ramp_for(_view.caster[r], ramp_of)
	_colour[r] = _view.strand_colour[r * ThunderboltView.STRANDS] if _view.strands[r] > 0 else ProjectilesScript.ramp_color(ramp)
	_bolt(r)


## The ramp of `caster` this frame: asked of `ramp_of` once a frame for each caster (a caster past
## the table in the SPARE slot, again whenever another such caster comes between).
func _ramp_for(caster: int, ramp_of: Callable) -> int:
	var slot: int = caster
	if caster < 0 or caster >= SPARE:
		slot = SPARE
		if _spare_caster != caster:
			_spare_caster = caster
			_ramp_frame[SPARE] = -1
	if _ramp_frame[slot] != _frame:
		_ramp_frame[slot] = _frame
		_ramp[slot] = int(ramp_of.call(caster))
		_ramp_colour[slot] = ProjectilesScript.ramp_color(_ramp[slot])
	return _ramp[slot]


## A number from 0 to 2^32 - 1 for `a` and `b`, the same every time and on every machine (a bolt's
## shape: no dice).
static func _hash(a: int, b: int) -> int:
	var h: int = ((a & 0x7FFFFFFF) * 0x9E3779B1 + (b & 0xFFFF) * 0x85EBCA77) & 0xFFFFFFFF
	h = ((h ^ (h >> 15)) * 0x2C1B3C6D) & 0xFFFFFFFF
	h = ((h ^ (h >> 12)) * 0x297A2D39) & 0xFFFFFFFF
	return h ^ (h >> 15)


## `_hash` as a share, 0 to under 1.
static func _unit(a: int, b: int) -> float:
	return float(_hash(a, b)) / 4294967296.0


## How bright a bolt `age` seconds old of `life` is (0 to 1): full until FULL_END, then fading, each
## flicker bringing it back a little.
static func brightness(age: float, life: float) -> float:
	if age < FULL_END:
		return 1.0
	var span: float = maxf(life - FULL_END, 0.001)
	var t: float = clampf((age - FULL_END) / span, 0.0, 1.0)
	var fade: float = (1.0 - t) * (1.0 - t)
	var bump: float = maxf(1.0 - absf(age - FLICK_A) / FLICK_SPAN, 1.0 - absf(age - FLICK_B) / FLICK_SPAN)
	return clampf(fade + FLICK_BRIGHT * maxf(bump, 0.0) * (1.0 - t), 0.0, 1.0)


## How far down from the sky it has grown at `age` (0 to 1; eased out).
static func reach(age: float) -> float:
	var x: float = clampf(age / GROW, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)


## How far its shockwave ring has run out of its circle at `age` (0 to 1).
static func ring_share(age: float) -> float:
	var x: float = clampf(age / RING_TIME, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)


## The radius bolt `r`'s shockwave ring is drawn at now: its hit circle's times `ring_share`, so at
## its full it is the circle it struck, at any size (the lesson of #1468).
static func ring_radius(view: ThunderboltView, r: int) -> float:
	return view.radius[r] * ring_share(view.age[r])


## How many bolts of bolt `r`'s stack it is drawn as (1 to STACK_MOST).
static func stacked(view: ThunderboltView, r: int) -> int:
	return clampi(view.stack[r], 1, STACK_MOST)


## Bolt `r`'s segments into this frame's lists: its shape now, and, while a flicker cross-fades, the
## shape before it.
func _bolt(r: int) -> void:
	var age: float = _view.age[r]
	var bright: float = brightness(age, _view.life[r])
	_bright[r] = bright
	var shape: int = 0
	var w: float = 1.0
	if age >= FLICK_B:
		shape = 2
		w = clampf((age - FLICK_B) / XFADE, 0.0, 1.0)
	elif age >= FLICK_A:
		shape = 1
		w = clampf((age - FLICK_A) / XFADE, 0.0, 1.0)
	if w < 1.0:
		_shape(r, shape - 1, bright * (1.0 - w))
	_shape(r, shape, bright * w)


## Bolt `r`'s shape `shape` (its flicker) at `alpha`: each strand's channel and its forks.
func _shape(r: int, shape: int, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var v: ThunderboltView = _view
	var g: float = v.grown[r]
	var ax: float = v.at[r].x
	var ay: float = v.at[r].y
	var seed: int = (v.id[r] & 0xFFFFFFF) * 8 + shape
	var q: float = reach(v.age[r])
	var n: int = stacked(v, r)
	var strands: int = v.strands[r]
	var braids: int = maxi(strands, 1)
	var jag: float = JAG * g
	var core_w: float = CORE * g * (1.0 + STACK_CORE * float(n - 1))
	var glow_w: float = GLOW * g * (1.0 + STACK_GLOW * float(n - 1))
	var glow0: Color = _colour[r]
	var spin: float = TAU * _unit(seed, 99)
	# The channel's bends: x of each point, its sky to its ground.
	var off: float = (_unit(seed, 0) - 0.5) * 2.0 * jag * TOP_STRAY
	var xs: PackedFloat64Array = _xs
	xs[0] = off
	for i in range(1, STEPS):
		off = off * KEEP + (_unit(seed, i) - 0.5) * 2.0 * jag
		xs[i] = off
	xs[STEPS] = 0.0
	# Each braid strand (one for none or one infusion).
	for j in braids:
		var gr: float = glow0.r
		var gg: float = glow0.g
		var gb: float = glow0.b
		if strands > 0:
			var c: Color = v.strand_colour[r * ThunderboltView.STRANDS + j]
			gr = c.r
			gg = c.g
			gb = c.b
		var thin: float = core_w
		var wide: float = glow_w
		var tint: float = CORE_TINT
		if braids > 1:
			thin = core_w * BRAID_CORE
			wide = glow_w * BRAID_GLOW
			tint = BRAID_TINT
		var phase: float = spin + TAU * float(j) / float(braids)
		var px: float = 0.0
		var py: float = 0.0
		for i in STEPS + 1:
			var along: float = float(i) / float(STEPS)
			var swing: float = 0.0
			if braids > 1:
				swing = BRAID * g * sin(TAU * TURNS * along + phase) * minf((1.0 - along) * MEET, 1.0)
			var x: float = ax + xs[i] + swing
			var y: float = ay - SKY * (1.0 - along)
			if i > 0:
				_segment(px, py, x, y, (along - 1.0 / float(STEPS)), along, q, gr, gg, gb, alpha, wide, thin, tint)
			px = x
			py = y
	# A stack's extra strands, each its own jag round the channel.
	for e in n - 1:
		var side: float = 1.0 if e % 2 == 0 else -1.0
		var px: float = 0.0
		var py: float = 0.0
		for i in STEPS + 1:
			var along: float = float(i) / float(STEPS)
			var stray: float = 0.0
			if i < STEPS:
				stray = (_unit(seed, 600 + e * 32 + i) - 0.5) * 2.0 * jag * EXTRA_JAG + side * float(e + 1) * 1.5 * g * minf((1.0 - along) * MEET, 1.0)
			var x: float = ax + xs[i] + stray
			var y: float = ay - SKY * (1.0 - along)
			if i > 0:
				_segment(px, py, x, y, (along - 1.0 / float(STEPS)), along, q, glow0.r, glow0.g, glow0.b, alpha * EXTRA_ALPHA, glow_w, core_w * EXTRA_CORE, CORE_TINT)
			px = x
			py = y
	# Its forks: off the channel's middle bends, down and out, thinning to nothing.
	var forks: int = FORKS_LEAST + _hash(seed, 200) % FORKS_MORE
	for f in forks:
		var from: int = FORK_FROM + _hash(seed, 201 + f) % FORK_SPAN
		var side: float = 1.0 if _hash(seed, 210 + f) % 2 == 0 else -1.0
		var colour_at: int = (f % braids) if strands > 0 else 0
		var fr: float = glow0.r
		var fg: float = glow0.g
		var fb: float = glow0.b
		if strands > 0:
			var c: Color = v.strand_colour[r * ThunderboltView.STRANDS + colour_at]
			fr = c.r
			fg = c.g
			fb = c.b
		var length: float = FORK * g * (0.6 + 0.6 * _unit(seed, 220 + f))
		var px: float = ax + xs[from]
		var py: float = ay - SKY * (1.0 - float(from) / float(STEPS))
		for k in FORK_STEPS:
			var dx: float = side * length / float(FORK_STEPS) * (0.5 + 0.7 * _unit(seed, 400 + f * 8 + k))
			var dy: float = length / float(FORK_STEPS) * (0.6 + 0.6 * _unit(seed, 500 + f * 8 + k))
			var taper: float = 1.0 - float(k) / float(FORK_STEPS)
			var start: float = float(from + k) / float(STEPS)
			_segment(px, py, px + dx, py + dy, start, start + 1.0 / float(STEPS), q, fr, fg, fb, alpha * taper, glow_w * FORK_CORE * taper, core_w * FORK_CORE * taper, CORE_TINT)
			px += dx
			py += dy


## Scratch for a Frost shard's corners (made once).
var _shard: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _shard_colour: PackedColorArray = PackedColorArray([Color.WHITE])
var _no_uvs: PackedVector2Array = PackedVector2Array()
## A soft-rimmed disc (DOT_SIZE across, made once) a flourish's discs are drawn with, as textured
## rects: the engine batches those, where each circle would be a draw call of its own (500 infused
## bolts, thousands).
var _dot: ImageTexture = _make_dot()
const DOT_SIZE: int = 32


static func _make_dot() -> ImageTexture:
	var image: Image = Image.create_empty(DOT_SIZE, DOT_SIZE, false, Image.FORMAT_RGBA8)
	var middle: float = float(DOT_SIZE) * 0.5
	for y in DOT_SIZE:
		for x in DOT_SIZE:
			var d: float = Vector2(float(x) + 0.5 - middle, float(y) + 0.5 - middle).length()
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(middle - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


## A filled disc of the floor's flourishes round `at`, `radius` wide, in `colour` (one batched rect).
func _disc_at(at: Vector2, radius: float, colour: Color) -> void:
	draw_texture_rect(_dot, Rect2(at.x - radius, at.y - radius, radius * 2.0, radius * 2.0), false, colour)


## Scratch for a shape's bends (made once).
var _xs: PackedFloat64Array = _make_xs()


static func _make_xs() -> PackedFloat64Array:
	var xs := PackedFloat64Array()
	xs.resize(STEPS + 1)
	return xs


## One segment from (ax, ay) to (bx, by), its place down the channel `from` to `to` (0 the sky, 1 the
## ground), cut where the bolt has grown to (`q`): none past it, the one across it cut there. Its glow
## in (r, g, b), `wide`, its core near white taking `tint` of that colour, `thin`, at `alpha`.
func _segment(ax: float, ay: float, bx: float, by: float, from: float, to: float, q: float, r: float, g: float, b: float, alpha: float, wide: float, thin: float, tint: float) -> void:
	if from >= q or alpha <= 0.0:
		return
	if to > q:
		var cut: float = (q - from) / (to - from)
		bx = ax + (bx - ax) * cut
		by = ay + (by - ay) * cut
	var s: int = _segs
	_seg_a[s] = Vector2(ax, ay)
	_seg_b[s] = Vector2(bx, by)
	var a: float = minf(alpha, 1.0)
	_seg_glow[s] = Color(r, g, b, a * GLOW_ALPHA)
	var wr: float = Palette.WHITE_HOT.r
	var wg: float = Palette.WHITE_HOT.g
	var wb: float = Palette.WHITE_HOT.b
	_seg_core[s] = Color(wr + (r - wr) * tint, wg + (g - wg) * tint, wb + (b - wb) * tint, a)
	_seg_wide[s] = wide
	_seg_thin[s] = thin
	_segs = s + 1


## The channel's glow: each segment's outer glow and its glow, one list.
func _draw_glow() -> void:
	_submit(_glow, _glow_idx, _glow_at, _glow_col)


## The channel's core: each segment thin and crisp, near white.
func _draw_core() -> void:
	_submit(_core, _core_idx, _core_at, _core_col)


## The light each bolt throws on the ground, as bright as the bolt, coming in as it grows down.
func _draw_ground_light() -> void:
	_submit(_ground_light, _light_idx, _light_at, _light_col)


## The impact's flash: a burst of light where it struck, full as the bolt reaches the ground and gone
## over FLASH_TIME.
func _draw_flash() -> void:
	_submit(_flash, _flash_idx, _flash_at, _flash_col)


## One triangle list drawn on `node` (nothing for an empty one).
static func _submit(node: Node2D, indices: PackedInt32Array, points: PackedVector2Array, colours: PackedColorArray) -> void:
	if indices.is_empty() or points.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(node.get_canvas_item(), indices, points, colours)


## A child node at `z` drawing `drawer` in added light.
func _added(id: StringName, z: int, drawer: Callable) -> Node2D:
	var node := Node2D.new()
	node.name = id
	node.z_index = z
	node.z_as_relative = false
	var added := CanvasItemMaterial.new()
	added.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	node.material = added
	node.draw.connect(drawer)
	add_child(node)
	return node


## Bolt `r`'s bloom colour: its glow colour taken BLOOM_WHITE towards white (worked in doubles, as the
## native lists are).
func _bloom_colour(r: int) -> Color:
	var c: Color = _colour[r]
	return Color(c.r + (1.0 - c.r) * BLOOM_WHITE, c.g + (1.0 - c.g) * BLOOM_WHITE, c.b + (1.0 - c.b) * BLOOM_WHITE, c.a + (1.0 - c.a) * BLOOM_WHITE)


static func _make_round() -> PackedFloat64Array:
	var round := PackedFloat64Array()
	round.resize(CIRCLE * 2)
	for k in CIRCLE:
		var a: float = TAU * float(k) / float(CIRCLE)
		round[k * 2] = cos(a)
		round[k * 2 + 1] = sin(a)
	return round


## Each list as long as this frame draws: two quads a segment (the glow), one (the core), a disc a
## bolt (the light, the flash) and two rings a bolt (the floor). What `_tris` and the kernel fill.
func _size_tris() -> void:
	var segs: int = _segs
	var bolts: int = _view.bolts
	_glow_at.resize(segs * 2 * QUAD_POINTS)
	_glow_col.resize(segs * 2 * QUAD_POINTS)
	_glow_idx.resize(segs * 2 * QUAD_INDICES)
	_core_at.resize(segs * QUAD_POINTS)
	_core_col.resize(segs * QUAD_POINTS)
	_core_idx.resize(segs * QUAD_INDICES)
	_light_at.resize(bolts * DISC_POINTS)
	_light_col.resize(bolts * DISC_POINTS)
	_light_idx.resize(bolts * DISC_INDICES)
	_flash_at.resize(bolts * DISC_POINTS)
	_flash_col.resize(bolts * DISC_POINTS)
	_flash_idx.resize(bolts * DISC_INDICES)
	_ring_at.resize(bolts * 2 * RING_POINTS)
	_ring_col.resize(bolts * 2 * RING_POINTS)
	_ring_idx.resize(bolts * 2 * RING_INDICES)
	_glow_made = mini(_glow_made, segs * 2)
	_core_made = mini(_core_made, segs)
	_light_made = mini(_light_made, bolts)
	_flash_made = mini(_flash_made, bolts)
	_ring_made = mini(_ring_made, bolts * 2)


## This frame's triangle lists from its segments and bolts (`_size_tris` made them as long): the
## reference the native `MoteKernel.strike_tris` follows to the bit. Every number is worked in
## doubles and stored as the engine's floats at the end.
func _tris() -> void:
	for s in _segs:
		var c: Color = _seg_glow[s]
		_quad(_glow_at, _glow_col, _glow_idx, _glow_made, s * 2, _seg_a[s], _seg_b[s], _seg_wide[s] * GLOW_OUTER, Color(c.r, c.g, c.b, c.a * GLOW_OUTER_ALPHA))
		_quad(_glow_at, _glow_col, _glow_idx, _glow_made, s * 2 + 1, _seg_a[s], _seg_b[s], _seg_wide[s], c)
		_quad(_core_at, _core_col, _core_idx, _core_made, s, _seg_a[s], _seg_b[s], maxf(_seg_thin[s], 1.0), _seg_core[s])
	for r in _view.bolts:
		var at: Vector2 = _view.at[r]
		var age: float = _view.age[r]
		var bloom: Color = _bloom_colour(r)
		var grown_in: float = reach(age)
		# The light on the ground: a ring's strength, summed as its rings were, out to GROUND_GLOW of
		# its circle.
		var ring_strength: float = GROUND_ALPHA * _bright[r] * grown_in / float(BLOOM_RINGS)
		_disc(_light_at, _light_col, _light_idx, _light_made, r, at, _view.radius[r] * GROUND_GLOW, bloom, ring_strength * LIGHT_MID, ring_strength * LIGHT_HALF, ring_strength * LIGHT_EDGE)
		var flash: float = grown_in * clampf(1.0 - (age - GROW) / FLASH_TIME, 0.0, 1.0)
		var flash_strength: float = FLASH_ALPHA * flash
		_disc(_flash_at, _flash_col, _flash_idx, _flash_made, r, at, _view.radius[r] * FLASH if flash > 0.0 else 0.0, bloom, flash_strength * FLASH_MID, flash_strength * FLASH_HALF, flash_strength * FLASH_EDGE)
		# The shockwave: it comes in as its channel grows down (Smooth: no one-frame pop) and fades
		# with its life; none drawn below half a pixel.
		var g: float = _view.grown[r]
		var life: float = maxf(_view.life[r], 0.001)
		var fade: float = clampf(1.0 - age / life, 0.0, 1.0) * grown_in
		var ring: float = ring_radius(_view, r)
		if ring <= 0.5:
			ring = 0.0
		var c: Color = _colour[r]
		_ring(r * 2, at, ring, RING_LINE * g, Color(c.r, c.g, c.b, RING_ALPHA * fade))
		_ring(r * 2 + 1, at, ring * RING_INNER, RING_LINE * 0.5 * g, Color(1.0, 1.0, 1.0, RING_INNER_ALPHA * fade * fade))
	_glow_made = _segs * 2
	_core_made = _segs
	_light_made = _view.bolts
	_flash_made = _view.bolts
	_ring_made = _view.bolts * 2


## Quad `q` of a list: the segment from `a` to `b`, `wide` across, in `colour` (its indices only
## past the `made` ones).
static func _quad(points: PackedVector2Array, colours: PackedColorArray, indices: PackedInt32Array, made: int, q: int, a: Vector2, b: Vector2, wide: float, colour: Color) -> void:
	var ax: float = a.x
	var ay: float = a.y
	var bx: float = b.x
	var by: float = b.y
	var dx: float = bx - ax
	var dy: float = by - ay
	var length: float = sqrt(dx * dx + dy * dy)
	var nx: float = 0.0
	var ny: float = 0.0
	if length > 0.0:
		nx = -dy / length * wide * 0.5
		ny = dx / length * wide * 0.5
	var p: int = q * QUAD_POINTS
	points[p] = Vector2(ax + nx, ay + ny)
	points[p + 1] = Vector2(ax - nx, ay - ny)
	points[p + 2] = Vector2(bx - nx, by - ny)
	points[p + 3] = Vector2(bx + nx, by + ny)
	for k in QUAD_POINTS:
		colours[p + k] = colour
	if q < made:
		return
	var i: int = q * QUAD_INDICES
	indices[i] = p
	indices[i + 1] = p + 1
	indices[i + 2] = p + 2
	indices[i + 3] = p
	indices[i + 4] = p + 2
	indices[i + 5] = p + 3


## Disc `d` of a list: round `at`, `radius` wide (0: nothing drawn), in `colour`'s red, green and
## blue, `mid` strong at its middle, `half` halfway out and `edge` at its edge, fading to nothing over
## FEATHER past it (its indices only past the `made` ones).
func _disc(points: PackedVector2Array, colours: PackedColorArray, indices: PackedInt32Array, made: int, d: int, at: Vector2, radius: float, colour: Color, mid: float, half: float, edge: float) -> void:
	var p: int = d * DISC_POINTS
	var cx: float = at.x
	var cy: float = at.y
	points[p] = Vector2(cx, cy)
	colours[p] = Color(colour.r, colour.g, colour.b, mid)
	var feather: float = FEATHER if radius > 0.0 else 0.0
	for band in 3:
		var out: float = radius * 0.5 if band == 0 else (radius if band == 1 else radius + feather)
		var alpha: float = half if band == 0 else (edge if band == 1 else 0.0)
		var base: int = p + 1 + band * CIRCLE
		for k in CIRCLE:
			points[base + k] = Vector2(cx + _round[k * 2] * out, cy + _round[k * 2 + 1] * out)
			colours[base + k] = Color(colour.r, colour.g, colour.b, alpha)
	if d < made:
		return
	var i: int = d * DISC_INDICES
	for k in CIRCLE:
		var k1: int = (k + 1) % CIRCLE
		indices[i] = p
		indices[i + 1] = p + 1 + k
		indices[i + 2] = p + 1 + k1
		i += 3
	for band in 2:
		var inner: int = p + 1 + band * CIRCLE
		var outer: int = inner + CIRCLE
		i = _strip(indices, i, inner, outer)


## The two triangles of each side between the circles of points from `inner` and from `outer`
## (CIRCLE each), into `indices` from `i`: where the next index goes.
static func _strip(indices: PackedInt32Array, i: int, inner: int, outer: int) -> int:
	for k in CIRCLE:
		var k1: int = (k + 1) % CIRCLE
		indices[i] = inner + k
		indices[i + 1] = outer + k
		indices[i + 2] = outer + k1
		indices[i + 3] = inner + k
		indices[i + 4] = outer + k1
		indices[i + 5] = inner + k1
		i += 6
	return i


## Ring `n` of the floor's list: round `at`, `radius` out (0: nothing drawn), `line` wide, in `colour`,
## soft for FEATHER either side (its indices only past the made ones).
func _ring(n: int, at: Vector2, radius: float, line: float, colour: Color) -> void:
	var p: int = n * RING_POINTS
	var cx: float = at.x
	var cy: float = at.y
	var h: float = line * 0.5 if radius > 0.0 else 0.0
	var feather: float = FEATHER if radius > 0.0 else 0.0
	for band in 4:
		var out: float = radius - h - feather
		var alpha: float = 0.0
		if band == 1:
			out = radius - h
			alpha = colour.a
		elif band == 2:
			out = radius + h
			alpha = colour.a
		elif band == 3:
			out = radius + h + feather
		out = maxf(out, 0.0)
		var base: int = p + band * CIRCLE
		for k in CIRCLE:
			_ring_at[base + k] = Vector2(cx + _round[k * 2] * out, cy + _round[k * 2 + 1] * out)
			_ring_col[base + k] = Color(colour.r, colour.g, colour.b, alpha)
	if n < _ring_made:
		return
	var i: int = n * RING_INDICES
	for band in 3:
		i = _strip(_ring_idx, i, p + band * CIRCLE, p + (band + 1) * CIRCLE)


## The floor's part: each bolt's shockwave rings (one list), then its infusions' flourishes.
func _draw() -> void:
	_submit(self, _ring_idx, _ring_at, _ring_col)
	for r in _view.bolts:
		if _view.strands[r] == 0:
			continue
		var at: Vector2 = _view.at[r]
		var g: float = _view.grown[r]
		var radius: float = _view.radius[r]
		var age: float = _view.age[r]
		var life: float = maxf(_view.life[r], 0.001)
		for k in _view.strands[r]:
			var e: StringName = _view.element[r * ThunderboltView.STRANDS + k]
			_flourish(e, at, radius, g, age, life, _view.strand_colour[r * ThunderboltView.STRANDS + k], (_view.id[r] & 0xFFFFFFF) * 8 + k)


## The flourish of the element `element` (an id; nothing for one it has none for) where a bolt of
## radius `radius` and size `g` struck at `at`, `age` seconds of its `life` ago, in `tint`; `seed` its
## own shapes'. Drawing only.
func _flourish(element: StringName, at: Vector2, radius: float, g: float, age: float, life: float, tint: Color, seed: int) -> void:
	var t: float = clampf(age / life, 0.0, 1.0)
	var out: float = ring_share(age)
	var fade: float = (1.0 - t) * reach(age)
	match element:
		&"fire":
			# Embers rising and a hot orange scorch.
			_disc_at(at, radius * 0.45, Color(tint.r, tint.g * 0.6, tint.b * 0.3, 0.45 * fade))
			for k in 10:
				var a: float = TAU * _unit(seed, 300 + k)
				var d: float = radius * (0.2 + 0.7 * _unit(seed, 320 + k)) * out
				var p: Vector2 = at + Vector2(cos(a) * d, sin(a) * d * 0.6 - 18.0 * g * t * _unit(seed, 340 + k))
				draw_rect(Rect2(p.floor(), Vector2(1.0, 1.0) * maxf(g, 1.0)), Color(1.0, 0.75, 0.3, fade))
		&"frost":
			# Ice shards out from the spot and a frosted ring.
			draw_arc(at, radius * 0.9, 0.0, TAU, 40, Color(0.85, 0.95, 1.0, 0.6 * fade), 2.0 * g, true)
			for k in 7:
				var a: float = TAU * (float(k) + _unit(seed, 360 + k) * 0.5) / 7.0
				var d: float = radius * (0.5 + 0.4 * _unit(seed, 380 + k)) * out
				var dir := Vector2(cos(a), sin(a) * 0.7)
				_shard[0] = at + dir * d * 0.3 + dir.orthogonal() * 1.5 * g
				_shard[1] = at + dir * d
				_shard[2] = at + dir * d * 0.3 - dir.orthogonal() * 1.5 * g
				_shard_colour[0] = Color(tint.r, tint.g, tint.b, 0.85 * fade)
				draw_primitive(_shard, _shard_colour, _no_uvs)
		&"lightning":
			# Arcs crawling on the floor round the spot.
			for k in 4:
				var a0: float = TAU * _unit(seed, 400 + k) + t * 3.0
				var px: Vector2 = at + Vector2(cos(a0), sin(a0) * 0.6) * radius * 0.3
				for s in 4:
					var a1: float = a0 + (_unit(seed, 410 + k * 8 + s) - 0.5) * 1.4
					var nx: Vector2 = px + Vector2(cos(a1), sin(a1) * 0.6) * radius * 0.18 * out
					draw_line(px, nx, Color(tint.r, tint.g, tint.b, 0.9 * fade), maxf(g, 1.0), false)
					px = nx
		&"void":
			# A dark core with a bright violet rim, drawn in for a moment.
			var drawn: float = radius * 0.55 * (1.0 - 0.6 * t)
			_disc_at(at, drawn, Color(Palette.OUTLINE, 0.75 * fade))
			draw_arc(at, drawn, 0.0, TAU, 36, Color(tint.r * 1.4, tint.g * 1.2, minf(tint.b * 1.6, 1.0), fade), 1.5 * g, true)
		&"oil":
			# A dark splash ring with a light rim, so it reads on a dark floor.
			var wide: float = radius * 0.8 * out
			draw_arc(at, wide, 0.0, TAU, 40, Color(tint.r, tint.g, tint.b, 0.85 * fade), 3.0 * g, true)
			draw_arc(at, wide + 1.5 * g, 0.0, TAU, 40, Color(0.9, 0.85, 0.7, 0.6 * fade), 0.75 * g, true)
		&"water":
			# Spray droplets thrown out.
			for k in 12:
				var a: float = TAU * _unit(seed, 440 + k)
				var d: float = radius * (0.3 + 0.9 * _unit(seed, 460 + k)) * out
				var p: Vector2 = at + Vector2(cos(a) * d, sin(a) * d * 0.7 - 10.0 * g * sin(PI * out))
				_disc_at(p, maxf(g, 1.0), Color(tint.r, tint.g, tint.b, 0.9 * fade))
		&"storm":
			# A gust ring that runs out past the circle.
			var gust: float = radius * (0.6 + 0.8 * out)
			for k in 3:
				var a0: float = TAU * float(k) / 3.0 + t * 4.0
				draw_arc(at, gust, a0, a0 + 1.4, 12, Color(tint.r, tint.g, tint.b, 0.8 * fade), 1.5 * g, true)
		&"mend":
			# A soft green bloom (no scorch).
			_disc_at(at, radius * (0.4 + 0.5 * out), Color(tint.r, tint.g, tint.b, 0.3 * fade))
			draw_arc(at, radius * (0.4 + 0.5 * out), 0.0, TAU, 32, Color(tint.r, tint.g, tint.b, 0.6 * fade), 1.0 * g, true)


## How many bolts it drew this frame, and how many segments (tests).
func drawn() -> int:
	return _view.bolts


func segment_count() -> int:
	return _segs


## Segment `s` of this frame: [a, b, glow colour, core colour, glow width, core width] (tests).
func segment(s: int) -> Array:
	return [_seg_a[s], _seg_b[s], _seg_glow[s], _seg_core[s], _seg_wide[s], _seg_thin[s]]
