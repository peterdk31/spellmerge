extends RefCounted
## TRIAL: the outline a body throws as its long shade (shade_field.gd), put together once a kind from its own sprites
## as they stand, on the shades' page of shapes; and how high it is. View only.

const PicturesScript := preload("res://gameplay/feel/shade_pictures.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
## Art pixels a world pixel.
const DETAIL: float = 2.0
const MOST: int = 320


class Outline:
	extends RefCounted
	var shape: PicturesScript.Shape = null
	var high: float = 1.0


var _pictures: PicturesScript = null
var _known: Dictionary[int, Outline] = {}
## By a body's instance id: its main sprite (kept, so a frame asks for no node).
var _main: Dictionary[int, Sprite2D] = {}


func _init(pictures: PicturesScript) -> void:
	_pictures = pictures


## The outline of `body` (null: it shows nothing).
func of(body: Actor) -> Outline:
	# One a kind and a frame of its sheet: a wizard's staff turns in sixteen drawings, and its shade with it.
	var node: int = body.get_instance_id()
	if not _main.has(node):
		_main[node] = body.get_node_or_null(^"Sprite") as Sprite2D
	var main: Variant = _main[node]
	var key: int = hash(body.data.id) if body.data != null else 0
	if is_instance_valid(main) and (main as Sprite2D).texture != null:
		key = hash([key, (main as Sprite2D).texture.get_rid(), (main as Sprite2D).frame])
	if not _known.has(key):
		_known[key] = _made(body)
	return _known[key]


func _made(body: Actor) -> Outline:
	var sprites: Array[Sprite2D] = []
	_gather(body, 0, sprites)
	var places: Array[Transform2D] = []
	var images: Array[Image] = []
	var parts: Array[Rect2i] = []
	var box := Rect2()
	var back: Transform2D = body.global_transform.affine_inverse()
	for sprite: Sprite2D in sprites:
		var image: Image = ArtPixels.image_of(sprite.texture)
		if image == null:
			continue
		var place: Transform2D = back * sprite.global_transform
		var drawn: Rect2 = place * sprite.get_rect()
		box = drawn if images.is_empty() else box.merge(drawn)
		places.append(place)
		images.append(image)
		parts.append(ArtPixels.frame_of(sprite))
	if images.is_empty():
		return null
	# Nothing under its feet.
	box = box.intersection(Rect2(-MOST * 0.25, -MOST * 0.5, MOST * 0.5, MOST * 0.5))
	var size := Vector2i((box.size * DETAIL).ceil())
	var whole := Image.create_empty(maxi(size.x, 1), maxi(size.y, 1), false, Image.FORMAT_RGBA8)
	for k in images.size():
		var into: Transform2D = places[k].affine_inverse()
		var local: Rect2 = sprites[k].get_rect()
		var part: Rect2i = parts[k]
		for y in size.y:
			for x in size.x:
				var p: Vector2 = into * (box.position + (Vector2(x, y) + Vector2.ONE * 0.5) / DETAIL)
				if not local.has_point(p):
					continue
				var uv: Vector2 = (p - local.position) / local.size
				if sprites[k].flip_h:
					uv.x = 1.0 - uv.x
				var texel: Vector2i = part.position + Vector2i(uv * Vector2(part.size))
				if texel.x < images[k].get_width() and texel.y < images[k].get_height() and images[k].get_pixelv(texel).a >= 0.5:
					whole.set_pixel(x, y, Color.WHITE)
	var used: Rect2i = whole.get_used_rect()
	if not used.has_area():
		return null
	var out := Outline.new()
	# From its top down to the floor it stands on: what is held off the floor throws its shade off its foot.
	var floor_row: int = roundi(-box.position.y * DETAIL)
	var tall: int = maxi(floor_row - used.position.y, 4)
	var cut := Image.create_empty(used.size.x, tall, false, Image.FORMAT_RGBA8)
	cut.blit_rect(whole, Rect2i(used.position, Vector2i(used.size.x, mini(used.size.y, tall))), Vector2i.ZERO)
	out.shape = _pictures.put_own(cut, float(used.size.x) / DETAIL, box.position.x + float(used.position.x) / DETAIL)
	out.high = maxf(-(box.position.y + float(used.position.y) / DETAIL), 4.0)
	return out if out.shape != null else null


func _gather(node: Node, z: int, into: Array[Sprite2D]) -> void:
	for child: Node in node.get_children():
		var item := child as Node2D
		if item == null:
			_gather(child, z, into)
			continue
		var own: int = item.z_index + (z if item.z_as_relative else 0)
		if not item.visible or own < 0 or own >= RoomBase.LIT_Z or item.is_in_group(LightSpot.DRAWN_SHADOW) or item.is_in_group(LightSpot.PAINTED) or item is Face:
			continue
		var sprite := item as Sprite2D
		# A shroud of light throws none; the staff in it does.
		if sprite != null and sprite.texture != null and not item is SpiritBody:
			into.append(sprite)
		_gather(item, own, into)
