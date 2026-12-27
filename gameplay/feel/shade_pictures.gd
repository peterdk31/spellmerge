extends RefCounted
## The shapes that things' long shades are thrown in (`CastShade.art`), each once, side by side on one page
## (core/display/room_shade.gdshaderinc reads it; a body's shape is drawn anew, shade_rows.gd). A shape is its
## picture's own pixels (`ArtPixels.image_of`: from memory for what is on a shared page), cut to those that show.
## Kept as long as the game runs: there are as many as there are kinds of things that cast one. View only.

const RoomsScript := preload("res://gameplay/feel/shade_rooms.gd")
const PAGE_LEAST: int = 256
const PAGE_SIDE: int = 1024
const GAP: int = 1


## A shape on the page.
class Shape:
	extends RefCounted
	## Its place on the page (px).
	var on_page: Rect2i = Rect2i()
	## How wide it is in the world, and its left side from its thing's foot.
	var width: float = 0.0
	var left: float = 0.0


var page: Image = null
var upload: TextureUpload = TextureUpload.new()
var _pixels: PackedByteArray = PackedByteArray()
var _packer: PagePacker = PagePacker.new(PAGE_SIDE, GAP)
## By picture and the part of it (null: it shows nothing, or there is no room for it).
var _shapes: Dictionary[Array, Shape] = {}


## The page's pixels (LA8): its image's own array while it holds as it is.
func pixels() -> PackedByteArray:
	return _pixels


## The shape of `art`'s `region` (none: all of it), the bottom middle of which is the thing's foot. Null: none.
func shape_of(art: Texture2D, region: Rect2i) -> Shape:
	var source: Texture2D = TexturePage.source_of(art)
	var key: Array = [source, region]
	if not _shapes.has(key):
		_shapes[key] = _put(source, region)
	return _shapes[key]


func _put(art: Texture2D, region: Rect2i) -> Shape:
	var image: Image = ArtPixels.image_of(art)
	if image == null:
		return null
	var part: Rect2i = region if region.has_area() else Rect2i(Vector2i.ZERO, image.get_size())
	var picture: Image = image.get_region(part)
	picture.clear_mipmaps()
	if picture.get_format() != Image.FORMAT_LA8:
		picture.convert(Image.FORMAT_LA8)
	var used: Rect2i = picture.get_used_rect()
	if not used.has_area():
		return null
	var spot: Vector3i = _packer.place(used.size)
	if spot.x != 0:
		push_warning("shade_pictures: no room left for %s" % art.resource_path)
		return null
	var shape := Shape.new()
	shape.on_page = Rect2i(Vector2i(spot.y, spot.z), used.size)
	var detail: float = float(ArtDetail.of(art))
	shape.width = float(used.size.x) / detail
	shape.left = (float(used.position.x) - float(part.size.x) * 0.5) / detail
	page = RoomsScript.grown(page, Vector2i(PAGE_SIDE, _packer.height_of(0)), PAGE_LEAST, Image.FORMAT_LA8)
	page.blit_rect(picture, used, shape.on_page.position)
	upload.hand(page)
	_pixels = page.get_data()
	return shape
