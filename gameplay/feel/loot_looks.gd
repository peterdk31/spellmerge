extends RefCounted
## How loot looks and sounds by its rarity tier (docs/milestones/run-loop.md, RL1, "How it lands, by
## tier"; the owner, 2026-12-02: "Reward chests are difficult to spot." and "When loot drops, it should
## feel and look impactful. Depending on rarity and level ofc."). The one table the floor's items
## (`ground_items.gd`), the chests (`reward_items.gd`), the markers (`loot_markers.gd`) and
## the held Y map (`party_map_view.gd`) read, by the tier the simulation told (`LootTier`, in Items' and
## Rewards' views), never worked out again here.
##
## | | Common | Uncommon | Rare | Very rare | Fabled |
## | --- | --- | --- | --- | --- | --- |
## | outline (only the item in reach) | 1 px, light | 1 px | 1 px, a ring | 2 px, its ring stepping | 2 px cycling the spell hues, ring stepping |
## | drop | a short hop | a hop, a bounce | an arc, two bounces | a high arc, a hang, two bounces | a rise, a hang, a slow fall |
## | pillar | none | 1 cell, a few seconds | 3 cells | 6 cells, motes | to the view's top, motes |
## | burst | none | a few motes | a ring | a ring and its colour | the largest |
## | marker, map icon | - | - | both | both, the marker pulsing | both, on every view |
## | flash / shake | - | - | - | a flash | a flash and a small shake |
##
## The tier colours are the palette's (docs/STYLE.md; `LootTier.RAMPS`), never a player's: common
## Bone, uncommon Arc, rare Ice, very rare Void, fabled Spark, whose outline cycles through the spell hues (Fire, Spark,
## Arc, Ice, Void) a whole step at a time, each held HUE_SECONDS (at least 3 frames: docs/STYLE.md,
## "Smooth"). Static only; it keeps nothing. View only: nothing in the game reads it.

const COMMON: int = 0
const UNCOMMON: int = 1
const RARE: int = 2
const VERY_RARE: int = 3
const FABLED: int = 4

## Each tier's ramp (shadow, base, light; three a tier), from the palette: `LootTier.RAMPS`.
const RAMPS: PackedColorArray = LootTier.RAMPS
## The spell hues the fabled outline cycles through, each a ramp as above (Fire, Spark, Arc, Ice, Void).
const FABLED_HUES: PackedColorArray = [
	Color("8f2d2a"), Color("e0592f"), Color("ffa23c"),
	Color("b8801f"), Color("f2c230"), Color("fff3a6"),
	Color("3f6b10"), Color("b4e82a"), Color("eeffa6"),
	Color("1f7080"), Color("4fd6dc"), Color("c4f6f2"),
	Color("4a1450"), Color("a0309a"), Color("e08ad8"),
]
const TIERS: int = 5
const HUES: int = 5
## How long the fabled outline holds each hue, and a stepping ring or pulsing marker each step (real
## seconds; at least 3 frames at 60 frames a second).
const HUE_SECONDS: float = 0.15
const STEP_SECONDS: float = 0.2
const OUTLINE: Color = Color("14121f")

## The outline's width (world pixels), and whether a ring lies round it on the floor, stepping in and
## out by a pixel from very rare up.
const OUTLINE_PX: PackedInt32Array = [1, 1, 1, 2, 2]
const RING_FROM: int = RARE
const RING_STEPS_FROM: int = VERY_RARE

## Its drop (world pixels, real seconds): how high its arc rises, how long it hangs at the top, how
## many bounces follow (each BOUNCE_SHARE of the one before) and how fast it falls (GRAVITY; the
## fabled falls slow, FABLED_FALL of it).
const HOP_HEIGHT: PackedFloat32Array = [3.0, 6.0, 14.0, 26.0, 36.0]
const HANG: PackedFloat32Array = [0.0, 0.0, 0.0, 0.15, 0.3]
const BOUNCES: PackedInt32Array = [0, 1, 2, 2, 0]
const BOUNCE_SHARE: float = 0.3
const GRAVITY: float = 900.0
const FABLED_FALL: float = 0.25

## Its pillar of light (world pixels, real seconds): its height in cells (32 world pixels; the
## fabled's reaches past the top of any view), how long it stands (INF: until taken), how many motes
## rise up it, and how many stages it rises and sinks by (each held at least 3 frames, STAGE_SECONDS).
const CELL: float = 32.0
const PILLAR_CELLS: PackedFloat32Array = [0.0, 1.0, 3.0, 6.0, 12.0]
const PILLAR_SECONDS: PackedFloat32Array = [0.0, 3.0, INF, INF, INF]
const PILLAR_MOTES: PackedInt32Array = [0, 0, 0, 3, 5]
const PILLAR_STAGES: int = 4
## A chest's pillar stands at least this tall, in its tier's colour, until it is taken, whatever its
## tier (a chest is always worth finding: the owner, 2026-12-02).
const CHEST_PILLAR_CELLS: float = 3.0
const STAGE_SECONDS: float = 0.05
## The pillar's width (world pixels) and how much of the light shows through it (a fixed share, never
## faded over time: the pillar steps in and out by height).
const PILLAR_WIDTH: float = 6.0
const PILLAR_ALPHA: float = 0.28
const PILLAR_CORE_ALPHA: float = 0.5

## The burst as it lands: how many motes, how far they fly (world pixels) and how long (real seconds),
## in BURST_STAGES whole-pixel steps. The largest is well within the motes' limits (a few dozen rects).
const BURST_MOTES: PackedInt32Array = [0, 4, 8, 12, 20]
const BURST_REACH: PackedFloat32Array = [0.0, 8.0, 14.0, 20.0, 30.0]
const BURST_STAGES: int = 5

## An edge marker off view and a Y map icon from this tier up (a chest always has both); the marker
## pulses from PULSE_FROM up, and from EVERY_VIEW_FROM up it shows on every view of this machine
## (below that, only on the views whose wizards are within MARK_REACH of it).
const MARK_FROM: int = RARE
const MAP_FROM: int = RARE
const PULSE_FROM: int = VERY_RARE
const EVERY_VIEW_FROM: int = FABLED
const MARK_REACH: float = 960.0
## A flash for the view that shows it from this tier, and a small shake (Feel's trauma) at the top.
const FLASH_FROM: int = VERY_RARE
const SHAKE_FROM: int = FABLED
const SHAKE_TRAUMA: float = 0.3
## The sound as it lands, by tier (each a recipe in audio/sfx/<id>/, tools/sound.py), heard from any
## view of this machine from HEARD_EVERYWHERE_FROM up, and the music ducked under the fabled's (once:
## the duck takes the most asked, never stacking).
const SOUNDS: Array[StringName] = [&"loot_common", &"loot_uncommon", &"loot_rare", &"loot_very_rare", &"loot_fabled"]
const HEARD_EVERYWHERE_FROM: int = VERY_RARE
const DUCK_FROM: int = FABLED
const DUCK_DB: float = -9.0
const DUCK_SECONDS: float = 1.6


## `tier` kept to a real tier.
static func tier_of(tier: int) -> int:
	return clampi(tier, COMMON, FABLED)


## The ramps cut once from RAMPS (by tier) and FABLED_HUES (by hue), so `ramp` allocates nothing.
static var _tier_ramps: Array[PackedColorArray] = []
static var _hue_ramps: Array[PackedColorArray] = []


## `tier`'s ramp (shadow, base, light) at real time `clock`: the fabled's cycles through the spell hues.
static func ramp(tier: int, clock: float) -> PackedColorArray:
	if _tier_ramps.is_empty():
		for at in TIERS:
			_tier_ramps.append(RAMPS.slice(at * 3, at * 3 + 3))
		for at in HUES:
			_hue_ramps.append(FABLED_HUES.slice(at * 3, at * 3 + 3))
	var at: int = tier_of(tier)
	if at == FABLED:
		return _hue_ramps[posmod(floori(clock / HUE_SECONDS), HUES)]
	return _tier_ramps[at]


## `tier`'s base colour at `clock`.
static func base(tier: int, clock: float) -> Color:
	return ramp(tier, clock)[1]


## The tones a `PixelShape` is drawn in for `tier` at `clock` (Outline, light, base, shadow).
static func shape_tones(tier: int, clock: float, out: PackedColorArray) -> PackedColorArray:
	var tones: PackedColorArray = ramp(tier, clock)
	out.resize(4)
	out[0] = OUTLINE
	out[1] = tones[2]
	out[2] = tones[1]
	out[3] = tones[0]
	return out


## 0 or 1 by `clock`: the step a stepping ring or a pulsing marker is on.
static func pulse(clock: float) -> int:
	return posmod(floori(clock / STEP_SECONDS), 2)


## Whether `tier` lies in a ring, and whether that ring steps.
static func has_ring(tier: int) -> bool:
	return tier_of(tier) >= RING_FROM


static func ring_steps(tier: int) -> bool:
	return tier_of(tier) >= RING_STEPS_FROM


## Whether a thing of `tier` (`chest`: a chest, always) has an edge marker and a Y map icon.
static func marked(tier: int, chest: bool) -> bool:
	return chest or tier_of(tier) >= MARK_FROM


static func on_map(tier: int, chest: bool) -> bool:
	return chest or tier_of(tier) >= MAP_FROM


## How much of `tier`'s pillar stands `seconds` after its thing landed or came (INF: one lying still
## from the start, whole when it stands until taken): rising by PILLAR_STAGES stages, each held
## STAGE_SECONDS (at least 3 frames), and, for a pillar that stands a while only, sinking back the
## same way.
static func pillar_share(tier: int, seconds: float) -> float:
	var stages: float = float(PILLAR_STAGES)
	var stands: float = PILLAR_SECONDS[tier_of(tier)]
	if seconds == INF:
		return 1.0 if stands == INF else 0.0
	if seconds < 0.0:
		return 0.0
	var up: float = minf(floorf(seconds / STAGE_SECONDS) + 1.0, stages)
	if stands != INF and seconds > stands:
		up = maxf(stages - floorf((seconds - stands) / STAGE_SECONDS) - 1.0, 0.0)
	return up / stages


# --- The drop -----------------------------------------------------------------------------------

## Seconds from its drop's start to its first landing (its arc up, its hang and its fall).
static func land_seconds(tier: int) -> float:
	var at: int = tier_of(tier)
	return _up_seconds(at) + HANG[at] + _fall_seconds(at)


## Seconds its whole drop takes, its bounces included.
static func drop_seconds(tier: int) -> float:
	var at: int = tier_of(tier)
	var whole: float = land_seconds(at)
	var height: float = HOP_HEIGHT[at]
	for bounce in BOUNCES[at]:
		height *= BOUNCE_SHARE
		whole += 2.0 * sqrt(2.0 * height / GRAVITY)
	return whole


## How high it is over its resting place `seconds` into its drop (whole world pixels; 0 once landed).
static func drop_lift(tier: int, seconds: float) -> float:
	var at: int = tier_of(tier)
	if seconds < 0.0:
		return 0.0
	var height: float = HOP_HEIGHT[at]
	var up: float = _up_seconds(at)
	if seconds < up:
		var left: float = up - seconds
		return roundf(height - 0.5 * GRAVITY * left * left)
	var t: float = seconds - up
	if t < HANG[at]:
		return roundf(height)
	t -= HANG[at]
	var fall: float = _fall_seconds(at)
	if t < fall:
		return roundf(height - 0.5 * _gravity_down(at) * t * t)
	t -= fall
	for bounce in BOUNCES[at]:
		height *= BOUNCE_SHARE
		var half: float = sqrt(2.0 * height / GRAVITY)
		if t < 2.0 * half:
			var from_top: float = t - half
			return maxf(roundf(height - 0.5 * GRAVITY * from_top * from_top), 0.0)
		t -= 2.0 * half
	return 0.0


static func _up_seconds(tier: int) -> float:
	return sqrt(2.0 * HOP_HEIGHT[tier] / GRAVITY)


static func _fall_seconds(tier: int) -> float:
	return sqrt(2.0 * HOP_HEIGHT[tier] / _gravity_down(tier))


static func _gravity_down(tier: int) -> float:
	return GRAVITY * (FABLED_FALL if tier == FABLED else 1.0)


# --- Drawing (world pixels, on the canvas handed in) -----------------------------------------------

## The outline of the item in reach (the owner, 2026-12-03: "The colored squares on an item needs to
## go. Can it be an outline on the highlighted item instead?"): `OUTLINE_STEPS` looks it steps in and
## out by, each held 3 frames (docs/STYLE.md, "Smooth"); `progress` runs 0 .. OUTLINE_STEPS.
const OUTLINE_STEPS: int = 3
## Common's outline: a neutral light one, so the highlight still reads.
const OUTLINE_COMMON: Color = Color("e8ebf2")


## `progress` (0 .. OUTLINE_STEPS, in looks) moved `frames` frames toward in (`wanted`) or out.
static func outline_progress(progress: float, wanted: bool, frames: float) -> float:
	var step: float = frames / 3.0
	return minf(progress + step, float(OUTLINE_STEPS)) if wanted else maxf(progress - step, 0.0)


## The look (0 .. OUTLINE_STEPS) an outline of `progress` is drawn by.
static func outline_look(progress: float) -> int:
	return ceili(progress)


## The outline's colour for `tier`: the tier's (the fabled's cycling), common's neutral.
static func outline_colour(tier: int, clock: float) -> Color:
	return OUTLINE_COMMON if tier_of(tier) == COMMON else base(tier, clock)


## The offsets (a width's multiples) the silhouette is drawn at for `look`: the one below, then the
## one above, then the sides, then the corners.
const OUTLINE_WAYS: PackedVector2Array = [
	Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0),
	Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1),
]
const OUTLINE_WAYS_BY_LOOK: PackedInt32Array = [0, 1, 4, 8]

## Each texture's silhouette (white where it has any alpha), made once, by the texture's instance id.
static var _silhouettes: Dictionary = {}


## `texture`'s silhouette as a texture of the same size (null for none).
static func silhouette_of(texture: Texture2D) -> Texture2D:
	var key: int = texture.get_instance_id()
	if _silhouettes.has(key):
		return _silhouettes[key]
	var image: Image = texture.get_image()
	var made: ImageTexture = null
	if image != null:
		image.convert(Image.FORMAT_RGBA8)
		var data: PackedByteArray = image.get_data()
		for at in range(0, data.size(), 4):
			var solid: bool = data[at + 3] > 25
			data[at] = 255
			data[at + 1] = 255
			data[at + 2] = 255
			data[at + 3] = 255 if solid else 0
		made = ImageTexture.create_from_image(Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data))
	_silhouettes[key] = made
	return made


## The outline following `texture`'s shape, behind it: `box` where it is drawn (world pixels), `region`
## its part of the sheet (an empty one: the whole), by `look` (OUTLINE_PX wide for `tier`).
static func draw_silhouette(canvas: CanvasItem, texture: Texture2D, box: Rect2, region: Rect2, tier: int, clock: float, look: int) -> void:
	if look <= 0:
		return
	var sil: Texture2D = silhouette_of(texture)
	if sil == null:
		return
	var width: float = float(OUTLINE_PX[tier_of(tier)])
	var colour: Color = outline_colour(tier, clock)
	for way in OUTLINE_WAYS_BY_LOOK[mini(look, OUTLINE_STEPS)]:
		var moved := Rect2(box.position + OUTLINE_WAYS[way] * width, box.size)
		if region.has_area():
			canvas.draw_texture_rect_region(sil, moved, region, colour)
		else:
			canvas.draw_texture_rect(sil, moved, false, colour)


## The outline round a chest's box `box` (world pixels) for `tier` at `clock` by `look`: its bottom,
## then its top, then its sides.
static func draw_outline(canvas: CanvasItem, box: Rect2, tier: int, clock: float, look: int) -> void:
	if look <= 0:
		return
	var width: float = float(OUTLINE_PX[tier_of(tier)])
	var colour: Color = outline_colour(tier, clock)
	var outer: Rect2 = box.grow(width)
	canvas.draw_rect(Rect2(Vector2(outer.position.x + 1.0, outer.end.y - width), Vector2(outer.size.x - 2.0, width)), colour)
	if look >= 2:
		canvas.draw_rect(Rect2(outer.position + Vector2(1.0, 0.0), Vector2(outer.size.x - 2.0, width)), colour)
	if look >= 3:
		canvas.draw_rect(Rect2(outer.position + Vector2(0.0, 1.0), Vector2(width, outer.size.y - 2.0)), colour)
		canvas.draw_rect(Rect2(Vector2(outer.end.x - width, outer.position.y + 1.0), Vector2(width, outer.size.y - 2.0)), colour)


## The ring on the floor round `feet` for `tier` at `clock`: `half` its half size (world pixels), a
## pixel larger on the second step of a stepping ring.
static func draw_ring(canvas: CanvasItem, feet: Vector2, half: Vector2, tier: int, clock: float) -> void:
	if not has_ring(tier):
		return
	var grow: float = float(pulse(clock)) if ring_steps(tier) else 0.0
	var size: Vector2 = (half + Vector2(grow, grow * 0.5)).round()
	var colour: Color = base(tier, clock)
	# A pixel ellipse: on each row a run from its edge in to where the row nearer its top or bottom
	# ends, so it is closed with whole pixels (no anti-aliasing, no blur).
	var rows: int = int(size.y)
	for row in range(-rows, rows + 1):
		var x: float = _ellipse_x(size, row)
		var toward_edge: int = row - 1 if row < 0 else row + 1
		var edge_x: float = _ellipse_x(size, toward_edge) if absi(toward_edge) <= rows else -1.0
		var run: float = maxf(x - edge_x, 1.0)
		canvas.draw_rect(Rect2(feet + Vector2(-x, float(row)), Vector2(run, 1.0)), colour)
		canvas.draw_rect(Rect2(feet + Vector2(x - run + 1.0, float(row)), Vector2(run, 1.0)), colour)


static func _ellipse_x(size: Vector2, row: int) -> float:
	var y: float = float(row)
	return roundf(size.x * sqrt(maxf(1.0 - (y * y) / (size.y * size.y), 0.0)))


## The pillar of light standing on `feet` for `tier` at `clock`, `share` of its height up (0 to 1, a
## stage's), with its motes rising up it; at least `least` cells tall (a chest's: CHEST_PILLAR_CELLS).
static func draw_pillar(canvas: CanvasItem, feet: Vector2, tier: int, clock: float, share: float, seed: int, least: float = 0.0) -> void:
	var at: int = tier_of(tier)
	var height: float = roundf(maxf(PILLAR_CELLS[at], least) * CELL * clampf(share, 0.0, 1.0))
	if height < 1.0:
		return
	var tones: PackedColorArray = ramp(at, clock)
	var outer := Color(tones[1], PILLAR_ALPHA)
	var core := Color(tones[2], PILLAR_CORE_ALPHA)
	var half: float = roundf(PILLAR_WIDTH * 0.5)
	canvas.draw_rect(Rect2(feet + Vector2(-half, -height), Vector2(PILLAR_WIDTH, height)), outer)
	canvas.draw_rect(Rect2(feet + Vector2(-1.0, -height), Vector2(2.0, height)), core)
	var motes: int = PILLAR_MOTES[at]
	for mote in motes:
		# Each rises up the pillar on its own clock; the fabled's spiral round it by whole pixels.
		var rise: float = fposmod(clock * 18.0 + float(mote * 37 + seed * 11), height)
		var side: float = roundf(sin(clock * 3.0 + float(mote) * 1.7) * (half + 1.0)) if at == FABLED else float((mote % 3) - 1) * 2.0
		canvas.draw_rect(Rect2(feet + Vector2(side, -rise).round(), Vector2.ONE), tones[2])


## The burst round `feet` for `tier`, `seconds` after it landed (nothing once over).
static func draw_burst(canvas: CanvasItem, feet: Vector2, tier: int, clock: float, seconds: float) -> void:
	var at: int = tier_of(tier)
	var motes: int = BURST_MOTES[at]
	if motes <= 0 or seconds < 0.0:
		return
	var stage: int = floori(seconds / (STAGE_SECONDS * 1.5))
	if stage >= BURST_STAGES:
		return
	var tones: PackedColorArray = ramp(at, clock)
	var reach: float = BURST_REACH[at] * float(stage + 1) / float(BURST_STAGES)
	var colour: Color = tones[2] if stage < 2 else (tones[1] if stage < 4 else tones[0])
	var size := Vector2.ONE * (2.0 if stage < 2 and at >= VERY_RARE else 1.0)
	for mote in motes:
		var way: Vector2 = Vector2.from_angle(TAU * float(mote) / float(motes))
		canvas.draw_rect(Rect2((feet + way * Vector2(reach, reach * 0.6) - Vector2(0.0, 4.0)).round(), size), colour)
