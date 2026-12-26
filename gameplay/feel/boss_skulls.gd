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
## are (world pixels); its glow's size, and how bright it is at rest and what a whole blaze adds.
const SIDE: float = 14.0
const GAP: float = 4.0
const PAST: float = 10.0
const GLOW_SIDE: float = 40.0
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

static var _dark_art: ImageTexture = null
static var _lit_art: ImageTexture = null

## The room the door leaves (-1: no door), its mouth, the way out of the room.
var room: int = -1
var mouth: Rect2 = Rect2()
var way: Vector2 = Vector2.ZERO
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
## bottom at a door in a side wall).
func middle_of(skull: int) -> Vector2:
	var along := Vector2(absf(way.y), absf(way.x))
	var edge: Vector2 = mouth.get_center() + way * (mouth.size * way).length() * 0.5
	return edge + way * PAST + along * (float(skull) - float(count() - 1) * 0.5) * (SIDE + GAP)


## Every skull drawn on `canvas` in the world's pixels: the glows, then the skulls, each its dark look with
## its lit one coming in over it.
func draw_in_world(canvas: CanvasItem) -> void:
	_make_art()
	var all: float = blaze()
	var warm: Color = Palette.shades_of(&"spark")[1]
	for skull in count():
		var bright: float = light_of(skull) * GLOW_REST + maxf(flare_of(skull) * 0.7, all) * GLOW_FLARE
		if bright > 0.0:
			_draw_square(canvas, GLOW_ART, middle_of(skull), GLOW_SIDE * _grown(skull, all), Color(warm, bright))
	for skull in count():
		var side: float = SIDE * _grown(skull, all)
		var lit: float = light_of(skull)
		if lit < 1.0:
			_draw_square(canvas, _dark_art, middle_of(skull), side, Color.WHITE)
		if lit > 0.0:
			_draw_square(canvas, _lit_art, middle_of(skull), side, Color(1.0, 1.0, 1.0, lit))


func _grown(skull: int, all: float) -> float:
	return 1.0 + maxf(flare_of(skull) * FLARE_GROWS, all * BLAZE_GROWS)


static func _draw_square(canvas: CanvasItem, art: Texture2D, middle: Vector2, side: float, colour: Color) -> void:
	canvas.draw_texture_rect(art, Rect2(middle - Vector2(side, side) * 0.5, Vector2(side, side)), false, colour)


## The row drawn on a map, `door` the middle of the door's mouth on it (`canvas` pixels) and `scale` a map
## pixel's size: over the door, or past it on the way out of the room.
func draw_on_map(canvas: CanvasItem, door: Vector2, scale: int) -> void:
	var wide: int = count() * (MAP_SIDE + MAP_GAP) - MAP_GAP
	var past := Vector2(way.x * float(MAP_PAST + wide / 2), way.y * float(MAP_PAST))
	var corner: Vector2 = door + (past - Vector2(wide / 2, MAP_SIDE / 2)).round() * scale
	var unit := Vector2(scale, scale)
	canvas.draw_rect(Rect2(corner - unit, Vector2(wide + 2, MAP_SIDE + 2) * scale), Palette.OUTLINE)
	var stone: PackedColorArray = Palette.shades_of(&"stone")
	var spark: PackedColorArray = Palette.shades_of(&"spark")
	var all: float = blaze()
	for skull in count():
		var lit: float = light_of(skull)
		var flare: float = maxf(flare_of(skull), all)
		var bone: Color = stone[1].lerp(Palette.shades_of(&"bone")[1], lit).lerp(spark[2], flare)
		var eye: Color = Palette.OUTLINE.lerp(spark[0], lit).lerp(Palette.WHITE_HOT, flare)
		for y in MAP_SIDE:
			for x in MAP_SIDE:
				var pixel: String = MAP_PICTURE[y][x]
				if pixel != ".":
					canvas.draw_rect(Rect2(corner + Vector2(skull * (MAP_SIDE + MAP_GAP) + x, y) * scale, unit), eye if pixel == "+" else bone)


static func _make_art() -> void:
	if _dark_art != null:
		return
	var stone: PackedColorArray = Palette.shades_of(&"stone")
	var spark: PackedColorArray = Palette.shades_of(&"spark")
	_dark_art = _picture(stone, Palette.OUTLINE, Palette.OUTLINE)
	_lit_art = _picture(Palette.shades_of(&"bone"), spark[1], spark[2])


## The whole picture from its left half, in a material's `shades` (shadow, base, light) and its eyes' colours.
static func _picture(shades: PackedColorArray, eye: Color, core: Color) -> ImageTexture:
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
	return ImageTexture.create_from_image(image)
