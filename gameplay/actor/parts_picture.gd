class_name PartsPicture
extends RefCounted
## One picture of a body in loose parts (docs/milestones/enemy-looks.md), for what copies a body as one
## sprite: a totem's and a stand-in's staff (`CopyLook`). Its parts as they rest, laid over each other in
## the order they are drawn, in the middle of a square: a sprite of it stands where the body's own `Sprite`
## does. What only grows with a wind-up, and what it holds out before it (`TurnedPart`), is left out. Laid
## once a kind of body and kept.

## The square's side (art pixels at 2x detail: 48 world units each way from the `Sprite`).
const SIDE: int = 192

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The pictures laid, by the source art of the body's first part.
static var _pictures: Dictionary[Texture2D, Texture2D] = {}


## The picture of the parts under `sprite` (null: it has none).
static func of(sprite: Sprite2D) -> Texture2D:
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(sprite, parts)
	if parts.is_empty() or parts[0].texture == null:
		return null
	var key: Texture2D = TexturePage.source_of(parts[0].texture)
	if not _pictures.has(key):
		# A body no look has set up yet has taken no rest; the picture is kept, so it must not be laid without.
		for part in parts:
			part.take_rest()
		var square := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		_lay(sprite, Transform2D(0.0, Vector2.ONE * float(ArtDetail.DETAIL), 0.0, Vector2.ONE * SIDE * 0.5), square)
		_pictures[key] = ArtDetail.mark(ImageTexture.create_from_image(square), ArtDetail.DETAIL)
	return _pictures[key]


## The parts under `node`, `to_square` being its place in the square, laid on it (their turns at rest
## are none: a part's art is drawn as it stands).
static func _lay(node: Node, to_square: Transform2D, square: Image) -> void:
	for child in node.get_children():
		var part := child as BodyPart
		if part == null or part.texture == null or part is TurnedPart or (part is StaffPart and (part as StaffPart).grows):
			continue
		var place: Transform2D = to_square * Transform2D(0.0, part.rest_scale, 0.0, part.rest_position)
		var art: Image = TexturePage.source_of(part.texture).get_image()
		if art != null:
			# Its own copy: a texture may hand out the very image it keeps.
			art = art.duplicate() as Image
			if art.is_compressed():
				art.decompress()
			art.convert(Image.FORMAT_RGBA8)
			# Never turned, so its axes are its scale, and one below 0 mirrors it (a part worn on both sides).
			var stretch := Vector2(place.x.x, place.y.y)
			var size: Vector2i = Vector2i((Vector2(art.get_size()) * stretch.abs()).round()).maxi(1)
			if size != art.get_size():
				art.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
			if stretch.x < 0.0:
				art.flip_x()
			if stretch.y < 0.0:
				art.flip_y()
			var corner := Vector2i((place * part.offset - Vector2(size) * 0.5).round())
			square.blend_rect(art, Rect2i(Vector2i.ZERO, size), corner)
		_lay(part, place, square)
