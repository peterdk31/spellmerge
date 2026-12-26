extends RefCounted
## The skulls of the last place's door (the owner, 2026-12-26: "Show unlit skulls for undefeated bosses.
## Light them up when each boss is defeated"): one for each boss outside the world's last place, in the
## places' order, dark stone while its boss stands, bone with burning eyes once it has fallen. Flow tells
## the door and who is down (`last_door_shown`); how many there are is that list's length, nothing here.
##
## **As one lights** it goes from the dark look to the lit one over LIGHT_SECONDS with a small flare
## (FLARE_SECONDS: it swells and its glow brightens, eased up and down); as the last one does the door opens
## and all of them flare together once, larger (BLAZE_SECONDS). Then they stay lit over
## the open door. Told `again` (a restore, a late joiner, a world begun) they stand as they are, no flare.
##
## **Where:** in a row past the door's mouth, along it; or, where the room before the door has a place for them
## (a `Marker2D` in the group SPOT_GROUP: a wall above the door), left to right with its middle there, twice as
## large (`spot`).
##
## Two views keep one each and step it at their own pace: `mouth_looks.gd` draws them in the world over the
## door (`draw_in_world`), `party_map_view.gd` on the Y map at it (`GateMarks.skulls`, `draw_on_map`; settled
## while every map is shut). Plain data and drawing; nothing in the game reads it.

const GLOW_ART: Texture2D = preload("res://gameplay/feel/hole_glow.tres")

## Seconds a skull takes from dark to lit, its flare, and the blaze of them all as the last one lights.
const LIGHT_SECONDS: float = 0.5
const FLARE_SECONDS: float = 0.9
const BLAZE_SECONDS: float = 1.4
## How much of a flare is its rise, and how much larger a skull is at the top of its flare and of the blaze.
const RISE_SHARE: float = 0.25
const FLARE_GROWS: float = 0.15
const BLAZE_GROWS: float = 0.3
## An age past every change, and a dark skull's.
const SETTLED: float = 1000.0
const DARK: float = -1.0

## In the world: a skull's side and the gap between two, and how far past the door's mouth their middles
## are (world pixels); the same at a place of their own, from middle to middle; its glow's size in the skull's
## sides, and how bright it is at rest and what a whole blaze adds.
const SIDE: float = 14.0
const GAP: float = 4.0
const PAST: float = 10.0
const SPOT_GROUP: StringName = &"last_door_skulls"
const SPOT_SIDE: float = 28.0
const SPOT_PITCH: float = 40.0
const GLOW_SIDES: float = 2.9
const GLOW_REST: float = 0.22
const GLOW_FLARE: float = 0.5
## The picture's left half at the art's detail, mirrored to the right (`_picture`): `O` the outline, `s` the
## shadow, `b` the base, `l` the light (the base once mirrored: lit from the top left), `e` an eye, `c` its
## core, `.` none.
const HALF: PackedStringArray = [
	"......OOOOOOOO",
	"....OOllllllbb",
	"...Ollllllllbb",
	"..Olllllllbbbb",
	".Ollllllbbbbbb",
	".Olllllbbbbbbb",
	"Ollllbbbbbbbbb",
	"Olllbbbbbbbbbb",
	"Ollbbbbbbbbbbb",
	"Olbbbbbbbbbbbb",
	"OlbbOOOOObbbbb",
	"OlbOOeeeOOsbbb",
	"ObbOeecceeOsbb",
	"ObsOeecceeOsbb",
	"ObsOeeeeeeOsbb",
	".OsOOeeeeOOssO",
	".OssOOOOOOssOO",
	"..OsssOOsssbOO",
	"...OssssssbbOO",
	"....OOsssbbbbs",
	"......Osbbbbbb",
	"......ObObbObb",
	"......ObObbObb",
	"......OsObbObb",
	"......OsOssOss",
	".......OOssOss",
	".........OOOss",
	"............OO",
]
## On the map, in map pixels, and the pixels between two: `#` bone, `+` an eye.
const MAP_PICTURE: PackedStringArray = [".#####.", "#######", "#++#++#", "#++#++#", "###.###", ".#####.", ".#.#.#."]
const MAP_SIDE: int = 7
const MAP_GAP: int = 1
## How many map pixels past the door their middles are: clear of the outline round a room picked.
const MAP_PAST: int = 11

## The dark and the lit picture, as it stands past a door and twice as large.
static var _dark_art: Array[ImageTexture] = []
static var _lit_art: Array[ImageTexture] = []

## The room the door leaves (-1: no door), its mouth, the way out of the room.
var room: int = -1
var mouth: Rect2 = Rect2()
var way: Vector2 = Vector2.ZERO
## The middle of a place of their own in the room before the door (INF: none, they stand past the mouth).
var spot: Vector2 = Vector2.INF
## On the map: the rows shown of them (0 ... MAP_SIDE), rising in as the room before the door is drawn.
var map_rows: int = 0
## By skull: seconds since it lit (DARK: its boss stands); seconds since the last one lit.
var _age: PackedFloat32Array = PackedFloat32Array()
var _opened_for: float = SETTLED


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.last_door_shown, _on_last_door_shown)


func _on_last_door_shown(from: int, at: Rect2, out: Vector2, down: PackedByteArray, again: bool) -> void:
	var stands: bool = again or from != room or down.size() != _age.size()
	room = from
	mouth = at
	way = out
	_age.resize(down.size())
	var newly: bool = false
	for skull in down.size():
		if down[skull] == 0:
			_age[skull] = DARK
		elif stands:
			_age[skull] = SETTLED
		elif _age[skull] < 0.0:
			_age[skull] = 0.0
			newly = true
	if stands:
		_opened_for = SETTLED
	elif newly and not down.has(0):
		_opened_for = 0.0


## How many skulls there are.
func count() -> int:
	return _age.size()


## True while one still lights or flares.
func is_moving() -> bool:
	if _opened_for < BLAZE_SECONDS:
		return true
	for age: float in _age:
		if age >= 0.0 and age < FLARE_SECONDS:
			return true
	return false


## `seconds` on.
func step(seconds: float) -> void:
	_opened_for = minf(_opened_for + seconds, SETTLED)
	for skull in _age.size():
		if _age[skull] >= 0.0:
			_age[skull] = minf(_age[skull] + seconds, SETTLED)


## Every skull as it stands (nobody sees it change).
func settle() -> void:
	_opened_for = SETTLED
	for skull in _age.size():
		if _age[skull] >= 0.0:
			_age[skull] = SETTLED


## The map's step: `seconds` on, and a row in or out, `drawn` while its map draws the room before the door.
func step_map(seconds: float, drawn: bool) -> void:
	step(seconds)
	map_rows += signi(_map_rows_wanted(drawn) - map_rows)


func settle_map(drawn: bool) -> void:
	settle()
	map_rows = _map_rows_wanted(drawn)


func is_map_moving(drawn: bool) -> bool:
	return map_rows != _map_rows_wanted(drawn) or is_moving()


func _map_rows_wanted(drawn: bool) -> int:
	return MAP_SIDE if drawn and count() > 0 else 0


## How lit skull `skull` is (0 dark ... 1), its own flare and the blaze of them all (0 ... 1).
func light_of(skull: int) -> float:
	return smoothstep(0.0, LIGHT_SECONDS, _age[skull])


func flare_of(skull: int) -> float:
	return _flare(_age[skull], FLARE_SECONDS)


func blaze() -> float:
	return _flare(_opened_for, BLAZE_SECONDS)


## A flare `long` seconds long, `age` seconds in: eased up, then slower down (0 outside it).
static func _flare(age: float, long: float) -> float:
	return smoothstep(0.0, long * RISE_SHARE, age) * (1.0 - smoothstep(long * RISE_SHARE, long, age))


## Skull `skull`'s middle in the world: the row past the door's mouth, along it (left to right, or top to
## bottom at a door in a side wall), or left to right at their own place.
func middle_of(skull: int) -> Vector2:
	var from_middle: float = float(skull) - float(count() - 1) * 0.5
	if spot.is_finite():
		return spot + Vector2(from_middle * SPOT_PITCH, 0.0)
	var along := Vector2(absf(way.y), absf(way.x))
	var edge: Vector2 = mouth.get_center() + way * (mouth.size * way).length() * 0.5
	return edge + way * PAST + along * from_middle * (SIDE + GAP)


## Every skull drawn on `canvas` in the world's pixels: the glows, then the skulls, each its dark look with
## its lit one coming in over it.
func draw_in_world(canvas: CanvasItem) -> void:
	_make_art()
	var large: int = 1 if spot.is_finite() else 0
	var at_rest: float = SPOT_SIDE if large == 1 else SIDE
	var all: float = blaze()
	var warm: Color = Palette.shades_of(&"spark")[1]
	for skull in count():
		var bright: float = light_of(skull) * GLOW_REST + maxf(flare_of(skull) * 0.7, all) * GLOW_FLARE
		if bright > 0.0:
			_draw_square(canvas, GLOW_ART, middle_of(skull), at_rest * GLOW_SIDES * _grown(skull, all), Color(warm, bright))
	for skull in count():
		var side: float = at_rest * _grown(skull, all)
		var lit: float = light_of(skull)
		if lit < 1.0:
			_draw_square(canvas, _dark_art[large], middle_of(skull), side, Color.WHITE)
		if lit > 0.0:
			_draw_square(canvas, _lit_art[large], middle_of(skull), side, Color(1.0, 1.0, 1.0, lit))


func _grown(skull: int, all: float) -> float:
	return 1.0 + maxf(flare_of(skull) * FLARE_GROWS, all * BLAZE_GROWS)


static func _draw_square(canvas: CanvasItem, art: Texture2D, middle: Vector2, side: float, colour: Color) -> void:
	canvas.draw_texture_rect(art, Rect2(middle - Vector2(side, side) * 0.5, Vector2(side, side)), false, colour)


## The row drawn on a map, `door` the middle of the door's mouth on it (`canvas` pixels) and `scale` a map
## pixel's size: past it on the way out of the room, its `map_rows` first rows at the row's foot.
func draw_on_map(canvas: CanvasItem, door: Vector2, scale: int) -> void:
	var wide: int = count() * (MAP_SIDE + MAP_GAP) - MAP_GAP
	var past := Vector2(way.x * float(MAP_PAST + wide / 2), way.y * float(MAP_PAST))
	var corner: Vector2 = door + (past - Vector2(wide / 2, MAP_SIDE / 2)).round() * scale
	var unit := Vector2(scale, scale)
	if map_rows <= 0:
		return
	corner.y += float((MAP_SIDE - map_rows) * scale)
	canvas.draw_rect(Rect2(corner - unit, Vector2(wide + 2, map_rows + 2) * scale), Palette.OUTLINE)
	var stone: PackedColorArray = Palette.shades_of(&"stone")
	var spark: PackedColorArray = Palette.shades_of(&"spark")
	var all: float = blaze()
	for skull in count():
		var lit: float = light_of(skull)
		var flare: float = maxf(flare_of(skull), all)
		var bone: Color = stone[1].lerp(Palette.shades_of(&"bone")[1], lit).lerp(spark[2], flare)
		var eye: Color = Palette.OUTLINE.lerp(spark[0], lit).lerp(Palette.WHITE_HOT, flare)
		for y in map_rows:
			for x in MAP_SIDE:
				var pixel: String = MAP_PICTURE[y][x]
				if pixel != ".":
					canvas.draw_rect(Rect2(corner + Vector2(skull * (MAP_SIDE + MAP_GAP) + x, y) * scale, unit), eye if pixel == "+" else bone)


static func _make_art() -> void:
	if not _dark_art.is_empty():
		return
	var spark: PackedColorArray = Palette.shades_of(&"spark")
	_dark_art = _pictures(Palette.shades_of(&"stone"), Palette.OUTLINE, Palette.OUTLINE)
	_lit_art = _pictures(Palette.shades_of(&"bone"), spark[1], spark[2])


## The whole picture from its left half, in a material's `shades` (shadow, base, light) and its eyes' colours,
## and the same twice as large.
static func _pictures(shades: PackedColorArray, eye: Color, core: Color) -> Array[ImageTexture]:
	var side: int = HALF.size()
	var image: Image = Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	var colours: Dictionary[String, Color] = {"O": Palette.OUTLINE, "s": shades[0], "b": shades[1], "l": shades[2], "e": eye, "c": core}
	for y in side:
		for x in side / 2:
			var pixel: String = HALF[y][x]
			if pixel == ".":
				continue
			image.set_pixel(x, y, colours[pixel])
			image.set_pixel(side - 1 - x, y, colours["b" if pixel == "l" else pixel])
	return [ImageTexture.create_from_image(image), ImageTexture.create_from_image(_doubled(image))]


## `image` twice as large, its steps cut finer: each pixel's corner takes the colour its two sides there share,
## so the large picture has art pixels of its own and no blocks of four.
static func _doubled(image: Image) -> Image:
	var side: int = image.get_width()
	var out: Image = Image.create_empty(side * 2, side * 2, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var own: Color = image.get_pixel(x, y)
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var out_way: Vector2i = corner * 2 - Vector2i.ONE
				var beside: Color = _pixel(image, x + out_way.x, y)
				var over: Color = _pixel(image, x, y + out_way.y)
				var cut: bool = beside == over and beside != _pixel(image, x, y - out_way.y) and over != _pixel(image, x - out_way.x, y)
				out.set_pixel(x * 2 + corner.x, y * 2 + corner.y, beside if cut else own)
	return out


static func _pixel(image: Image, x: int, y: int) -> Color:
	var inside: bool = x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height()
	return image.get_pixel(x, y) if inside else Color(0.0, 0.0, 0.0, 0.0)
