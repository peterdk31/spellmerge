extends RefCounted
## The magic field's look, worked out on the CPU (hub awakening HA-R, docs/milestones/hub-awakening.md,
## "The magic field: motes and the places' runes", "How it is drawn, for cost"): the reference that
## `magic_field.gdshader` mirrors line for line, so the tests check the look without a GPU and the smoke
## test samples the shader against it. Static only; it holds nothing.
##
## **A pixel of the field's mask** (`tools/magic_field.py`, HA4): grey holds its kind (low 2 bits:
## nothing, a mote, a rune's stroke) and its family (the next 3: the coast's seam colours, fire, spark,
## arc, ice, void); alpha holds a mote's phase (1 to 255) or a rune stroke's offset from its rune's
## anchor (`1 + dx * 5 + dy`).
##
## **Its level**, in whole steps (REST, DIM, HALF, LIT, FLARE): the highest of the rings' (`ring_level`:
## the island's look at the level it has reached, the live ring's look behind its front and the front's
## own flare, lit and half bands; rings 1 and 2 are shockwaves, the owner's decision of 2026-12-04: their
## front passes and leaves the ground dark, only ring 3 leaves the island lit) and the glow field's texel (walking, the shots' trails and the
## blasts' ripples, `field_glow.gd`). A rune is worked out at its anchor, so a glyph is never split.
## **Its colour** (`colour_of`): Bone's light at flare; at lit and half its family's light and base, or
## the spell ramp's the glow field's colour names; its family's shadow at dim (a rune's dim is that
## shadow taken half way to the black floor, as the floor is painted: `rune_dim`); nothing at rest.
## **The jitter** (`jitter_side`): an excited mote (half or more) also lights one empty neighbour a
## level dimmer, its side turning a quarter every sixth of a second from its phase; never a mote's, a
## rune's or an off-island pixel (the floor there is not the bare black), the higher of two winning.
##
## The rune rings are provisional (the owner, 2026-12-03): a rune's path (`KIND_RUNE`, `rune_dim`) is
## apart from a mote's, so dropping the rings is the shape file's rings and that one branch.

## A mask pixel's kind (its grey's low 2 bits; tools/magic_field.py's KIND_*).
const KIND_NOTHING: int = 0
const KIND_MOTE: int = 1
const KIND_RUNE: int = 2
## The levels.
const REST: int = 0
const DIM: int = 1
const HALF: int = 2
const LIT: int = 3
const FLARE: int = 4
## The awakening's reach of each ring, from its origin (world units; HubField.REACH; what ring 3's
## reach covers is the island it wakes, and since meta progression MP8 its every islet: the
## Runekeeper's third staff's Fasters and Bigger, which grows its ring's reach as much as its look
## since the owner's rule of 2026-12-18).
const REACH: PackedFloat32Array = [96.0, 293.8, 892.3]
## A live ring's front: flare within FRONT_FLARE behind it, lit within FRONT_LIT, half within FRONT_HALF
## (world units: about a frame of ring 3's speed each, so a mote steps flare, lit, half, its level).
const FRONT_FLARE: float = 8.0
const FRONT_LIT: float = 16.0
const FRONT_HALF: float = 24.0
## The shimmer at rest: a mote whose phase, turned on a step every TWINKLE_SECONDS of Feel's clock,
## is under SHIMMER_PHASES (4 of 255: about one in 64) shows at dim.
const SHIMMER_PHASES: int = 4
const TWINKLE_SECONDS: float = 0.5
## The jitter's side turns a quarter this many times a second (right, down, left, up).
const JITTER_TURNS: float = 6.0
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

## The families (the magic seam's colours, content/edges/magic/edge.json, in order): shadow, base, light.
const FAMILIES: Array[StringName] = [&"fire", &"spark", &"arc", &"ice", &"void"]
## The bare floor (content/grounds/black: `#0d0b16`) and how far a rune's dim goes toward it (per
## cent; the shape file's `field.dim_toward_floor`, the owner's answer of 2026-12-03 on HA4).
const FLOOR := Color8(13, 11, 22)
const DIM_TOWARD_FLOOR: int = 50
## The spell ramps a shot's or a ripple's colour is matched to (docs/STYLE.md's palette, but the
## players' own: their colours mark a player, never the floor), index 1 on (0: the field's own).
const SPELL_RAMPS: Array[StringName] = [&"stone", &"bone", &"fire", &"spark", &"wood", &"skin", &"ice", &"water", &"void", &"arc", &"mana", &"leaf", &"oil", &"blight"]
## A ramp whose base is darker than this (its luminance) is too dark to read on the black floor: it
## shows its light colour at both lit and half (oil's brown, stone's grey, mana's deep blue).
const DARK_BASE: float = 0.3


## The colours as tables, made once (`Palette.shades_of` makes an array a call: none is made a frame):
## each family's shadow, base, light and a rune's dim; each spell ramp's light, base (or light, too
## dark: `spell_base`) and its base as matched (index 0 unused).
static var _family_shadow: PackedColorArray = PackedColorArray()
static var _family_base: PackedColorArray = PackedColorArray()
static var _family_light: PackedColorArray = PackedColorArray()
static var _family_dim: PackedColorArray = PackedColorArray()
static var _spell_light: PackedColorArray = PackedColorArray()
static var _spell_base: PackedColorArray = PackedColorArray()
static var _spell_match: PackedColorArray = PackedColorArray()


static func _tables() -> void:
	if not _family_shadow.is_empty():
		return
	for family in FAMILIES.size():
		var shades: PackedColorArray = Palette.shades_of(FAMILIES[family])
		_family_shadow.append(shades[0])
		_family_base.append(shades[1])
		_family_light.append(shades[2])
		var keep: int = 100 - DIM_TOWARD_FLOOR
		_family_dim.append(Color8((shades[0].r8 * keep + FLOOR.r8 * DIM_TOWARD_FLOOR + 50) / 100, (shades[0].g8 * keep + FLOOR.g8 * DIM_TOWARD_FLOOR + 50) / 100, (shades[0].b8 * keep + FLOOR.b8 * DIM_TOWARD_FLOOR + 50) / 100))
	_spell_light.append(Color.BLACK)
	_spell_base.append(Color.BLACK)
	_spell_match.append(Color.BLACK)
	for ramp: StringName in SPELL_RAMPS:
		var shades: PackedColorArray = Palette.shades_of(ramp)
		_spell_light.append(shades[2])
		_spell_base.append(shades[2] if shades[1].get_luminance() < DARK_BASE else shades[1])
		_spell_match.append(shades[1])


## The kind of a mask pixel whose grey is `grey`.
static func kind_of(grey: int) -> int:
	return grey & 3


## The family of a mask pixel whose grey is `grey` (0 to 4).
static func family_of(grey: int) -> int:
	return (grey >> 2) & 7


## The anchor of a rune stroke whose alpha is `offset`, from the stroke's pixel `pixel`.
static func rune_anchor_of(pixel: Vector2i, offset: int) -> Vector2i:
	return pixel - Vector2i((offset - 1) / 5, (offset - 1) % 5)


## Whether a mote of phase `phase` shimmers at rest at Feel's clock `clock` (seconds).
static func shimmers(phase: int, clock: float) -> bool:
	return (phase - 1 + int(floorf(clock / TWINKLE_SECONDS))) % 255 < SHIMMER_PHASES


## The side (an index of SIDES) a mote of phase `phase` jitters to at Feel's clock `clock`.
static func jitter_side(phase: int, clock: float) -> int:
	return ((phase & 3) + int(floorf(clock * JITTER_TURNS))) & 3


## The island's look at `reached` (0 to 3), with no ring live: before ring 3 nothing (rings 1 and 2
## are shockwaves and leave the ground dark, the owner's decision of 2026-12-04); after it the rest look
## (a shimmering mote and every rune at dim, every other mote unseen).
static func rest_level(is_rune: bool, phase: int, clock: float, reached: int) -> int:
	if reached >= 3:
		return DIM if is_rune or shimmers(phase, clock) else REST
	return REST


## The rings' level of a mote or rune `d` from the ring's centre: the look at `reached`, or behind a
## live ring of level `ring` (radius `radius`, its front drawn only within `clip`) the look at its
## level, with the front's flare, lit and half bands over it.
static func ring_level(is_rune: bool, phase: int, clock: float, reached: int, d: float, ring: int, radius: float, clip: float) -> int:
	if ring <= 0 or d > radius:
		return rest_level(is_rune, phase, clock, reached)
	var at: int = rest_level(is_rune, phase, clock, ring)
	if d <= clip:
		var behind: float = radius - d
		if behind < FRONT_FLARE:
			at = FLARE
		elif behind < FRONT_LIT:
			at = maxi(at, LIT)
		elif behind < FRONT_HALF:
			at = maxi(at, HALF)
	return at


## The level of a mote or rune: the rings' (`ring_level`) or the glow field's texel's `glow`, the higher.
static func level_at(is_rune: bool, phase: int, clock: float, reached: int, d: float, ring: int, radius: float, clip: float, glow: int) -> int:
	return maxi(ring_level(is_rune, phase, clock, reached, d, ring, radius, clip), glow)


## A rune's dim colour of family `family`: its shadow taken DIM_TOWARD_FLOOR per cent of the way to
## the floor, rounded as tools/magic_field.py's `dim_colour` rounds it (the floor's painted runes).
static func rune_dim(family: int) -> Color:
	_tables()
	return _family_dim[family]


## The colour of a mote or rune of `family` at `level`, lit by the spell ramp `spell` (0: its own):
## transparent at rest.
static func colour_of(level: int, is_rune: bool, family: int, spell: int) -> Color:
	_tables()
	if level <= REST:
		return Color(0.0, 0.0, 0.0, 0.0)
	if level >= FLARE:
		return Palette.WHITE_HOT
	if level == DIM:
		return _family_dim[family] if is_rune else _family_shadow[family]
	if spell > 0:
		return _spell_light[spell] if level == LIT else _spell_base[spell]
	return _family_light[family] if level == LIT else _family_base[family]


## The spell ramp `spell`'s colour at lit.
static func spell_light(spell: int) -> Color:
	_tables()
	return _spell_light[spell]


## The spell ramp `spell`'s colour at half: its base, or its light where the base is too dark to read.
static func spell_base(spell: int) -> Color:
	_tables()
	return _spell_base[spell]


## The spell ramp nearest `colour` by its base (1 on; white matches Bone): a shot's core, a cue's tint.
static func spell_of(colour: Color) -> int:
	_tables()
	var best: int = 1
	var best_d: float = INF
	for i in range(1, _spell_match.size()):
		var base: Color = _spell_match[i]
		var d: float = (base.r - colour.r) * (base.r - colour.r) + (base.g - colour.g) * (base.g - colour.g) + (base.b - colour.b) * (base.b - colour.b)
		if d < best_d:
			best_d = d
			best = i
	return best


## The level a lit mote `level` lights its jitter's neighbour at (REST: none; half or more lights one
## a level dimmer).
static func jitter_level(level: int) -> int:
	return level - 1 if level >= HALF else REST


## What the shader's uniforms hold of the rings and the clock (`HubField` sets both from one).
class Rings extends RefCounted:
	## The level the island has reached (0 to 3), the live ring's level (0: none), its centre (the
	## awakening's origin when none is live), its radius and the radius its front is drawn within.
	var reached: int = 0
	var ring: int = 0
	var centre: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var clip: float = 0.0
	## Feel's clock (seconds).
	var clock: float = 0.0


## The mask's pixels as the shader reads them: `grey_alpha` (2 bytes a pixel, `width` across), the
## floor at the same detail (`floor_rgba`, RGBA8) and the glow field's bytes (`glow`, `glow_width`
## across), `detail` art pixels a world unit from the room's corner `origin` (the glow field's too).
class Mask extends RefCounted:
	var grey_alpha: PackedByteArray = PackedByteArray()
	var width: int = 0
	var height: int = 0
	var floor_rgba: PackedByteArray = PackedByteArray()
	var glow: PackedByteArray = PackedByteArray()
	var glow_width: int = 0
	var glow_height: int = 0
	var detail: int = 2
	var origin: Vector2 = Vector2.ZERO
	var cell: float = 4.0

	func grey(p: Vector2i) -> int:
		return grey_alpha[(p.y * width + p.x) * 2] if _inside(p) else 0

	func alpha(p: Vector2i) -> int:
		return grey_alpha[(p.y * width + p.x) * 2 + 1] if _inside(p) else 0

	func world_of(p: Vector2i) -> Vector2:
		return origin + (Vector2(p) + Vector2(0.5, 0.5)) / float(detail)

	## The glow field's byte at mask pixel `p`.
	func glow_at(p: Vector2i) -> int:
		var t := Vector2i(floori((float(p.x) + 0.5) / (float(detail) * cell)), floori((float(p.y) + 0.5) / (float(detail) * cell)))
		t = t.clamp(Vector2i.ZERO, Vector2i(glow_width - 1, glow_height - 1))
		return glow[t.y * glow_width + t.x] if not glow.is_empty() else 0

	func bare_at(p: Vector2i, bare: Color) -> bool:
		if not _inside(p) or floor_rgba.is_empty():
			return false
		var i: int = (p.y * width + p.x) * 4
		return absi(floor_rgba[i] - bare.r8) <= 1 and absi(floor_rgba[i + 1] - bare.g8) <= 1 and absi(floor_rgba[i + 2] - bare.b8) <= 1

	func _inside(p: Vector2i) -> bool:
		# The shader's textures are clamped at their edge: a pixel past it reads the edge's.
		return p.x >= 0 and p.y >= 0 and p.x < width and p.y < height


## The level (x) and spell ramp (y) of a mote or rune whose anchor is mask pixel `p`.
static func lit_at(mask: Mask, rings: Rings, is_rune: bool, phase: int, p: Vector2i) -> Vector2i:
	var d: float = mask.world_of(p).distance_to(rings.centre)
	var ringed: int = ring_level(is_rune, phase, rings.clock, rings.reached, d, rings.ring, rings.radius, rings.clip)
	var g: int = mask.glow_at(p)
	var glow: int = g & 7
	return Vector2i(glow, g >> 3) if glow >= ringed and glow > REST else Vector2i(ringed, 0)


## The colour the shader draws at mask pixel `p` (transparent where it draws nothing).
static func pixel_colour(mask: Mask, rings: Rings, p: Vector2i) -> Color:
	var grey: int = mask.grey(p)
	var kind: int = kind_of(grey)
	var family: int = family_of(grey)
	if kind == KIND_MOTE:
		var lit: Vector2i = lit_at(mask, rings, false, mask.alpha(p), p)
		return colour_of(lit.x, false, family, lit.y)
	if kind == KIND_RUNE:
		var lit: Vector2i = lit_at(mask, rings, true, 0, rune_anchor_of(p, mask.alpha(p)))
		return colour_of(lit.x, true, family, lit.y) if lit.x > DIM or rings.reached < 3 else Color(0.0, 0.0, 0.0, 0.0)
	var best := Vector3i(REST, 0, 0)
	for side in SIDES.size():
		var next: Vector3i = _jittered(mask, rings, p - SIDES[side], side)
		if next.x > best.x:
			best = next
	if best.x > REST and mask.bare_at(p, FLOOR):
		return colour_of(best.x, false, best.z, best.y)
	return Color(0.0, 0.0, 0.0, 0.0)


## What the neighbour at `p` lights its side `side` at (level, spell ramp, family).
static func _jittered(mask: Mask, rings: Rings, p: Vector2i, side: int) -> Vector3i:
	var grey: int = mask.grey(p)
	if kind_of(grey) != KIND_MOTE or jitter_side(mask.alpha(p), rings.clock) != side:
		return Vector3i(REST, 0, 0)
	var lit: Vector2i = lit_at(mask, rings, false, mask.alpha(p), p)
	return Vector3i(jitter_level(lit.x), lit.y, family_of(grey))
