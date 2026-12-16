extends Node2D
## The hub's islets, drawn (meta progression MP7, docs/milestones/meta-progression.md, "Hub folk and
## islets"; the owner's answer 14: "raise it in a cool animation"): what the hub's layout tells of each
## islet (`islet_shown`, Flow's: its stage, its ticks while it rises, its coast socket, its bridge and
## its floor) drawn in the world.
##
## - **Ready** (`IsletBase.Stage.READY`): a dark rune at its coast socket, a ring of Void's shadow round a
##   glyph, breathing a step at a time, and the bridge's glyphs faint over the void where it will be.
## - **Rising** (the tick's: `ticks` told every tick, so every machine and a restore draw the same):
##   the socket's rune flares (Bone's light down to Void's over FLARE_TICKS), the islet climbs out of
##   the void under the socket (its laid ground, `IsletBase.LOOK_GROUP`, drawn DEPTH pixels lower at
##   first and eased up to its place by whole art pixels over `IsletBase.RISE_TICKS`, faded in from
##   the void's dark: Smooth), motes falling off its underside as it comes; then the bridge's glyphs
##   light one a tick from the coast outward (`CoastSocket.glyph_at`), each flaring white-hot, then
##   Void's light, then its base (a step a tick), the slab of light filling behind them.
## - **Up**: the bridge lit, its glyphs breathing along it in a slow wave.
##
## The islet's ground art at 2x (its scene names it by path, `ground_art`) is put on as it is first
## found, through the registry's art loader; its field (the hub's magic field, `hub_field.gd`) is added
## then and drawn with it as it rises. View only: real time for breathing, the tick's count for the
## rise; nothing in the game reads it.
##
## **Its chord** (MP8, the orchestrator's decision of 2026-12-16): as a raising is first told (RISING, in
## its first ticks: never a raising seen again after a restore past them), the held chord `islet_rise`
## sounds at its socket, through Feel's player (`set_sound`).

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const HubFieldScript := preload("res://gameplay/feel/hub_field.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Over the floor and the void, under the bodies (the floor's glow's z).
const Z: int = -1
## How far under its place an islet starts its climb, in world pixels.
const DEPTH: float = 96.0
## The share of the climb it takes to come out of the dark (its alpha), and the tint it comes from.
const FADE_SHARE: float = 0.3
const DARK: Color = Color(0.22, 0.18, 0.36, 1.0)
## The socket's rune: its radius, how long it flares as the raising starts.
const RUNE_RADIUS: float = 10.0
const FLARE_TICKS: int = 24
## One art pixel at 2x, in world pixels; a glyph's pixel (glyphs are drawn chunky, a world pixel each).
const ART_PIXEL: float = 0.5
const GLYPH_PIXEL: float = 1.0
## How far the slab reaches into each floor past the coast, and its step of shadow under it.
const BAND_INTO: float = 6.0
const UNDER: float = 4.0
## The slab's stones' length along it.
const SEAM: float = 16.0
## The motes off a rising islet's underside: how many, how far they fall (pixels) over how many ticks.
const MOTES: int = 28
const MOTE_FALL: float = 36.0
const MOTE_TICKS: int = 40
## The raising's chord, and the ticks into a raising it may still start in (a raising told late, past
## them, after a restore, is silent).
const RISE_SOUND: StringName = &"islet_rise"
const SOUND_TICKS: int = 4
## The glyphs: five by five art pixels each (a bit a pixel, row by row from the top left).
const GLYPHS: PackedInt32Array = [
	0b00100_01010_10001_01010_00100,
	0b11111_10001_00100_10001_11111,
	0b10101_01110_00100_01110_10101,
	0b01110_10001_10101_10001_01110,
	0b11011_00100_01110_00100_11011,
	0b00100_11111_00100_01010_10001,
]

## By islet id: [stage, ticks, socket, facing, bridge, area, the instance id of the ground found and
## dressed (0: none yet; a new landing lays a new one)].
var _islets: Dictionary[StringName, Array] = {}
var _frame: int = 0
var _field: HubFieldScript = null
var _registry: RegistryScript = null
var _play: Callable = Callable()
var _void: PackedColorArray = Palette.shades_of(&"void")
var _mana: PackedColorArray = Palette.shades_of(&"mana")
var _slab: Color = Palette.shades_of(&"stone")[0].lerp(Palette.shades_of(&"mana")[0], 0.35)
var _under: Color = Palette.OUTLINE
var _seam: Color = Palette.OUTLINE
var _face: Color = Palette.shades_of(&"stone")[1].lerp(Palette.shades_of(&"mana")[0], 0.5)


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## The hub's magic field the islets' fields join, and the registry their art loads through.
func setup(field: HubFieldScript, registry: RegistryScript) -> void:
	_field = field
	_registry = registry


## The sound player (`Feel._play`: id, where).
func set_sound(play: Callable) -> void:
	_play = play


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.islet_shown, _on_islet_shown)
		ViewLater.hear(events.guide_placed, _on_guide_placed)


## The hub left (no guide): nothing of its islets is drawn any more.
func _on_guide_placed(actor: int, _at: Vector2, _lines: GuideLines) -> void:
	if actor == ActorsScript.NONE:
		_islets.clear()
		queue_redraw()


## The islets drawn now, by id, each [stage, ticks] (for tests).
func shown() -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in _islets:
		out[id] = [_islets[id][0], _islets[id][1]]
	return out


func _on_islet_shown(id: StringName, stage: int, ticks: int, socket: Vector2, facing: int, bridge: Rect2, area: Rect2) -> void:
	if stage == IsletBase.Stage.HIDDEN:
		_islets.erase(id)
	else:
		var found: int = int(_islets[id][6]) if _islets.has(id) else 0
		var was: int = int(_islets[id][0]) if _islets.has(id) else IsletBase.Stage.HIDDEN
		if stage == IsletBase.Stage.RISING and was != IsletBase.Stage.RISING and ticks <= SOUND_TICKS and _play.is_valid():
			_play.call(RISE_SOUND, socket)
		_islets[id] = [stage, ticks, socket, facing, bridge, area, found]
	queue_redraw()


## How far up an islet `ticks` into its raising is (0 at its start, 1 at its place).
static func climb(ticks: int) -> float:
	var t: float = clampf(float(ticks) / float(IsletBase.RISE_TICKS), 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)


## Where an islet `ticks` into its raising is drawn, from its place: down, by whole art pixels.
static func rise_offset(ticks: int) -> Vector2:
	return Vector2(0.0, roundf(DEPTH * (1.0 - climb(ticks)) / ART_PIXEL) * ART_PIXEL)


## An islet's look `ticks` into its raising: from the void's dark, see-through, to itself.
static func rise_tint(ticks: int) -> Color:
	var t: float = clampf(float(ticks) / float(IsletBase.RISE_TICKS), 0.0, 1.0)
	var tint: Color = DARK.lerp(Color.WHITE, smoothstep(0.15, 1.0, t))
	tint.a = clampf(t / FADE_SHARE, 0.0, 1.0)
	return tint


## How many of a bridge's glyphs are lit `ticks` into its raising.
static func glyphs_lit(ticks: int, count: int) -> int:
	return clampi(ticks - IsletBase.RISE_TICKS, 0, count)


func _process(_delta: float) -> void:
	if _islets.is_empty():
		return
	_frame += 1
	for id: StringName in _islets:
		_look(id, _islets[id])
	queue_redraw()


## Put the islet's laid ground where its stage draws it (and its art on, once found).
func _look(id: StringName, row: Array) -> void:
	var stage: int = row[0]
	if stage != IsletBase.Stage.RISING and stage != IsletBase.Stage.UP:
		return
	var ground := _ground_of(id)
	if ground == null:
		return
	if int(row[6]) != ground.get_instance_id():
		row[6] = ground.get_instance_id()
		_put_art_on(id, ground)
	var rising: bool = stage == IsletBase.Stage.RISING
	var offset: Vector2 = rise_offset(row[1]) if rising else Vector2.ZERO
	var tint: Color = rise_tint(row[1]) if rising else Color.WHITE
	ground.position = offset
	ground.modulate = tint
	if _field != null:
		_field.islet_look(id, offset, tint.a)


func _ground_of(id: StringName) -> Node2D:
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(IsletBase.LOOK_GROUP):
		if node.get_meta(IsletBase.ID_META, &"") == id:
			return node as Node2D
	return null


## The ground's 2x layers its scene names by path, put on through the registry's loader, and its field
## added to the hub's (its mask beside its 2x floor).
func _put_art_on(id: StringName, ground: Node2D) -> void:
	if _registry == null:
		return
	var floor_art: Texture2D = null
	var floor_path: String = ""
	for node: Node in ground.find_children("*", "Sprite2D", true, false):
		var sprite := node as Sprite2D
		var path: String = String(sprite.get_meta(&"ground_art", ""))
		if path == "" or sprite.texture != null:
			continue
		sprite.texture = _registry.art_take(path)
		if path.ends_with("_ground_floor@2x.png"):
			floor_art = sprite.texture
			floor_path = path
	if _field != null and floor_art != null:
		var mask: Texture2D = _registry.art_take(floor_path.replace("_ground_floor@2x.png", "_ground_field@2x.png"))
		var parent := ground.get_parent() as Node2D
		_field.add_islet(id, mask, floor_art, parent.global_position if parent != null else ground.global_position)


func _draw() -> void:
	for id: StringName in _islets:
		var row: Array = _islets[id]
		var stage: int = row[0]
		var ticks: int = row[1]
		var socket: Vector2 = row[2]
		var facing: int = row[3]
		var bridge: Rect2 = row[4]
		var area: Rect2 = row[5]
		var count: int = _glyph_count(bridge, facing)
		match stage:
			IsletBase.Stage.READY:
				_draw_rune(socket, _breath(), false)
				_draw_glyphs(socket, facing, count, 0, -1, true)
			IsletBase.Stage.RISING:
				var flare: int = clampi(FLARE_TICKS - ticks, 0, FLARE_TICKS)
				_draw_rune(socket, 1.0, flare > 0, float(flare) / float(FLARE_TICKS))
				_draw_motes(area, ticks)
				var lit: int = glyphs_lit(ticks, count)
				_draw_band(bridge, facing, socket, lit, count)
				_draw_glyphs(socket, facing, count, lit, ticks, false)
			IsletBase.Stage.UP:
				_draw_band(bridge, facing, socket, count, count)
				_draw_glyphs(socket, facing, count, count, -1, false)


## A breath a step at a time (0 to 1 in quarters, over about two seconds).
func _breath() -> float:
	var step: int = (_frame / 15) % 8
	return float(step if step <= 4 else 8 - step) / 4.0


func _glyph_count(bridge: Rect2, facing: int) -> int:
	var along: float = bridge.size.y if facing == RoomSocket.Facing.NORTH or facing == RoomSocket.Facing.SOUTH else bridge.size.x
	return CoastSocket.glyphs(along - 2.0 * CoastSocket.INSET)


## The socket's rune: a ring of Void round a glyph; `level` 0 to 1 how lit, `flaring` with `flare` of
## Bone's light (1 at the raising's start).
func _draw_rune(at: Vector2, level: float, flaring: bool, flare: float = 0.0) -> void:
	var ring: Color = _void[0].lerp(_void[1], level)
	if flaring:
		ring = ring.lerp(Palette.WHITE_HOT, flare)
	ring.a = 0.55 + 0.45 * level
	draw_arc(at.round(), RUNE_RADIUS, 0.0, TAU, 24, ring, 1.0, false)
	draw_arc(at.round(), RUNE_RADIUS - 3.0, 0.0, TAU, 20, Color(ring, ring.a * 0.5), 1.0, false)
	_draw_glyph(at, 0, ring)


## The bridge's glyphs: the first `lit` lit (each by its age, `ticks` into the raising: -1, settled),
## the rest faint (`faint`: the ready bridge's outline) or not drawn.
func _draw_glyphs(socket: Vector2, facing: int, count: int, lit: int, ticks: int, faint: bool) -> void:
	for i in count:
		var at: Vector2 = CoastSocket.glyph_at(socket, facing, i)
		if i < lit:
			var age: int = ticks - (IsletBase.RISE_TICKS + i + 1) if ticks >= 0 else 99
			var colour: Color
			if age <= 0:
				colour = Palette.WHITE_HOT
			elif age == 1:
				colour = _void[2]
			elif age == 2:
				colour = _void[1].lerp(_void[2], 0.5)
			else:
				# Settled: a slow wave along the bridge, a step at a time.
				var wave: int = ((_frame / 6) - i) % 12
				colour = _void[2] if wave == 0 else (_void[1].lerp(_void[2], 0.5) if wave == 1 or wave == 11 else _void[1])
			_draw_glyph(at, i + 1, colour)
		elif faint:
			_draw_glyph(at, i + 1, Color(_void[0], 0.25 + 0.15 * _breath()))


func _draw_glyph(at: Vector2, which: int, colour: Color) -> void:
	var bits: int = GLYPHS[which % GLYPHS.size()]
	var corner: Vector2 = at.round() - Vector2(2.0, 2.0) * GLYPH_PIXEL
	for y in 5:
		for x in 5:
			if (bits >> (24 - (y * 5 + x))) & 1 != 0:
				draw_rect(Rect2(corner + Vector2(x, y) * GLYPH_PIXEL, Vector2(GLYPH_PIXEL, GLYPH_PIXEL)), colour)


## The bridge's slab over the void, from the coast out to the last glyph lit (`lit` of `count`; all:
## to the islet): a causeway of dark stone with Void's light along its edges, a step of shadow under
## it, the glyphs in its middle.
func _draw_band(bridge: Rect2, facing: int, socket: Vector2, lit: int, count: int) -> void:
	if lit <= 0:
		return
	var way: Vector2 = RoomSocket.way(facing)
	var along: float = bridge.size.y if way.x == 0.0 else bridge.size.x
	var length: float = along - 2.0 * CoastSocket.INSET
	# Over the void only (a little into each floor), out to the last glyph lit.
	var reach: float = length + BAND_INTO if lit >= count else minf(CoastSocket.GLYPH * float(lit), length + BAND_INTO)
	var start: Vector2 = socket - way * BAND_INTO
	var end: Vector2 = socket + way * reach
	var across := Vector2(absf(way.y), absf(way.x))
	var half: Vector2 = across * CoastSocket.WIDTH * 0.5
	var band := Rect2(start.min(end) - half, (start.max(end) + half) - (start.min(end) - half))
	if across.x > 0.0:
		# A north or south bridge: its sides are its long edges.
		draw_rect(band, _slab)
		_draw_seams(band, way, socket)
		draw_rect(Rect2(band.position, Vector2(1.0, band.size.y)), _void[1])
		draw_rect(Rect2(Vector2(band.end.x - 1.0, band.position.y), Vector2(1.0, band.size.y)), _void[1])
		draw_rect(Rect2(band.position + Vector2(2.0, 0.0), Vector2(1.0, band.size.y)), Color(_void[0], 0.8))
		draw_rect(Rect2(Vector2(band.end.x - 3.0, band.position.y), Vector2(1.0, band.size.y)), Color(_void[0], 0.8))
	else:
		draw_rect(Rect2(Vector2(band.position.x, band.end.y), Vector2(band.size.x, UNDER)), _under)
		draw_rect(band, _slab)
		_draw_seams(band, way, socket)
		draw_rect(Rect2(band.position, Vector2(band.size.x, 1.0)), _void[1])
		draw_rect(Rect2(Vector2(band.position.x, band.end.y - 1.0), Vector2(band.size.x, 1.0)), _void[1])
		draw_rect(Rect2(band.position + Vector2(0.0, 2.0), Vector2(band.size.x, 1.0)), Color(_void[0], 0.8))
		draw_rect(Rect2(Vector2(band.position.x, band.end.y - 3.0), Vector2(band.size.x, 1.0)), Color(_void[0], 0.8))


## The slab's stones: a seam across it every SEAM pixels from the coast, and a lighter face on each.
func _draw_seams(band: Rect2, way: Vector2, socket: Vector2) -> void:
	var across := Vector2(absf(way.y), absf(way.x))
	var along := Vector2(absf(way.x), absf(way.y))
	var from: float = band.position.dot(along)
	var to: float = band.end.dot(along)
	var step: float = from + fposmod(socket.dot(along) - from, SEAM)
	while step < to:
		var seam: float = clampf(step, from, to)
		var face_at: float = clampf(step + 1.0, from, to)
		var line_from: Vector2 = band.position * across + along * seam
		var face_from: Vector2 = band.position * across + along * face_at
		draw_rect(Rect2(line_from, across * band.size + along), _seam)
		draw_rect(Rect2(face_from + across * 4.0, across * (band.size - across * 8.0) + along), _face)
		step += SEAM


## Motes falling off a rising islet's underside (its floor's bottom edge, where it is drawn now).
func _draw_motes(area: Rect2, ticks: int) -> void:
	if not area.has_area() or ticks >= IsletBase.RISE_TICKS:
		return
	var bottom: float = area.end.y + rise_offset(ticks).y - 6.0
	for k in MOTES:
		var phase: int = (ticks + k * 7) % MOTE_TICKS
		var x: float = area.position.x + 6.0 + fposmod(float(k) * 37.7, area.size.x - 12.0)
		var y: float = bottom + MOTE_FALL * float(phase) / float(MOTE_TICKS)
		var colour: Color = _void[2] if k % 3 == 0 else _mana[2]
		colour.a = 1.0 - float(phase) / float(MOTE_TICKS)
		draw_rect(Rect2(Vector2(roundf(x), roundf(y)), Vector2.ONE), colour)
