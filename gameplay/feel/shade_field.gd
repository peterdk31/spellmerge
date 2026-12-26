extends RefCounted
## TRIAL (the owner, 2026-12-26): what the rooms' low lights do not reach, for whoever asks: the numbers behind
## `room_shade.gdshaderinc`'s one function, `room_shade_at(place, height)`. The floor's shader and the bodies' ask it;
## nothing is drawn for a shade, and no pass, quad or node is added.
##
##     rows       a shade each: the things' (`LitShades` keeps them: come, go, height eased) and the bodies', anew a frame
##     cells      which rows come near each 32 px square, wrapping round the world
##     bodies     each body's ground place, so all of its sprites ask from one place
##     pictures   the shapes thrown (`ShadePictures`), a body's own outline among them (`body_outline.gd`)
##
## A body throws one with nothing said of it: its outline and its height are read off its art once a kind. One with a
## light of its own (`BodyLamp`: a ghost, the Last Mourner) throws none. View only.

const LitShadesScript := preload("res://gameplay/feel/lit_shades.gd")
const RoomsScript := preload("res://gameplay/feel/shade_rooms.gd")
const PicturesScript := preload("res://gameplay/feel/shade_pictures.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const OutlineScript := preload("res://gameplay/feel/body_outline.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const ROWS: int = 256
const WIDE: int = 8
const FLOATS: int = WIDE * 4
const CELL: float = 32.0
const CELLS := Vector2i(64, 32)
## The most rows a square names.
const SLOTS: int = 16
## A body's shade is this dark beside a thing's, and never longer than this (px): a crowd's stay soft.
const BODY_DARK: float = 0.85
const BODY_LONG: float = 100.0
## A light that throws less than the first of a thing's dark throws none of a body's (eased to the second).
const FAINT := Vector2(0.12, 0.3)
const FADE: float = 0.4
const VIEW_MARGIN: float = 48.0

## Whether the trial is on (false: today's shades).
static var on: bool = true
## The rows in use, and the entries no square had room for (for the trial's numbers).
var rows_used: int = 0
var things: int = 0
var lost: int = 0
var most_in_cell: int = 0
var usec_things: int = 0
var usec_bodies: int = 0
var usec_upload: int = 0
var outlines: OutlineScript = null

var _rows: PackedFloat32Array = PackedFloat32Array()
var _cells: PackedByteArray = PackedByteArray()
var _counts: PackedByteArray = PackedByteArray()
var _still_cells: PackedByteArray = PackedByteArray()
var _still_counts: PackedByteArray = PackedByteArray()
var _bodies: PackedFloat32Array = PackedFloat32Array()
var _row_image: Image = Image.create_empty(WIDE, ROWS, false, Image.FORMAT_RGBAF)
var _cell_image: Image = Image.create_empty(CELLS.x * SLOTS / 4, CELLS.y, false, Image.FORMAT_RGBA8)
var _body_image: Image = Image.create_empty(ActorsScript.ACTORS + 1, 1, false, Image.FORMAT_RGBAF)
var _row_upload: TextureUpload = TextureUpload.new()
var _cell_upload: TextureUpload = TextureUpload.new()
var _body_upload: TextureUpload = TextureUpload.new()
var _seen_changes: int = -1
var _seen_boxes: Array[Rect2i] = []
## By actor id: how far its shade has come (0 to 1), its body's key, and the step it last had one.
var _come: PackedFloat32Array = PackedFloat32Array()
var _key: PackedInt64Array = PackedInt64Array()
var _handed: Dictionary[StringName, Texture2D] = {}
## The shades of bodies gone: their rows and quads, fading where they fell.
var _last: Dictionary[int, Array] = {}
var _shown: bool = false


func _init() -> void:
	_rows.resize(ROWS * FLOATS)
	_cells.resize(CELLS.x * CELLS.y * SLOTS)
	_counts.resize(CELLS.x * CELLS.y)
	_still_cells = _cells.duplicate()
	_still_counts = _counts.duplicate()
	_bodies.resize((ActorsScript.ACTORS + 1) * 4)
	_come.resize(ActorsScript.ACTORS)
	_key.resize(ActorsScript.ACTORS)


## Once a frame, after the things' shades (`lit`) were stepped.
func step(delta: float, lit: LitShadesScript, table: ActorsView, near: NearBodiesScript, seen: ViewBoxesScript) -> void:
	if outlines == null:
		outlines = OutlineScript.new(lit.pictures)
	var show: bool = on and not lit.rooms.rooms.is_empty()
	if show != _shown:
		_shown = show
		RenderingServer.global_shader_parameter_set(&"room_shade_on", 1.0 if show else 0.0)
	if not show:
		return
	var since: int = Time.get_ticks_usec()
	_take_things(lit, seen)
	usec_things = Time.get_ticks_usec() - since
	since = Time.get_ticks_usec()
	_cells = _still_cells.duplicate()
	_counts = _still_counts.duplicate()
	rows_used = things
	if table != null and near != null:
		_take_bodies(delta, lit, table, near, seen)
	usec_bodies = Time.get_ticks_usec() - since
	since = Time.get_ticks_usec()
	_row_image.set_data(WIDE, ROWS, false, Image.FORMAT_RGBAF, _rows.to_byte_array())
	_cell_image.set_data(CELLS.x * SLOTS / 4, CELLS.y, false, Image.FORMAT_RGBA8, _cells)
	_body_image.set_data(ActorsScript.ACTORS + 1, 1, false, Image.FORMAT_RGBAF, _bodies.to_byte_array())
	_hand(&"room_shade_rows", _row_upload.hand(_row_image))
	_hand(&"room_shade_cells", _cell_upload.hand(_cell_image))
	_hand(&"room_shade_bodies", _body_upload.hand(_body_image))
	_hand(&"room_shade_pictures", lit.pictures.upload.texture)
	_hand(&"room_shade_floors", lit.rooms.upload.texture)
	usec_upload = Time.get_ticks_usec() - since


func _hand(to: StringName, texture: Texture2D) -> void:
	if texture != null and _handed.get(to) != texture:
		_handed[to] = texture
		RenderingServer.global_shader_parameter_set(to, texture)


## The things' shades near a view: worked out again only when one changed or a view came to another square.
func _take_things(lit: LitShadesScript, seen: ViewBoxesScript) -> void:
	var boxes: Array[Rect2i] = []
	for k in seen.count if seen != null else 0:
		var box: Rect2 = seen.boxes[k].grow(VIEW_MARGIN)
		var from := Vector2i((box.position / CELL).floor())
		boxes.append(Rect2i(from, Vector2i((box.end / CELL).ceil()) - from))
	if lit.changes == _seen_changes and boxes == _seen_boxes:
		return
	_seen_changes = lit.changes
	_seen_boxes = boxes
	_still_cells.fill(0)
	_still_counts.fill(0)
	_cells = _still_cells
	_counts = _still_counts
	things = 0
	lost = 0
	most_in_cell = 0
	for shade: LitShadesScript.Shade in lit.shades():
		if things >= ROWS - 1 or not _is_near(shade.box):
			continue
		things += 1
		_write(things, lit.numbers_of(shade), shade.height, shade.ground.grow_individual(8.0, 6.0, 8.0, 7.0), shade.room)
		_enter(things, shade.quad)
	_still_cells = _cells
	_still_counts = _counts


func _is_near(box: Rect2) -> bool:
	if _seen_boxes.is_empty():
		return true
	for near: Rect2i in _seen_boxes:
		if Rect2(near.position * int(CELL), near.size * int(CELL)).intersects(box):
			return true
	return false


## The bodies': where each stands, and the shade it throws from each of its room's lights.
func _take_bodies(delta: float, lit: LitShadesScript, table: ActorsView, near: NearBodiesScript, seen: ViewBoxesScript) -> void:
	var gone: Dictionary[int, Array] = _last
	_last = {}
	for n in near.mover_count:
		var id: int = near.movers[n]
		var body := table.node_of(id) as Actor
		if body == null or not body.is_inside_tree():
			continue
		var at: Vector2 = table.place_of(body)
		var spot: int = (id + 1) * 4
		_bodies[spot] = at.x
		_bodies[spot + 1] = at.y + 1.0
		_bodies[spot + 2] = 1.0
		var row: BodyView = body.seen
		var key: int = table.key_of(id)
		if _key[id] != key:
			_key[id] = key
			_come[id] = 0.0
		if not seen.is_empty() and not seen.has_point(at, BODY_LONG + VIEW_MARGIN):
			continue
		var room: RoomsScript.LitRoom = lit.rooms.room_at(at)
		var throws: bool = room != null and row.has_mover and row.spawn_share() >= 1.0 and not row.is_lying() and not row.is_ghost and not row.is_dying() and body.is_visible_in_tree() and not _shines(body)
		_come[id] = move_toward(_come[id], 1.0 if throws else 0.0, delta / FADE)
		if _come[id] <= 0.0 or room == null:
			continue
		var outline: OutlineScript.Outline = outlines.of(body)
		if outline == null:
			continue
		var kept: Array = []
		var strength: float = smoothstep(0.0, 1.0, _come[id]) * BODY_DARK * row.fade_shown() * (1.0 - row.fall_share())
		_throw(id, body, at, row.air_height(), row.foot_radius(), outline, room, strength, kept)
		_last[id] = kept
		gone.erase(id)
	# A body gone: its shade fades where it fell.
	for id: int in gone:
		var kept: Array = []
		for shade: Array in gone[id]:
			var numbers: PackedFloat32Array = shade[0]
			numbers[12] -= delta / FADE * BODY_DARK
			if numbers[12] > 0.0 and rows_used < ROWS - 1:
				rows_used += 1
				_put(rows_used, numbers)
				_enter(rows_used, shade[1])
				kept.append([numbers, shade[1]])
		if not kept.is_empty():
			_last[id] = kept


func _throw(_id: int, _body: Actor, at: Vector2, air: float, radius: float, outline: OutlineScript.Outline, room: RoomsScript.LitRoom, strength: float, kept: Array) -> void:
	var lights: PackedVector2Array = room.lights_for(at)
	var all: float = 0.0
	for light: Vector2 in lights:
		all += 1.0 / maxf(at.distance_squared_to(light), 1.0)
	var long: float = minf(outline.high * room.light.long, BODY_LONG)
	var longer: float = long / outline.high
	for light: Vector2 in lights:
		if rows_used >= ROWS - 1:
			return
		var share: float = 1.0 / maxf(at.distance_squared_to(light), 1.0) / all
		share *= smoothstep(FAINT.x, FAINT.y, share)
		if share * strength <= 0.01:
			continue
		var way: Vector2 = light.direction_to(at)
		var far: float = maxf(light.distance_to(at), 24.0)
		# In the air its shade lies farther off, as far as the light goes under it.
		var foot: Vector2 = at + way * air * longer
		var numbers := PackedFloat32Array()
		numbers.resize(FLOATS)
		var page: Rect2i = outline.shape.on_page
		var colour: Color = room.light.colour
		var own := Rect2(foot - Vector2(maxf(radius, 4.0) + outline.shape.width * 0.5, 4.0), Vector2(maxf(radius, 4.0) * 2.0 + outline.shape.width, 8.0))
		var values: Array[float] = [
			foot.x, foot.y, way.x, way.y, page.position.x, page.position.y, page.size.x, page.size.y,
			outline.shape.left, outline.shape.width, long, far, share * strength, maxf(room.light.fade, 0.4), 1.0, outline.high,
			own.position.x, own.position.y, own.end.x, own.end.y, colour.r, colour.g, colour.b, colour.a,
			room.box.position.x, room.box.position.y, room.floor_at.x, room.floor_at.y, room.floor_size.x, room.floor_size.y, _contact(radius, way), 0.0]
		for k in FLOATS:
			numbers[k] = values[k]
		var side: Vector2 = LitShadesScript.side_of(way)
		var wider: float = 1.0 + long / far
		var left: Vector2 = side * (outline.shape.left - 1.0)
		var right: Vector2 = side * (outline.shape.left + outline.shape.width + 1.0)
		var end: Vector2 = foot + way * (long + 1.0)
		var quad := PackedVector2Array([foot + left - way, foot + right - way, end + right * wider, end + left * wider])
		rows_used += 1
		_put(rows_used, numbers)
		_enter(rows_used, quad)
		kept.append([numbers, quad])


## How far along `way` the small shadow under a foot `radius` wide reaches (`BodyShadows`: its disc, and its drop).
static func _contact(radius: float, way: Vector2) -> float:
	var wide: float = maxf(radius, 4.0) + 1.0
	return wide * 0.4 / sqrt(way.y * way.y + way.x * way.x * 0.16) + 2.0 * maxf(way.y, 0.0)


static func _shines(body: Actor) -> bool:
	for lamp: BodyLamp in BodyLamp.lit:
		if lamp.body() == body:
			return true
	return false


func _put(row: int, numbers: PackedFloat32Array) -> void:
	for k in FLOATS:
		_rows[row * FLOATS + k] = numbers[k]


func _write(row: int, first: PackedFloat32Array, height: float, own: Rect2, room: RoomsScript.LitRoom) -> void:
	var at: int = row * FLOATS
	for k in 15:
		_rows[at + k] = first[k]
	_rows[at + 15] = maxf(height, 0.01)
	var colour: Color = room.light.colour
	var rest: Array[float] = [own.position.x, own.position.y, own.end.x, own.end.y, colour.r, colour.g, colour.b, colour.a,
		room.box.position.x, room.box.position.y, room.floor_at.x, room.floor_at.y, room.floor_size.x, room.floor_size.y, 0.0, 0.0]
	for k in 16:
		_rows[at + 16 + k] = rest[k]


## `row` entered in every square its `quad` (convex) comes into.
func _enter(row: int, quad: PackedVector2Array) -> void:
	var top: float = minf(minf(quad[0].y, quad[1].y), minf(quad[2].y, quad[3].y))
	var bottom: float = maxf(maxf(quad[0].y, quad[1].y), maxf(quad[2].y, quad[3].y))
	for cy in range(floori(top / CELL), floori(bottom / CELL) + 1):
		var y0: float = maxf(cy * CELL, top)
		var y1: float = minf((cy + 1) * CELL, bottom)
		var least: float = INF
		var most: float = -INF
		for i in 4:
			var a: Vector2 = quad[i]
			var b: Vector2 = quad[(i + 1) % 4]
			if maxf(a.y, b.y) < y0 or minf(a.y, b.y) > y1:
				continue
			var from: float = a.x
			var to: float = b.x
			if absf(b.y - a.y) > 0.001:
				from = lerpf(a.x, b.x, clampf((y0 - a.y) / (b.y - a.y), 0.0, 1.0))
				to = lerpf(a.x, b.x, clampf((y1 - a.y) / (b.y - a.y), 0.0, 1.0))
			least = minf(least, minf(from, to))
			most = maxf(most, maxf(from, to))
		if least > most:
			continue
		for cx in range(floori(least / CELL), floori(most / CELL) + 1):
			var cell: int = posmod(cy, CELLS.y) * CELLS.x + posmod(cx, CELLS.x)
			var had: int = _counts[cell]
			if had >= SLOTS:
				lost += 1
				continue
			_cells[cell * SLOTS + had] = row
			_counts[cell] = had + 1
			most_in_cell = maxi(most_in_cell, had + 1)
