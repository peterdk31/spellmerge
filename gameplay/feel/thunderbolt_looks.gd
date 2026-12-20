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
## The rows of `step` (each bolt's segments: where, how wide, in what colours) are made in the native
## module where it is built (`MoteKernel.strike_rows`, native/src/strike_looks.cpp; the owner,
## 2026-12-17: native by default): it hands back each bolt that needs this script (its caster's ramp
## not yet asked this frame), made here by `_one`, about one a caster a frame. The GDScript stays the
## reference and the fallback (`native`; tests/gameplay/feel/test_native_strike_looks.gd compares the
## two to the bit). Every number of a row is worked in doubles and stored as the engine's floats
## only at the end, the same in both.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const NativeScript := preload("res://core/native/native.gd")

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
## Whether the rows are made in the native module when it is loaded (`set_native`); the kernel (a
## `MoteKernel`), or null for the GDScript.
var native: bool = true
var _kernel: Object = null
## The bolts the kernel handed back to `_one` this frame (tests).
var handed: int = 0


func _init() -> void:
	name = "ThunderboltLooks"
	z_index = FLOOR_Z
	_glow = Node2D.new()
	_glow.name = "Glow"
	_glow.z_index = AIR_Z
	_glow.z_as_relative = false
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_core = Node2D.new()
	_core.name = "Core"
	_core.z_index = AIR_Z + 1
	_core.z_as_relative = false
	_core.draw.connect(_draw_core)
	add_child(_core)
	_ground_light = _added(&"GroundLight", FLOOR_Z + 1, _draw_ground_light)
	_flash = _added(&"Flash", AIR_Z - 1, _draw_flash)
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
	}


## Draws the bolts of `view` this frame, in the ramp `ramp_of` gives a bolt's caster.
func step(view: ThunderboltView, ramp_of: Callable) -> void:
	_view = view if view != null else _none
	_frame += 1
	_hold(_view.bolts)
	_segs = 0
	handed = 0
	var r: int = 0
	while r < _view.bolts:
		if _kernel != null:
			r = int(_kernel.call(&"strike_rows", self, _view, r))
			if r >= _view.bolts:
				break
			handed += 1
		_one(r, ramp_of)
		r += 1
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


## The channel's glow: each segment wide, in two widths, the outer fainter.
func _draw_glow() -> void:
	for s in _segs:
		var c: Color = _seg_glow[s]
		_glow.draw_line(_seg_a[s], _seg_b[s], Color(c.r, c.g, c.b, c.a * 0.45), _seg_wide[s] * 1.8, false)
		_glow.draw_line(_seg_a[s], _seg_b[s], c, _seg_wide[s], false)


## The channel's core: each segment thin and crisp, near white.
func _draw_core() -> void:
	for s in _segs:
		_core.draw_line(_seg_a[s], _seg_b[s], _seg_core[s], maxf(_seg_thin[s], 1.0), false)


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


## Bolt `r`'s bloom colour: its glow colour taken BLOOM_WHITE towards white.
func _bloom_colour(r: int) -> Color:
	return _colour[r].lerp(Color.WHITE, BLOOM_WHITE)


## The light each bolt throws on the ground: soft rings out to GROUND_GLOW of its circle, as bright as
## the bolt, coming in as it grows down.
func _draw_ground_light() -> void:
	for r in _view.bolts:
		var c: Color = _bloom_colour(r)
		var strength: float = GROUND_ALPHA * _bright[r] * reach(_view.age[r]) / float(BLOOM_RINGS)
		var wide: float = _view.radius[r] * GROUND_GLOW
		for k in BLOOM_RINGS:
			_ground_light.draw_circle(_view.at[r], wide * float(BLOOM_RINGS - k) / float(BLOOM_RINGS), Color(c.r, c.g, c.b, strength), true, -1.0, true)


## The impact's flash: a burst of light where it struck, full as the bolt reaches the ground and gone
## over FLASH_TIME.
func _draw_flash() -> void:
	for r in _view.bolts:
		var age: float = _view.age[r]
		var flash: float = reach(age) * clampf(1.0 - (age - GROW) / FLASH_TIME, 0.0, 1.0)
		if flash <= 0.0:
			continue
		var c: Color = _bloom_colour(r)
		var wide: float = _view.radius[r] * FLASH
		_flash.draw_circle(_view.at[r], wide, Color(c.r, c.g, c.b, FLASH_ALPHA * flash * 0.5), true, -1.0, true)
		_flash.draw_circle(_view.at[r], wide * 0.5, Color(c.r, c.g, c.b, FLASH_ALPHA * flash), true, -1.0, true)


## The floor's part: each bolt's shockwave ring and its infusions' flourishes.
func _draw() -> void:
	for r in _view.bolts:
		var at: Vector2 = _view.at[r]
		var g: float = _view.grown[r]
		var radius: float = _view.radius[r]
		var age: float = _view.age[r]
		var life: float = maxf(_view.life[r], 0.001)
		var c: Color = _colour[r]
		# It comes in as its channel grows down (Smooth: no one-frame pop), and fades with its life.
		var fade: float = clampf(1.0 - age / life, 0.0, 1.0) * reach(age)
		var ring: float = ring_radius(_view, r)
		if ring > 0.5:
			draw_arc(at, ring, 0.0, TAU, 48, Color(c.r, c.g, c.b, 0.9 * fade), RING_LINE * g, true)
			draw_arc(at, ring * 0.8, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.5 * fade * fade), RING_LINE * 0.5 * g, true)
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
			draw_circle(at, radius * 0.45, Color(tint.r, tint.g * 0.6, tint.b * 0.3, 0.45 * fade), true, -1.0, true)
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
				draw_colored_polygon(_shard, Color(tint.r, tint.g, tint.b, 0.85 * fade))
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
			draw_circle(at, drawn, Color(Palette.OUTLINE, 0.75 * fade), true, -1.0, true)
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
				draw_circle(p, maxf(g, 1.0), Color(tint.r, tint.g, tint.b, 0.9 * fade), true, -1.0, true)
		&"storm":
			# A gust ring that runs out past the circle.
			var gust: float = radius * (0.6 + 0.8 * out)
			for k in 3:
				var a0: float = TAU * float(k) / 3.0 + t * 4.0
				draw_arc(at, gust, a0, a0 + 1.4, 12, Color(tint.r, tint.g, tint.b, 0.8 * fade), 1.5 * g, true)
		&"mend":
			# A soft green bloom (no scorch).
			draw_circle(at, radius * (0.4 + 0.5 * out), Color(tint.r, tint.g, tint.b, 0.3 * fade), true, -1.0, true)
			draw_arc(at, radius * (0.4 + 0.5 * out), 0.0, TAU, 32, Color(tint.r, tint.g, tint.b, 0.6 * fade), 1.0 * g, true)


## How many bolts it drew this frame, and how many segments (tests).
func drawn() -> int:
	return _view.bolts


func segment_count() -> int:
	return _segs


## Segment `s` of this frame: [a, b, glow colour, core colour, glow width, core width] (tests).
func segment(s: int) -> Array:
	return [_seg_a[s], _seg_b[s], _seg_glow[s], _seg_core[s], _seg_wide[s], _seg_thin[s]]
