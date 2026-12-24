extends Node2D
## The islands across a gap as the view draws them (docs/milestones/across-the-void.md; Flow's `Isles`):
## what each holds, where, and its stage are told by the bus (`isle_shown`); nothing in the game reads it.
##
## - **The ward** (WARDED, till the room is cleared): a ring of runes on the island's floor round what
##   lies there, breathing, with a pale light between; as the room is cleared it flares and goes over
##   WARD_SECONDS.
## - **The plate**: a round stone with a rune in it, dark under the ward, breathing once the island is
##   open, lit for good once stepped on.
## - **The bridge**: faint glyphs over the gap while the island is open, so it is plain that something
##   will be there; stepped for, a slab of stone and light runs from the island to the other side over
##   BRIDGE_SECONDS, its glyphs flaring as it passes them.
## - **What stands on it**: a shop's keeper (`IsleKind.look`; drawn only, no body), who says its line as
##   the bridge rises; the two low stones of a pedestals' island. The chests, wares and items themselves
##   are drawn by their own looks.
##
## **Each island is a canvas item of its own**, so a view that does not see it draws none of it (in one
## item for all, whose box spans the world, every view drew every island near any of them).
##
## A child of Feel, top level (world space), over the floor and under the bodies (Z). An island first told
## (a biome laid, a restore) is drawn as it stands; a change animates every frame (Smooth), and at rest
## its breath is drawn at IDLE_FPS, near a view alone, as the band gates' (`gate_band_looks.gd`).
## Allocates nothing a frame once warm.

const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Over the floor (RoomBase.FLOOR_Z) and the water (-1), under the bodies (0).
const Z: int = -1
const WARD_SECONDS: float = 0.9
const BRIDGE_SECONDS: float = 0.8
const IDLE_FPS: float = 12.0
## The ward's ring: its runes, and its radii round the gifts' middle.
const WARD_RUNES: int = 14
const WARD_RADII: Vector2 = Vector2(56.0, 40.0)
const PLATE_RADIUS: float = 9.0
## A bridge's glyphs' step along it, its seams', and its under side's depth (world pixels).
const GLYPH_STEP: float = 12.0
const SEAM: float = 16.0
## How far behind the rising bridge's front a glyph still glows from its passing.
const FLASH: float = 48.0
const UNDER: float = 4.0
const PEDESTAL: Vector2 = Vector2(18.0, 9.0)
## The keeper's line: seconds shown, faded in and out, its words' size and how far over its feet.
const LINE_SECONDS: float = 4.0
const LINE_FADE: float = 0.15
const FONT_SIZE: int = 8
const LINE_OVER: float = 54.0
## Glyphs, five by five pixels (a bit a pixel, row by row from the top left), as the islets' bridges'.
const GLYPHS: PackedInt32Array = [
	0b00100_01010_10001_01010_00100,
	0b10101_01110_00100_01110_10101,
	0b01110_10001_10101_10001_01110,
	0b00100_11111_00100_01010_10001,
]


## An island as drawn: what was told of it, and how far each look has come toward it (0 to 1).
class Look:
	extends RefCounted
	var number: int = -1
	var kind: IsleKind = null
	var stage: int = Isles.Stage.WARDED
	var area: Rect2 = Rect2()
	var middle: Vector2 = Vector2.ZERO
	var plate: Vector2 = Vector2.ZERO
	var bridge: Rect2 = Rect2()
	var opened: float = 0.0
	var risen: float = 0.0
	## Seconds its keeper's line has been said (-1: not now).
	var said: float = -1.0
	var near: bool = true
	## The item it is drawn on.
	var art: Node2D = null


var registry: RegistryScript = null
## Feel's view boxes, updated by Feel each frame before this node steps (null: every island near).
var view_boxes: ViewBoxesScript = null
var _looks: Array[Look] = []
## The item being drawn on (a look's `art`), set as each draws.
var _art: Node2D = null
var _time: float = 0.0
var _idle_step: int = -1
var _void: PackedColorArray = Palette.shades_of(&"void")
var _mana: PackedColorArray = Palette.shades_of(&"mana")
var _stone: PackedColorArray = Palette.shades_of(&"stone")
var _slab: Color = Palette.shades_of(&"stone")[0].lerp(Palette.shades_of(&"mana")[0], 0.35)
var _face: Color = Palette.shades_of(&"stone")[1].lerp(Palette.shades_of(&"mana")[0], 0.5)


func _ready() -> void:
	top_level = true
	z_index = Z


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.isle_shown, _on_isle_shown)


## How many islands it draws; island `number`'s look, null with none (tests).
func count() -> int:
	return _looks.size()


func look_of(number: int) -> Look:
	for look: Look in _looks:
		if look.number == number:
			return look
	return null


func _on_isle_shown(isle: int, _room: int, kind: StringName, stage: int, area: Rect2, middle: Vector2, plate: Vector2, bridge: Rect2) -> void:
	if isle < 0:
		for gone: Look in _looks:
			gone.art.free()
		_looks.clear()
		return
	var look: Look = look_of(isle)
	if look == null:
		look = Look.new()
		look.number = isle
		look.opened = 0.0 if stage == Isles.Stage.WARDED else 1.0
		look.risen = 1.0 if stage == Isles.Stage.BRIDGED else 0.0
		look.art = Node2D.new()
		look.art.name = "Isle%d" % isle
		look.art.draw.connect(_draw_isle.bind(look))
		add_child(look.art)
		_looks.append(look)
	elif stage == Isles.Stage.BRIDGED and look.stage != stage:
		look.said = 0.0
	look.kind = registry.get_resource(IsleKind.FOLDER, kind) as IsleKind if registry != null and kind != &"" else null
	look.stage = stage
	look.area = area
	look.middle = middle
	look.plate = plate
	look.bridge = bridge
	look.art.queue_redraw()


func _process(delta: float) -> void:
	if not _looks.is_empty():
		advance(delta)


## Every look `seconds` on toward its state (the frame; tests step it by hand).
func advance(seconds: float) -> void:
	_time += seconds
	var step: int = floori(_time * IDLE_FPS)
	var all_near: bool = view_boxes == null or view_boxes.is_empty()
	for look: Look in _looks:
		var near: bool = all_near or view_boxes.intersects(look.area.merge(look.bridge), NearPlacesScript.MARGIN)
		var opened: float = move_toward(look.opened, 0.0 if look.stage == Isles.Stage.WARDED else 1.0, seconds / WARD_SECONDS)
		var risen: float = move_toward(look.risen, 1.0 if look.stage == Isles.Stage.BRIDGED else 0.0, seconds / BRIDGE_SECONDS)
		var redraw: bool = false
		if look.said >= 0.0:
			look.said += seconds
			if look.said > LINE_SECONDS:
				look.said = -1.0
			redraw = near
		redraw = redraw or near != look.near or (near and (opened != look.opened or risen != look.risen or step != _idle_step))
		look.near = near
		look.opened = opened
		look.risen = risen
		if redraw:
			look.art.queue_redraw()
	_idle_step = step


## Island `look`, on its own item (as that draws).
func _draw_isle(look: Look) -> void:
	if not look.near:
		return
	_art = look.art
	_draw_bridge(look)
	_draw_ward(look)
	_draw_plate(look)
	_draw_kept(look)


## A slow breath, 0 to 1.
func _breath(phase: float = 0.0) -> float:
	return 0.5 + 0.5 * sin(_time * 1.8 + phase)


func _draw_ward(look: Look) -> void:
	if look.opened >= 1.0:
		return
	# It flares as it goes, spreading a little.
	var left: float = 1.0 - look.opened
	var flare: float = sin(look.opened * PI)
	var radii: Vector2 = WARD_RADII * (1.0 + 0.12 * look.opened)
	for at in WARD_RUNES:
		var turn: float = TAU * float(at) / float(WARD_RUNES)
		var place: Vector2 = look.middle + Vector2(cos(turn), sin(turn)) * radii
		if not look.area.grow(-14.0).has_point(place):
			continue
		var light: Color = _void[2].lerp(Palette.WHITE_HOT, maxf(flare, 0.25 + 0.35 * _breath(turn * 2.0)))
		_draw_glyph(place, at, Color(light, left * (0.7 + 0.3 * _breath(turn * 2.0))), 2.0)
	_art.draw_set_transform(look.middle, 0.0, Vector2(1.0, radii.y / radii.x))
	_art.draw_arc(Vector2.ZERO, radii.x - 7.0, 0.0, TAU, 48, Color(_void[2], left * 0.5), 1.0, false)
	_art.draw_set_transform(Vector2.ZERO)


func _draw_plate(look: Look) -> void:
	_art.draw_set_transform(look.plate, 0.0, Vector2(1.0, 0.8))
	_art.draw_circle(Vector2(0.0, 1.5), PLATE_RADIUS + 1.0, Palette.OUTLINE)
	_art.draw_circle(Vector2.ZERO, PLATE_RADIUS, _stone[0].lerp(_stone[1], 0.6))
	var lit: Color = _void[0].lerp(_void[1].lerp(_void[2], _breath()), look.opened).lerp(_mana[2], look.risen)
	_art.draw_arc(Vector2.ZERO, PLATE_RADIUS - 2.5, 0.0, TAU, 24, lit, 1.0, false)
	_art.draw_set_transform(Vector2.ZERO)
	_draw_glyph(look.plate, look.number, lit)


## The bridge from the island's side (`from`) outward: its glyphs faint over the gap, then its slab.
func _draw_bridge(look: Look) -> void:
	var flat: bool = look.bridge.size.x >= look.bridge.size.y
	var along: Vector2 = Vector2(1.0, 0.0) if flat else Vector2(0.0, 1.0)
	var length: float = look.bridge.size.dot(along)
	var out: float = signf((look.bridge.get_center() - look.plate).dot(along))
	# The light's front runs on past the end, so the last glyph's flash fades too; the slab ends there.
	var front: float = (length + FLASH) * smoothstep(0.0, 1.0, look.risen)
	var reach: float = minf(front, length)
	if reach > 0.0:
		var slab: Rect2 = look.bridge
		if flat:
			slab.size.x = reach
			slab.position.x = look.bridge.position.x if out > 0.0 else look.bridge.end.x - reach
			_art.draw_rect(Rect2(Vector2(slab.position.x, slab.end.y), Vector2(slab.size.x, UNDER)), Palette.OUTLINE)
		else:
			slab.size.y = reach
			slab.position.y = look.bridge.position.y if out > 0.0 else look.bridge.end.y - reach
		_art.draw_rect(slab, _slab)
		var across: Vector2 = Vector2.ONE - along
		var seam: float = SEAM
		while seam < reach:
			var at: Vector2 = look.bridge.position + along * (seam if out > 0.0 else length - seam)
			_art.draw_rect(Rect2(at, across * look.bridge.size + along), Palette.OUTLINE)
			_art.draw_rect(Rect2(at + along + across * 4.0, across * (look.bridge.size - across * 8.0) + along), _face)
			seam += SEAM
		var edge: Vector2 = across * (look.bridge.size - Vector2.ONE)
		_art.draw_rect(Rect2(slab.position, slab.size * along + across), _void[1])
		_art.draw_rect(Rect2(slab.position + edge, slab.size * along + across), _void[1])
	if look.opened <= 0.0:
		return
	var glyph: int = 0
	var gone: float = GLYPH_STEP * 0.5
	while gone < length:
		var place: Vector2 = look.bridge.get_center() + along * out * (gone - length * 0.5)
		var light: Color = Color(_void[2], look.opened * (0.35 + 0.35 * _breath(float(glyph))))
		if gone < front:
			# Up to white over a step of the front, and down to its own light over the rest of FLASH.
			var past: float = front - gone
			var lit: Color = _mana[1].lerp(_mana[2], _breath(float(glyph) * 0.7))
			var white: float = 1.0 - clampf((past - GLYPH_STEP) / (FLASH - GLYPH_STEP), 0.0, 1.0)
			light = light.lerp(lit.lerp(Palette.WHITE_HOT, white), minf(past / GLYPH_STEP, 1.0))
		_draw_glyph(place, glyph, light)
		glyph += 1
		gone += GLYPH_STEP


func _draw_kept(look: Look) -> void:
	if look.kind == null:
		return
	if look.kind.holds == IsleKind.HOLDS_PEDESTAL:
		for side: float in [-0.5, 0.5]:
			var foot: Vector2 = look.middle + Vector2(IsleKind.PEDESTAL_STEP * side, 0.0)
			var top := Rect2(foot - PEDESTAL * 0.5, PEDESTAL)
			_art.draw_rect(Rect2(top.position - Vector2.ONE, top.size + Vector2(2.0, 8.0)), Palette.OUTLINE)
			_art.draw_rect(Rect2(top.position + Vector2(0.0, top.size.y), Vector2(top.size.x, 6.0)), _stone[0])
			_art.draw_rect(top, _stone[1])
			_art.draw_rect(Rect2(top.position, Vector2(top.size.x, 1.0)), _stone[2])
			_art.draw_rect(Rect2(top.position + Vector2(3.0, top.size.y + 2.0), Vector2(top.size.x - 6.0, 1.0)), _void[1].lerp(_void[2], _breath()))
	if look.kind.look == null:
		return
	var feet: Vector2 = IsleKind.keeper_spot(look.middle)
	var size: Vector2 = Vector2(look.kind.frame_size) * 0.5
	_art.draw_set_transform(feet, 0.0, Vector2(1.0, 0.4))
	_art.draw_circle(Vector2.ZERO, 10.0, Color(Palette.OUTLINE, 0.5))
	_art.draw_set_transform(Vector2.ZERO)
	_art.draw_texture_rect_region(look.kind.look, Rect2(Vector2(feet.x - size.x * 0.5, feet.y - size.y + 1.0), size), look.kind.frame_rect(floori(_time * look.kind.fps)))
	if look.said >= 0.0:
		var fade: float = clampf(minf(look.said, LINE_SECONDS - look.said) / LINE_FADE, 0.0, 1.0)
		# Over the island's middle, not its own: in a corner of the room the words stay on the screen.
		FolkSpeech.draw(_art, look.kind.line, Vector2(look.area.get_center().x, feet.y - LINE_OVER), fade, FONT_SIZE)


## Glyph `which` with its middle at `at`, each of its pixels `pixel` world pixels wide.
func _draw_glyph(at: Vector2, which: int, colour: Color, pixel: float = 1.0) -> void:
	var bits: int = GLYPHS[posmod(which, GLYPHS.size())]
	var corner: Vector2 = at.round() - Vector2(2.0, 2.0) * pixel
	for cell in 25:
		if (bits >> (24 - cell)) & 1 == 1:
			_art.draw_rect(Rect2(corner + Vector2(cell % 5, cell / 5) * pixel, Vector2.ONE * pixel), colour)
