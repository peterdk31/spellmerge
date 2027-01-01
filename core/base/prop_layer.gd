@tool
class_name PropLayer
extends Resource
## One layer of a prop's art in a state (props W7, docs/milestones/props.md, "W7: the look"): a
## sprite, where it stands on the prop's feet, and the motes it gives off. A row of
## `PropStateLook.layers`. View only: nothing in the game reads it. It has no `id`, so the registry
## never takes it for content.
##
## Its picture's bottom middle stands on the prop's feet, moved by `offset`; whole pixels. A
## picture named `<name>@2x` is drawn at 2x detail, at half its pixels (`ArtDetail`), so it stands
## as big as its 1x art did. Its frames, when it has several, are side by side, played `fps` a
## second on the view's clock from when its state's look is shown, and round again from
## `loop_from`: from the first (0, the default) a loop; from a later one, the frames before it play
## once as the state is entered (the frames between the last look and this one, docs/STYLE.md
## "Smooth") and the rest loop; from the last, the strip plays once and holds its last frame (a
## crumble ending in rubble).
##
## How it moves between and over its frames (docs/STYLE.md, "Smooth"; view only, as the rest): `blend`
## cross-fades each frame into the next over the end of its time, so a strip flows rather than
## steps, and `sway`, `bob` and `pulse` move a layer on the look's clock, one eased round (a sine)
## every `motion_seconds`: a flame leaning, water bobbing, a glow breathing. Each stays crisp: a
## frame is whole pixels, only how see-through it is and where it stands change.

## The picture (`.svg` or `.png`, palette colours; `tools/prop_art.py` draws the props' at 2x, and
## `tools/pixel_grid.py` writes one from a grid, such as a mote mask).
@export var texture: Texture2D = null
## The same strip in other drawings, each as big as `texture` with as many frames: a prop shows one of
## them all its life, picked by where it stands (`drawing_at`), so two of a kind side by side seldom
## look alike. Every state's layer lists its drawings in the same order. An empty place among them: a prop
## that picks it goes without this layer (a pillar no roots grow down). Empty: `texture` alone.
@export var others: Array[Texture2D] = []
## Where its bottom middle stands from the prop's feet, in pixels.
@export var offset: Vector2 = Vector2.ZERO
## Its frames side by side in `texture`, and how many a second play (0: the first only).
@export_range(1, 32) var frames: int = 1
@export_range(0.0, 30.0, 0.5) var fps: float = 0.0
## The frame its strip runs round again from once it has played (above): 0 loops the whole strip,
## its last frame plays the strip once and holds there.
@export_range(0, 31) var loop_from: int = 0
## True: a loop that starts part of the way in, by where the prop stands, so two of a kind seldom move
## in step (a lantern's flame). Only what is drawn: nothing in the simulation reads it.
@export var starts_by_place: bool = false
## Where it is drawn (`Drawn`): among the bodies, over them, on the floor, or not at all.
@export var drawn: Drawn = Drawn.AMONG_BODIES
## The share of each frame's time, at its end, over which it cross-fades into the frame after it
## (0: each frame shown whole, a step; 1: always on the way to the next). None into a held last frame.
@export_range(0.0, 1.0, 0.05) var blend: float = 0.0
## Its idle motion: how far it leans each way round its bottom middle (degrees), how far it rises and
## sinks (pixels), how much of it fades at the low of each breath (0 to 1), the time of one round
## (s) and how far into a round it starts (0 to 1), so two layers can move out of step.
@export_range(0.0, 15.0, 0.25) var sway: float = 0.0
@export_range(0.0, 4.0, 0.25) var bob: float = 0.0
@export_range(0.0, 1.0, 0.05) var pulse: float = 0.0
@export_range(0.1, 10.0, 0.05) var motion_seconds: float = 2.0
@export_range(0.0, 1.0, 0.05) var motion_phase: float = 0.0

## Quiet water: its frames stand still while the effects' row holds the floor's calm liquids still (Low; `waters_move`).
@export var calm: bool = false
## Whether the layers of quiet water play: the view's, set by Feel from the effects' row (`EffectsQuality.floor_shimmer`).
## Every fire on a prop (`burns`) hears it at once, as a global uniform (project.godot): dangerous, it plays on in slower
## frames.
static var waters_move: bool = true:
	set(value):
		waters_move = value
		RenderingServer.global_shader_parameter_set(&"waters_move", value)

## True: it is part of the body's own picture (the first layer's; a pillar's roots), so it flashes and
## squashes with it as it is hit. It has no motion of its own and lies among the bodies.
@export var on_body: bool = false

## A sweeping body's doing (`BodySweep`, gameplay/actor): how high it hops (pixels) as one comes down hard
## on the floor near it, or anywhere while it pounds the floor through a change of phase; and whether it is
## seen only as far as one in the room burns (embers glowing in a dust heap).
@export_range(0.0, 8.0, 0.25) var stirs: float = 0.0
## How far a gust through its room (`Gusts`, gameplay/actor) rocks it, degrees at the most: a candle, a heap of paper.
## Only a layer of a look that moves (`is_animated`, an idle motion) feels one.
@export_range(0.0, 30.0, 0.5) var blown: float = 0.0
## How far a breath drawn in its room (`Gusts.draw_in`) leans it toward who draws it, degrees at the most: a flame.
@export_range(0.0, 60.0, 0.5) var indrawn: float = 0.0
@export var smoulders: bool = false
## How high it burns (0: it is drawn as painted; `CoverState.flames`' scale). Its picture is then never drawn: it is what
## feeds the fire, the burning ground's own, which stands on all of it and climbs from its foot as the look's `fade`
## brings it in (`PropLook`).
@export_range(0.0, 1.0, 0.05) var burns: float = 0.0

## Where a layer is drawn: AMONG_BODIES (a barrel), OVER_BODIES (a tall prop's top: a wizard behind
## it is hidden by it), ON_FLOOR (under every body and the floor's marks, as the room's floor is: a
## slab walked on, the hub's teleporter stone), HIDDEN (not drawn: only its motes read it, a mask of
## mote points, `tools/pixel_grid.py`'s `_motes.svg`).
enum Drawn { AMONG_BODIES, OVER_BODIES, ON_FLOOR, HIDDEN }
## What it gives off (`MoteSource`): a mask reads this layer's lit pixels; any other source's
## places are from the prop's feet.
@export var motes: Array[MoteSource] = []


## True when one of its mote sources reads it as a mask.
func has_mask() -> bool:
	for source in motes:
		if source != null and source.from == MoteSource.From.MASK:
			return true
	return false


## The size of one frame in the world (zero with no picture): its art pixels over its art's detail
## (`ArtDetail`: a `<name>@2x` picture has two a world unit, so a 48 x 64 frame at 2x stands 24 x 32).
func frame_size() -> Vector2i:
	return frame_px() / ArtDetail.of(texture)


## The size of one frame in its picture's own pixels (zero with no picture).
func frame_px() -> Vector2i:
	if texture == null:
		return Vector2i.ZERO
	return Vector2i(texture.get_width() / maxi(frames, 1), texture.get_height())


## How far into a frame a clock may fall short and still be on it (float rounding).
const FRAME_SLACK: float = 0.0001


## True when it plays its frames (several, and a speed).
func is_animated() -> bool:
	return frames > 1 and fps > 0.0


## The frame shown `seconds` after its look was shown: the strip once, then round from `loop_from`.
func frame_at(seconds: float) -> int:
	if not is_animated():
		return 0
	# A hair of slack, so a clock set to a frame's start (`settle_seconds`) is on that frame.
	var played: int = floori(maxf(seconds, 0.0) * fps + FRAME_SLACK)
	if played < frames:
		return played
	var start: int = clampi(loop_from, 0, frames - 1)
	return start + (played - frames) % (frames - start)


## The frame cross-faded in over `frame_at(seconds)`, and how far (0 to 1, eased): the next of the
## strip as it plays (round to `loop_from` at its end), none (-1, 0) with no `blend`, into a held last
## frame or while it holds there.
func blend_at(seconds: float) -> Vector2:
	if blend <= 0.0 or not is_animated():
		return Vector2(-1.0, 0.0)
	var t: float = maxf(seconds, 0.0) * fps + FRAME_SLACK
	var played: int = floori(t)
	var frame: int = frame_at(seconds)
	var next: int = frame + 1
	if next >= frames:
		var start: int = clampi(loop_from, 0, frames - 1)
		if start == frames - 1:
			# Played once and held: nothing comes after its last frame.
			return Vector2(-1.0, 0.0)
		next = start
	var into: float = clampf((t - float(played) - (1.0 - blend)) / blend, 0.0, 1.0)
	return Vector2(float(next), smoothstep(0.0, 1.0, into))


## True when it moves on its own (`sway`, `bob` or `pulse`) or by a sweeping body (`stirs`, `smoulders`), and
## is drawn.
func is_moving() -> bool:
	return drawn != Drawn.HIDDEN and (sway > 0.0 or bob > 0.0 or pulse > 0.0 or stirs > 0.0 or smoulders)


## Its idle motion `seconds` into its look: [lean (radians), rise (pixels, up), see-through share
## kept (1: whole)], one eased round every `motion_seconds`. None ([0, 0, 1]) when it does not move.
func motion_at(seconds: float) -> Vector3:
	if not is_moving():
		return Vector3(0.0, 0.0, 1.0)
	var round_at: float = TAU * (maxf(seconds, 0.0) / maxf(motion_seconds, 0.1) + motion_phase)
	var wave: float = sin(round_at)
	return Vector3(deg_to_rad(sway) * wave, bob * sin(round_at + PI * 0.5), 1.0 - pulse * (0.5 - 0.5 * cos(round_at)))


## The frame it comes to rest on: the first of a still layer or a loop, the first of its loop when
## frames before it play once, the last of a strip played once (`loop_from` its last frame). What a
## look shown with no change (`PropLook.sync`, a snapshot's state given back) and a room's stand-in
## show.
func rest_frame() -> int:
	return clampi(loop_from, 0, frames - 1) if is_animated() else 0


## When, on its look's clock, it comes to `rest_frame` (0: at once).
func settle_seconds() -> float:
	return float(rest_frame()) / fps if is_animated() else 0.0


## Where its picture's middle is drawn from the prop's feet: its bottom middle on the feet moved
## by `offset`, an odd side's half pixel kept so the art lies on whole pixels. What `PropLook` draws
## and a prop's stand-in in a room scene shows (W8a).
func drawn_at() -> Vector2:
	var size: Vector2i = frame_size()
	return offset + Vector2(0.0, -float(size.y / 2)) + Vector2(size.x % 2, size.y % 2) * 0.5


## `sprite` showing this layer as the game shows it at rest (`rest_frame`, where `drawn_at` puts it
## and its idle motion starts, at `z_index`, hidden when `HIDDEN`): what a prop's look (`PropLook`)
## and its stand-in in a room's scene (the editor's, tools/prop_stand_in.gd) both draw with, so the
## editor shows what the game draws. `place`: where it stands (its shared page, `TexturePage`).
func dress(sprite: Sprite2D, place: StringName = TexturePage.ANYWHERE) -> void:
	# From the shared pages when it is on them (the same pixels; bodies of any kind batch), unless the
	# sprite draws with a material of its own or its parent's (a shader may read its UVs).
	var plain: bool = sprite.material == null and not sprite.use_parent_material
	sprite.texture = TexturePage.shared_of(texture, place) if plain else texture
	sprite.hframes = maxi(frames, 1)
	sprite.frame = rest_frame()
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# At its size in the world: a 2x picture at half its pixels (ArtDetail).
	ArtDetail.fit(sprite)
	# The node on whole pixels (a hit squashes round it); an odd side's half pixel in its offset,
	# which is in the picture's own pixels.
	var at: Vector2 = drawn_at()
	sprite.position = at.floor()
	sprite.offset = ArtDetail.to_art(texture, at - at.floor())
	sprite.z_index = z_index()
	sprite.visible = drawn != Drawn.HIDDEN
	# Where its idle motion starts, as the game first draws it (a room's stand-in shows the same).
	lean(sprite, motion_at(0.0))


## Leans and raises `sprite`, dressed as `dress` does, by `motion` (`motion_at`): round its bottom
## middle (on the feet, moved by its offset), and risen. Nothing when it neither moves nor is `indrawn`.
func lean(sprite: Sprite2D, motion: Vector3) -> void:
	if not is_moving() and indrawn <= 0.0:
		return
	var rest: Vector2 = drawn_at().floor()
	sprite.rotation = motion.x
	sprite.position = offset + (rest - offset).rotated(motion.x) + Vector2(0.0, -motion.y)


## How far apart two props must stand to be drawn unalike: a share of a round a pixel along x and along y.
## Two places half a round apart always differ, whatever the room's own place in the world; these numbers
## come nearest to that between the neighbours of the rooms' pillars and jars (docs/milestones/crypt-looks.md).
const DRAWING_ALONG: Vector2 = Vector2(0.161, 0.122)


## The drawing a prop standing at `place` shows: `texture`, or one of its `others` (null: it goes without).
func drawing_at(place: Vector2) -> Texture2D:
	return pick_at(texture, others, place)


## Which of `first` and `more` a prop standing at `place` has: every such row of pictures as long picks alike.
static func pick_at(first: Texture2D, more: Array[Texture2D], place: Vector2) -> Texture2D:
	var count: int = more.size() + 1
	var pick: int = mini(floori(fposmod(place.dot(DRAWING_ALONG), 1.0) * float(count)), count - 1)
	return more[pick - 1] if pick > 0 else first


## `sprite`, dressed as `dress` does, showing the drawing of a prop standing at `stands` instead of the first,
## from the shared page of `page`.
func redraw(sprite: Sprite2D, stands: Vector2, page: StringName = TexturePage.ANYWHERE) -> void:
	if not others.is_empty():
		var drawing: Texture2D = drawing_at(stands)
		sprite.texture = TexturePage.shared_of(drawing, page) if sprite.material == null and not sprite.use_parent_material else drawing


## The z its picture is drawn at, from its `drawn` (hidden: as among the bodies); one that `smoulders` is
## light itself, over the room's dark.
func z_index() -> int:
	if smoulders:
		return RoomBase.LIT_Z
	match drawn:
		Drawn.OVER_BODIES:
			return 1
		Drawn.ON_FLOOR:
			# As the room's floor: under every body and the floor's marks.
			return RoomBase.FLOOR_Z
	return 0


## What is wrong with it, one line each after `owner` (empty when nothing is).
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	if texture == null:
		found.append("%s has no texture." % owner)
	elif texture.get_width() % maxi(frames, 1) != 0:
		found.append("%s: its %d px are not %d frames of a width." % [owner, texture.get_width(), frames])
	elif ArtDetail.of(texture) > 1 and (frame_px().x % ArtDetail.of(texture) != 0 or frame_px().y % ArtDetail.of(texture) != 0):
		found.append("%s: its %s px frames at %dx detail are not whole world units." % [owner, frame_px(), ArtDetail.of(texture)])
	for other in others:
		if other == null:
			continue
		if texture == null or other.get_size() != texture.get_size() or ArtDetail.of(other) != ArtDetail.of(texture):
			found.append("%s: each of its others is empty or a picture as big as its texture." % owner)
	if frames < 1:
		found.append("%s: frames is %d; at least 1." % [owner, frames])
	if fps < 0.0:
		found.append("%s: fps is %s; 0 or more." % [owner, fps])
	if loop_from < 0 or (loop_from > 0 and loop_from >= maxi(frames, 1)):
		found.append("%s: loop_from is %d; a frame of its %d (0 loops them all)." % [owner, loop_from, frames])
	if blend < 0.0 or blend > 1.0 or pulse < 0.0 or pulse > 1.0 or sway < 0.0 or bob < 0.0 or motion_seconds <= 0.0:
		found.append("%s: blend and pulse are 0 to 1, sway and bob 0 or more, motion_seconds above 0 (%s, %s, %s, %s, %s)." % [owner, blend, pulse, sway, bob, motion_seconds])
	if on_body and (is_moving() or drawn != Drawn.AMONG_BODIES):
		found.append("%s: a layer on the body does not move by itself and is drawn among the bodies." % owner)
	if burns > 0.0 and (on_body or smoulders or frames > 1 or texture != null and ArtDetail.of(texture) != 2):
		found.append("%s: a layer that burns is one still picture at 2x detail, not on the body, and does not smoulder." % owner)
	if offset != offset.round():
		found.append("%s: offset %s is not whole pixels." % [owner, offset])
	for i in motes.size():
		if motes[i] == null:
			found.append("%s: mote source %d is empty." % [owner, i])
			continue
		for line: String in motes[i].problems(texture != null):
			found.append("%s: mote source %d: %s" % [owner, i, line])
	return found
