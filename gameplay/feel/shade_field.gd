extends RefCounted
## What the rooms' low lights do not reach, for whoever asks (the owner, 2026-12-26: "Wouldn't shadows just come naturally
## and work dynamically?", then of the films "Build it"): the one place behind `room_shade_at(place, height)`
## (core/display/room_shade.gdshaderinc). The floor's shader asks it and so does each body's and prop's own, so a shade
## lies on whatever stands in it and no pass, quad or node is drawn for one.
##
##     things    `lit_shades.gd` keeps a row for each `CastShade`, written as it changes
##     bodies    `body_shades.gd` gives each a slot; its own sprites as drawn are its shape
##     numbers   `shade_rows.gd` works both out into rows, squares and shapes, natively where it can
##     here      asks for them once a frame, beside the frame's other work, and hands them to the shaders
##
## A new foe or prop needs nothing here: a foe throws what it is drawn as, a prop says it `casts`.
##
## **When there is nothing to show** (no room with a low light near a view) the shaders are told so and read nothing.
## **Effects at Low** keeps the shades on the floor alone (`EffectsQuality.shade_bodies`), "Shadows" off throws none of
## bodies, "Dynamic lighting" off draws bodies plainly (none darkens, none throws); the things' lie on the floor always. View only.

const LitShadesScript := preload("res://gameplay/feel/lit_shades.gd")
const RoomsScript := preload("res://gameplay/feel/shade_rooms.gd")
const RowsScript := preload("res://gameplay/feel/shade_rows.gd")
const BodyShadesScript := preload("res://gameplay/feel/body_shades.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const LitBodiesScript := preload("res://gameplay/feel/lit_bodies.gd")
const BodyShadowsScript := preload("res://gameplay/feel/body_shadows.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const ON: StringName = &"room_shade_on"
## How long the shades take to come to a floor just baked, and to bodies as the setting changes (s).
const FADE: float = 0.4
## How far round a view a room with a low light still counts (px).
const NEAR: float = 160.0
## room_shade.gdshaderinc's `SHADE_ACROSS` and `SHADE_STANDS`; the squares' picture's width, and the rows its shapes take.
const ACROSS: int = 128
const STANDS: int = 2
const CELLS_WIDE: int = RowsScript.CELLS_X * RowsScript.NAMES / 4
const DRAWN_ROWS: int = RowsScript.DRAWN_WIDE * RowsScript.DRAWN_TALL / 32 / CELLS_WIDE

var rows: RowsScript = RowsScript.new()
var bodies: BodyShadesScript = BodyShadesScript.new(rows)
## Whether anything is shown, and how much of it lies on bodies (0 to 1). Read only.
var shown: bool = false
var on_bodies: float = 0.0
var _world: int = 0
var _views: PackedVector4Array = PackedVector4Array()
var _delta: float = 0.0
var _begun: bool = false
var _task: int = -1
var _job: Callable = _work
var _rooms_shown: PackedFloat32Array = PackedFloat32Array()
## The room out of view looked at this frame (`_look_round`).
var _turn: int = 0
## The views' boxes, NEAR round them.
var _reach: Array[Rect2] = []
var _handed: Dictionary[StringName, Texture2D] = {}
var _told: float = -1.0
## The two pictures handed over, and what is put into them: the bodies' places over the rows, ACROSS beside each other;
## the squares over the bodies' shapes, 32 of its bits a texel.
var _row_image: Image = Image.create_empty(ActorsScript.ACTORS + 1, STANDS + RowsScript.ROWS / ACROSS, false, Image.FORMAT_RGBAF)
var _cell_image: Image = Image.create_empty(CELLS_WIDE, RowsScript.CELLS_Y + DRAWN_ROWS, false, Image.FORMAT_RGBA8)
var _stands_part: Image = Image.create_empty(ActorsScript.ACTORS + 1, STANDS, false, Image.FORMAT_RGBAF)
var _rows_part: Image = Image.create_empty(ACROSS * RowsScript.WIDE / 4, RowsScript.ROWS / ACROSS, false, Image.FORMAT_RGBAF)
var _row_upload: TextureUpload = TextureUpload.new()
var _cell_upload: TextureUpload = TextureUpload.new()


## Once a frame, `delta` seconds on, once the bodies' small shadows were stepped: the things' shades of `lit`, and those
## of the bodies of `table` near a view (`near`, `seen`), of the sprites `worn` lists (null: no body is lit), as much as
## `shadows` says (null: they throw none). `fall_on_bodies`: whether they lie on what stands there.
func step(delta: float, lit: LitShadesScript, table: ActorsView, near: NearBodiesScript, seen: ViewBoxesScript, worn: LitBodiesScript, shadows: BodyShadowsScript, fall_on_bodies: bool, jobs: FeelJobsScript = null) -> void:
	finish()
	if lit.rooms.worlds != _world:
		_world = lit.rooms.worlds
		bodies.clear()
		_rooms_shown.clear()
	_take_views(seen)
	if worn != null:
		worn.numbered = fall_on_bodies and not lit.rooms.rooms.is_empty()
	var show: bool = _look_round(lit.rooms, delta)
	if show != shown:
		shown = show
		on_bodies = 1.0 if fall_on_bodies else 0.0
		if not show:
			bodies.clear()
	on_bodies = move_toward(on_bodies, 1.0 if fall_on_bodies else 0.0, delta / FADE)
	if not show:
		_tell(0.0)
		return
	bodies.step(table, near, seen, worn, shadows)
	rows.views = _views
	rows.rooms = lit.rooms.rows
	rows.thing_rows = lit.rows
	rows.thing_quads = lit.quads
	rows.thing_rooms = lit.room_of
	if lit.pictures.page != null:
		rows.pictures = lit.pictures.pixels()
		rows.pictures_wide = lit.pictures.page.get_width()
	_hand(&"room_shade_pictures", lit.pictures.upload.texture)
	_hand(&"room_shade_floors", lit.rooms.upload.texture)
	_delta = delta
	_begun = true
	_task = jobs.start(_job) if jobs != null else -1
	if _task < 0:
		_work()


func _work() -> void:
	rows.work(_delta)
	# (Each part's image is let go of its array's bytes before that is written again: `work` writes the other of the two.)
	_stands_part.set_data(ActorsScript.ACTORS + 1, STANDS, false, Image.FORMAT_RGBAF, rows.stands.to_byte_array())
	_rows_part.set_data(ACROSS * RowsScript.WIDE / 4, RowsScript.ROWS / ACROSS, false, Image.FORMAT_RGBAF, rows.rows.to_byte_array())
	_row_image.blit_rect(_stands_part, Rect2i(0, 0, ActorsScript.ACTORS + 1, STANDS), Vector2i.ZERO)
	_row_image.blit_rect(_rows_part, Rect2i(0, 0, ACROSS * RowsScript.WIDE / 4, RowsScript.ROWS / ACROSS), Vector2i(0, STANDS))
	_cell_image.blit_rect(Image.create_from_data(CELLS_WIDE, RowsScript.CELLS_Y, false, Image.FORMAT_RGBA8, rows.cells), Rect2i(0, 0, CELLS_WIDE, RowsScript.CELLS_Y), Vector2i.ZERO)
	_cell_image.blit_rect(Image.create_from_data(CELLS_WIDE, DRAWN_ROWS, false, Image.FORMAT_RGBA8, rows.drawn), Rect2i(0, 0, CELLS_WIDE, DRAWN_ROWS), Vector2i(0, RowsScript.CELLS_Y))


## What `step` began, waited for and handed over: just before the frame is drawn (nothing begun: nothing done).
func finish() -> void:
	if not _begun:
		return
	_begun = false
	if _task >= 0:
		FeelJobsScript.wait(_task)
		_task = -1
	# Not held on to, or their writers would copy them.
	rows.thing_rows = PackedFloat32Array()
	rows.thing_quads = PackedVector2Array()
	rows.thing_rooms = PackedInt32Array()
	rows.rooms = PackedFloat32Array()
	_hand(&"room_shade_cells", _cell_upload.hand(_cell_image))
	_hand(&"room_shade_rows", _row_upload.hand(_row_image))
	_tell(1.0 + on_bodies)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		FeelJobsScript.wait(_task)


## Nothing shown from now on (Feel leaves).
func let_go() -> void:
	finish()
	_tell(0.0)


func _tell(on: float) -> void:
	if on != _told:
		_told = on
		RenderingServer.global_shader_parameter_set(ON, on)


func _hand(to: StringName, texture: Texture2D) -> void:
	if texture != null and _handed.get(to) != texture:
		_handed[to] = texture
		RenderingServer.global_shader_parameter_set(to, texture)


func _take_views(seen: ViewBoxesScript) -> void:
	var count: int = 0
	var most: int = seen.count if seen != null else 0
	if _views.size() != most:
		_views.resize(most)
	for k in most:
		var box: Rect2 = seen.boxes[k]
		if box.has_area():
			_views[count] = Vector4(box.position.x, box.position.y, box.end.x, box.end.y)
			count += 1
	if count != most:
		_views.resize(count)


## Whether a room with a low light comes near a view (no view: whether there is one). A floor shows its shades once it is
## baked (its own shader draws them): near a view they ease in from there; one of the others a frame is looked at too.
func _look_round(rooms: RoomsScript, delta: float) -> bool:
	var any: bool = false
	_rooms_shown.resize(rooms.rooms.size())
	_turn = (_turn + 1) % maxi(rooms.rooms.size(), 1)
	_reach.clear()
	for view: Vector4 in _views:
		_reach.append(Rect2(view.x, view.y, view.z - view.x, view.w - view.y).grow(NEAR))
	for number: int in rooms.rooms:
		var room: RoomsScript.LitRoom = rooms.rooms[number]
		var near: bool = _reach.is_empty()
		for reach: Rect2 in _reach:
			near = near or reach.intersects(room.box)
		any = any or near
		if not near and room.index != _turn:
			continue
		var to: float = 1.0 if FloorBakeScript.is_baked(room.layout.get_ref() as Node) else 0.0
		var now: float = _rooms_shown[room.index]
		if now != to:
			now = move_toward(now, to, delta / FADE) if near and to > 0.0 else to
			_rooms_shown[room.index] = now
			rooms.rows[room.index * RoomsScript.ROW + RoomsScript.R_SHOWN] = smoothstep(0.0, 1.0, now)
	return any
