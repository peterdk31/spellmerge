class_name EliteLook
extends ActorLook
## An elite's outline (connected biomes CB11, decision 24, docs/milestones/connected-biomes.md): a ring
## of whole pixels round its body sprite (the node named "Sprite") in the void's light, on every clear
## pixel beside an opaque one, so an elite reads at a glance in a crowd. The actor adds one itself
## when it is an elite (`Actor.elite_card`, `_apply_data`), as it adds a boss's presence.
##
## **A layered body** (`BodyPart`s under its `Sprite`) has a ring a part, all of them behind the body: what
## shows is the ring of its whole outline, however its parts turn.
##
## **Smooth** (docs/STYLE.md): it comes in by stages once the body has spawned in, at FPS: the
## pixels under the body, then those beside it, then the ring whole (3 frames); while the body is
## still spawning in, or lies in wait, none. A ring follows its sprite's place, turn, frame, flip and offset (its hop),
## worked out once a texture frame (`_rings`, shared by every elite) and redrawn only when what it
## shows changed. View only, as every look; it allocates nothing a step.

## The ring's colour: the void's light (docs/STYLE.md; no player's or Blight's).
const COLOUR: Color = Color("e08ad8")
## Frames a second it comes in at, and its stages (0 none ... STAGES whole).
const FPS: float = 12.0
const STAGES: int = 3

## Not state, as every look: the ring of each texture frame, by its key (shared by every elite).
static var _rings: Dictionary = {}

var _stage: int = 0
var _stage_time: float = 0.0
## A ring for the body's sprite, or for each part of a layered body.
var _worn: Array[Ring] = []


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Behind the body: a part's ring never shows on the part before it.
	show_behind_parent = true
	for ring in _worn:
		ring.queue_free()
	_worn.clear()
	var sprite := owner_actor.get_node_or_null(^"Sprite") as Sprite2D
	if sprite == null:
		return
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(sprite, parts)
	if parts.is_empty():
		_wear(sprite)
	for part in parts:
		# Not what it holds out before it: that is drawn in hundreds of frames, each a ring to work out.
		# Nor what is there in some moments only (what it lay in wait as).
		if part.stands() and not (part is TurnedPart):
			_wear(part)


## What is drawn over the body for a while, one drawing (a sheep's: `sheep_look.gd`): its sprites have the ring too.
func ring_over(sprites: Array[Sprite2D]) -> void:
	for sprite in sprites:
		_wear(sprite)


func ring_off(sprites: Array[Sprite2D]) -> void:
	for at in range(_worn.size() - 1, -1, -1):
		if sprites.has(_worn[at].sprite):
			_worn[at].queue_free()
			_worn.remove_at(at)


func _wear(sprite: Sprite2D) -> void:
	var ring := Ring.new(sprite)
	_worn.append(ring)
	add_child(ring)


## After a snapshot: drawn as it stands (whole once the body is in), never played in again.
func sync() -> void:
	_stage = STAGES if actor != null and not _hides() else 0
	for ring in _worn:
		ring.drawn_texture = 0


## The stage it is drawn at (0 none ... STAGES whole; for tests).
func stage() -> int:
	return _stage


## How many pixels its rings have whole (for tests).
func ring_size() -> int:
	var count: int = 0
	for ring in _worn:
		count += ring.pixels.size()
	return count


## Its rings, one a sprite (for tests).
func rings() -> Array[Ring]:
	return _worn


func step(delta: float) -> void:
	if actor == null or _worn.is_empty():
		return
	if _hides():
		_stage = 0
		_stage_time = 0.0
	elif _stage < STAGES:
		_stage_time += delta
		while _stage < STAGES and _stage_time >= 1.0 / FPS:
			_stage_time -= 1.0 / FPS
			_stage += 1
		if _stage == 0:
			_stage = 1
	follow()


## Its rings where their sprites are now.
func follow() -> void:
	var to_body: Transform2D = global_transform.affine_inverse()
	for ring in _worn:
		_follow(ring, to_body)


## Whether it shows no ring yet: its body spawns in, or lies in wait, where a ring would tell it.
func _hides() -> bool:
	return seen.is_spawning() or seen.is_lying()


## `ring` where its sprite is drawn now (`to_body`: the world to this look), and its pixels when the
## sprite's frame is another.
func _follow(ring: Ring, to_body: Transform2D) -> void:
	var sprite: Sprite2D = ring.sprite
	var shown: bool = _stage > 0 and sprite.texture != null and sprite.is_visible_in_tree()
	if ring.visible != shown:
		ring.visible = shown
	if sprite.texture == null:
		return
	var place: Transform2D = to_body * sprite.global_transform
	if ring.transform != place:
		ring.transform = place
	if ring.modulate.a != sprite.self_modulate.a:
		ring.modulate.a = sprite.self_modulate.a
	var frame: Rect2 = _frame_rect(sprite)
	var texture: int = sprite.texture.get_instance_id()
	if texture != ring.drawn_texture or frame != ring.drawn_frame:
		# Only as the frame changes (a key made then, never each step).
		var found: Array = _ring_of("%d|%s" % [texture, frame], sprite.texture, frame)
		ring.pixels = found[0]
		ring.stages = found[1]
		ring.drawn_texture = texture
		ring.drawn_frame = frame
		ring.queue_redraw()
	var corner: Vector2 = sprite.offset - (frame.size * 0.5 if sprite.centered else Vector2.ZERO)
	if corner != ring.corner or sprite.flip_h != ring.flipped or _stage != ring.stage:
		ring.corner = corner
		ring.flipped = sprite.flip_h
		ring.stage = _stage
		ring.queue_redraw()


## The sprite's frame now, in its texture's pixels.
static func _frame_rect(sprite: Sprite2D) -> Rect2:
	var whole: Rect2 = sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO, sprite.texture.get_size())
	var cells := Vector2(maxi(sprite.hframes, 1), maxi(sprite.vframes, 1))
	var size: Vector2 = (whole.size / cells).floor()
	return Rect2(whole.position + Vector2(sprite.frame_coords) * size, size)


## The ring of the texture frame `frame` (worked out once, then shared): [each clear pixel beside an
## opaque one, in the frame's pixels; the stage before which it is not drawn, by the same index (0
## under the body, 1 beside it, 2 above it)].
static func _ring_of(key: String, texture: Texture2D, frame: Rect2) -> Array:
	if _rings.has(key):
		return _rings[key]
	var ring := PackedVector2Array()
	var stages := PackedByteArray()
	# Its own art's pixels, not a whole shared page's (core/base/texture_page.gd: the same pixels).
	var image: Image = ArtPixels.image_of(texture)
	if image != null:
		var w: int = int(frame.size.x)
		var h: int = int(frame.size.y)
		var left: int = int(frame.position.x)
		var top: int = int(frame.position.y)
		for y in range(-1, h + 1):
			for x in range(-1, w + 1):
				if _opaque(image, left, top, w, h, x, y):
					continue
				var side: int = -1
				if _opaque(image, left, top, w, h, x, y - 1):
					side = 0
				elif _opaque(image, left, top, w, h, x - 1, y) or _opaque(image, left, top, w, h, x + 1, y):
					side = 1
				elif _opaque(image, left, top, w, h, x, y + 1):
					side = 2
				if side >= 0:
					ring.append(Vector2(x, y))
					stages.append(side)
	_rings[key] = [ring, stages]
	return _rings[key]


static func _opaque(image: Image, left: int, top: int, w: int, h: int, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	return image.get_pixel(left + x, top + y).a > 0.5


## One sprite's ring, drawn in the sprite's own art pixels at its place.
class Ring:
	extends Node2D

	const VIEW_ONLY: bool = true

	## The sprite it goes round.
	var sprite: Sprite2D = null
	## What it shows (to redraw only on a change): the clear pixels beside opaque ones, the stage each
	## waits for, the sprite's frame, the frame's corner, its flip and the stage.
	var pixels: PackedVector2Array = PackedVector2Array()
	var stages: PackedByteArray = PackedByteArray()
	var drawn_texture: int = 0
	var drawn_frame: Rect2 = Rect2()
	var corner: Vector2 = Vector2.INF
	var flipped: bool = false
	var stage: int = 0

	func _init(of: Sprite2D) -> void:
		sprite = of

	func _draw() -> void:
		for at in pixels.size():
			# Coming in: the pixels under the body first (stage 1), then beside it (2), then all (3).
			if int(stages[at]) >= stage:
				continue
			var pixel: Vector2 = pixels[at]
			if flipped:
				pixel.x = drawn_frame.size.x - 1.0 - pixel.x
			draw_rect(Rect2(corner + pixel, Vector2.ONE), COLOUR)
