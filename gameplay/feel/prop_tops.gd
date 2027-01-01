class_name PropTops
extends RefCounted
## What the tall props hide of all that flies (the owner, 2026-12-24: "The shots should go behind the top
## of the pillar"). Shots, beams, lobs and their light are drawn over every body, a batch a look, so they
## cannot stand in the bodies' order; their shaders leave out the pixels a tall prop is drawn on where
## they pass behind it (core/projectiles/prop_tops.gdshaderinc). This hands them the props:
##
## - **the art** (`prop_tops_art`): which pixels of each picture are drawn, packed once a picture as a
##   prop that shows it first comes near;
## - **a column a sprite** (`prop_tops_rows`): where it stands, the top of what hits meet of its prop
##   (`PropBase.hurt_rect`; a thing whose line is above it passes behind), and its frame in the art;
## - **the cells** (`prop_tops_cells`): which columns may cover a cell of the world, up to PER_CELL. The
##   table goes round every CELLS cells, so it covers any world: a column says itself where it is.
##
## Only props near the views are held. The tables are written again when one of them came, went or changed;
## a drawing that only plays on (a candle's flame) has its column alone written. View only: nothing in the
## game reads it, and nothing is made a frame.

const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")

const VIEW_ONLY: bool = true

## The global uniforms (project.godot, `[shader_globals]`).
const ART: StringName = &"prop_tops_art"
const ROWS: StringName = &"prop_tops_rows"
const CELLS_MAP: StringName = &"prop_tops_cells"
const COUNT: StringName = &"prop_tops_count"
## A cell's side (world px), the cells round the table and the columns a cell holds
## (prop_tops.gdshaderinc: keep them equal).
const CELL: int = 32
const CELLS: int = 128
const PER_CELL: int = 4
## The columns there are: 0 is none, and a cell says one in a byte.
const MOST: int = 256
## How wide the art is, how tall at first and how tall it may grow (texels).
const ART_SIZE: int = 2048
const ART_FIRST: int = 512
const ART_MOST: int = 4096
## A thing is hidden from halfway between these over a prop's hit box (prop_tops.gdshaderinc's, which fades it).
const HIDDEN: float = 6.0
const SEEN: float = 3.0
## Below this a sprite that fades or a body that comes and goes hides nothing.
const SHOWN_FROM: float = 0.5
## The numbers that say what a sprite shows (`_look`): its texture, its frame, its place and its line.
const SIGNS: int = 5
## How far past a prop's body something is still on it (its capital, world px).
const ON_IT: float = 8.0
## What `_look` finds.
const SAME: int = 0
const PLAYED_ON: int = 1
const ANOTHER: int = 2

## The sprites that stand now, and the times the tables were written (tests). Read only.
var count: int = 0
var writes: int = 0
## Sprites a cell had no room for, the last time the cells were written, and pictures the art had none for (tests).
var left_out: int = 0
var not_packed: int = 0
var _art: Image = Image.create_empty(ART_SIZE, ART_FIRST, false, Image.FORMAT_R8)
var _rows: Image = Image.create_empty(MOST, 2, false, Image.FORMAT_RGBAF)
var _cells: Image = Image.create_empty(CELLS, CELLS, false, Image.FORMAT_RGBA8)
var _art_upload: TextureUpload = TextureUpload.new()
var _rows_upload: TextureUpload = TextureUpload.new()
var _cells_upload: TextureUpload = TextureUpload.new()
## Where the next picture goes, on square pages of ART_SIZE that lie in the art one under another, and where each lies
## (by its texture's instance).
var _packer: PagePacker = PagePacker.new(ART_SIZE, 0)
var _places: Dictionary[int, Vector2i] = {}
## The box round all that is ever drawn in a frame of it (its frame's own pixels).
var _used: Dictionary[int, Rect2i] = {}
## The near tall props' looks and the tops of their hit boxes over their feet, found again as the near
## bodies change; and what every sprite of theirs showed as the tables were last written.
var _looks: Array[PropLook] = []
var _tops: PackedFloat32Array = PackedFloat32Array()
var _changes: int = -1
## (Handed by `step` until the frame is drawn.)
var _table: ActorsView = null
var _near: NearBodiesScript = null
var _shown: PackedFloat64Array = PackedFloat64Array()
var _sprites: Array[Sprite2D] = []
var _standing: int = 0
## Each sprite's column, and scratch for the sprites asked for.
var _columns: PackedInt32Array = PackedInt32Array()
var _asked: Array[Sprite2D] = []


func _init() -> void:
	_shown.resize(MOST * SIGNS)
	_sprites.resize(MOST - 1)
	_asked.resize(MOST - 1)
	_columns.resize(MOST)


## Once a frame, after the near bodies are gathered: the tables are looked at just before the frame is drawn,
## as the props have moved their drawings on by then (one that breaks hides by its new shape at once).
func step(table: ActorsView, near: NearBodiesScript) -> void:
	_table = table
	_near = near
	if not RenderingServer.frame_pre_draw.is_connected(_before_draw):
		RenderingServer.frame_pre_draw.connect(_before_draw, CONNECT_ONE_SHOT)


func _before_draw() -> void:
	var table: ActorsView = _table
	var near: NearBodiesScript = _near
	_table = null
	_near = null
	if near != null:
		update(table, near)


## The tables written again when a tall prop near came, went, or shows something else.
func update(table: ActorsView, near: NearBodiesScript) -> void:
	if near.changes != _changes:
		_changes = near.changes
		_find(table, near)
	var change: int = _look()
	if change == ANOTHER:
		_write()
	elif change == PLAYED_ON:
		for at in _standing:
			_write_frame(at)
		RenderingServer.global_shader_parameter_set(ROWS, _rows_upload.hand(_rows))


func _find(table: ActorsView, near: NearBodiesScript) -> void:
	_looks.clear()
	_tops.clear()
	if table == null:
		return
	for at in near.count:
		var body: Actor = table.node_of(near.ids[at]) as Actor
		if body == null or body.prop == null or not body.prop.is_tall():
			continue
		for child: Node in body.get_children():
			if child is PropLook:
				_looks.append(child as PropLook)
				_tops.append(body.prop.hurt_rect().position.y)


## Looks at every sprite that stands: SAME as the tables have it, PLAYED_ON (another frame of the same
## drawings) or ANOTHER (a sprite, a picture or a place).
func _look() -> int:
	var asked: int = 0
	var change: int = SAME
	var stand: int = 0
	for at in _looks.size():
		var look: PropLook = _looks[at]
		if not is_instance_valid(look) or not look.is_inside_tree():
			continue
		var top: float = look.seen.place_seen().y + _tops[at] if look.seen != null else 0.0
		var first: int = asked
		asked = look.stand_into(_asked, asked)
		for n in range(first, asked):
			var sprite: Sprite2D = _asked[n]
			if not sprite.is_visible_in_tree() or sprite.texture == null or sprite.self_modulate.a * sprite.modulate.a < SHOWN_FROM:
				continue
			_sprites[stand] = sprite
			var sign: int = stand * SIGNS
			var place: Vector2 = sprite.global_position
			if _shown[sign] != sprite.texture.get_instance_id() or _shown[sign + 1] != place.x or _shown[sign + 2] != place.y or _shown[sign + 3] != top:
				change = ANOTHER
			elif _shown[sign + 4] != sprite.frame:
				change = maxi(change, PLAYED_ON)
			_shown[sign] = sprite.texture.get_instance_id()
			_shown[sign + 1] = place.x
			_shown[sign + 2] = place.y
			_shown[sign + 3] = top
			_shown[sign + 4] = sprite.frame
			stand += 1
	if stand != _standing:
		_standing = stand
		change = ANOTHER
	return change


func _write() -> void:
	writes += 1
	_cells.fill(Color(0.0, 0.0, 0.0, 0.0))
	count = 0
	left_out = 0
	var packed: int = _places.size()
	for at in _standing:
		var sprite: Sprite2D = _sprites[at]
		_columns[at] = 0
		if _place_of(sprite).x < 0:
			continue
		count += 1
		_columns[at] = count
		# (In the world: a part of a drawing is a child of the drawing, scaled already.)
		var detail: float = 1.0 / maxf(absf(sprite.global_scale.x), 0.001)
		# Where it rests: a lean of a pixel or two is not followed.
		var corner: Vector2 = Vector2(_shown[at * SIGNS + 1], _shown[at * SIGNS + 2]) + (sprite.offset - (Vector2(_frame_size(sprite)) * 0.5 if sprite.centered else Vector2.ZERO)) / detail
		_rows.set_pixel(count, 0, Color(corner.x, corner.y, _shown[at * SIGNS + 3], detail))
		_write_frame(at)
		var used: Rect2i = _used[_key_of(sprite.texture)]
		_cover(Rect2(corner + Vector2(used.position) / detail, Vector2(used.size) / detail), count)
	if _places.size() != packed:
		RenderingServer.global_shader_parameter_set(ART, _art_upload.hand(_art))
	if count > 0:
		RenderingServer.global_shader_parameter_set(ROWS, _rows_upload.hand(_rows))
		RenderingServer.global_shader_parameter_set(CELLS_MAP, _cells_upload.hand(_cells))
	RenderingServer.global_shader_parameter_set(COUNT, float(count))


## The frame that sprite `at` shows, into its column.
func _write_frame(at: int) -> void:
	if _columns[at] == 0:
		return
	var sprite: Sprite2D = _sprites[at]
	var size: Vector2i = _frame_size(sprite)
	var lies: Vector2i = _places[_key_of(sprite.texture)] + _laid(sprite) * size
	_rows.set_pixel(_columns[at], 1, Color(lies.x, lies.y, size.x, size.y))


## Where the frame `sprite` shows lies among its picture's, in frames: as in the picture, but for a strip too
## wide for the art, whose frames are laid in as many rows as they take.
static func _laid(sprite: Sprite2D) -> Vector2i:
	if sprite.texture.get_width() <= ART_SIZE:
		return sprite.frame_coords
	var a_row: int = maxi(ART_SIZE / _frame_size(sprite).x, 1)
	return Vector2i(sprite.frame % a_row, sprite.frame / a_row)


## `picture` as the art holds it: a strip too wide for it in rows (`_laid`).
static func _in_rows(picture: Image, sprite: Sprite2D) -> Image:
	if picture.get_width() <= ART_SIZE or sprite.vframes > 1:
		return picture
	var frame := Vector2i(picture.get_width() / sprite.hframes, picture.get_height())
	var a_row: int = ART_SIZE / frame.x
	if a_row < 1:
		return picture
	var rows: Image = Image.create_empty(a_row * frame.x, ceili(float(sprite.hframes) / a_row) * frame.y, false, picture.get_format())
	for i in sprite.hframes:
		rows.blit_rect(picture, Rect2i(Vector2i(i * frame.x, 0), frame), Vector2i(i % a_row, i / a_row) * frame)
	return rows


static func _frame_size(sprite: Sprite2D) -> Vector2i:
	return Vector2i(sprite.texture.get_width() / sprite.hframes, sprite.texture.get_height() / sprite.vframes)


## A picture's own key (the picture it was cut from, for one on a shared page).
static func _key_of(texture: Texture2D) -> int:
	return TexturePage.source_of(texture).get_instance_id()


## Column `column` told to every cell `box` lies in (a cell full already leaves it out).
func _cover(box: Rect2, column: int) -> void:
	for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
		for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			var cell := Vector2i(posmod(x, CELLS), posmod(y, CELLS))
			var held: Color = _cells.get_pixelv(cell)
			for k in PER_CELL:
				if held[k] == 0.0:
					held[k] = float(column) / 255.0
					_cells.set_pixelv(cell, held)
					break
				if k == PER_CELL - 1:
					left_out += 1


## Where the picture `sprite` shows lies in the art, packed the first time; (-1, -1) with no room or no pixels.
func _place_of(sprite: Sprite2D) -> Vector2i:
	var texture: Texture2D = sprite.texture
	var key: int = _key_of(texture)
	if _places.has(key):
		return _places[key]
	var found := Vector2i(-1, -1)
	var picture: Image = ArtPixels.image_of(texture)
	var laid: Image = _in_rows(picture, sprite) if picture != null else null
	if laid != null and laid.get_width() <= ART_SIZE:
		var size: Vector2i = laid.get_size()
		var spot: Vector3i = _packer.place(size)
		var at := Vector2i(spot.y, spot.x * ART_SIZE + spot.z)
		while spot.x >= 0 and at.y + size.y > _art.get_height() and _art.get_height() < ART_MOST:
			_art.crop(ART_SIZE, _art.get_height() * 2)
		if spot.x >= 0 and at.y + size.y <= _art.get_height():
			found = at
			var drawn: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
			drawn.fill(Color.WHITE)
			_art.blit_rect_mask(drawn, laid, Rect2i(Vector2i.ZERO, size), found)
	_places[key] = found
	if found.x < 0:
		not_packed += 1
		push_warning("PropTops: no room for %s: what flies behind it is drawn over it" % texture.resource_path)
		return found
	var frame: Vector2i = _frame_size(sprite)
	var used := Rect2i()
	for y in sprite.vframes:
		for x in sprite.hframes:
			var drawn_in: Rect2i = picture.get_region(Rect2i(Vector2i(x, y) * frame, frame)).get_used_rect()
			if drawn_in.has_area():
				used = drawn_in if not used.has_area() else used.merge(drawn_in)
	_used[key] = used
	return found


## How high over its feet `at` is on `body`, when that is a tall prop; -1 for anything else. What a tall
## prop gives off itself (its dust, its flame) is thrown from that high, so it flies on the
## line of the prop's own feet and is never hidden by it.
static func height_on(body: Object, at: Vector2) -> float:
	var actor := body as Actor
	if actor == null or actor.prop == null or not actor.prop.is_tall():
		return -1.0
	return maxf(actor.seen.place_seen().y - at.y, 0.0)


## `height_on` for something shown at `at` by the actor `body`, which may be anywhere (a tall prop that casts):
## -1 unless it is on the prop itself.
static func height_at(body: Object, at: Vector2) -> float:
	var actor := body as Actor
	if actor == null or actor.prop == null or not actor.prop.body_rect().grow(ON_IT).has_point(at - actor.seen.place_seen()):
		return -1.0
	return height_on(actor, at)


## Whether a prop hides, at the world's `at`, a thing that flies on `line` (the shader's `tops_shown_at`,
## its cells and its art). A few a frame at most: `PartyRings`, and tests.
func hides(at: Vector2, line: float) -> bool:
	var cell: Color = _cells.get_pixel(posmod(floori(at.x / CELL), CELLS), posmod(floori(at.y / CELL), CELLS))
	for k in PER_CELL:
		var column: int = roundi(cell[k] * 255.0)
		if column == 0 or count == 0:
			continue
		var stands: Color = _rows.get_pixel(column, 0)
		var art: Color = _rows.get_pixel(column, 1)
		var pixel := Vector2i(((at - Vector2(stands.r, stands.g)) * stands.a).floor())
		if Rect2i(Vector2i.ZERO, Vector2i(int(art.b), int(art.a))).has_point(pixel) and stands.b - line >= (HIDDEN + SEEN) * 0.5 and _art.get_pixelv(Vector2i(int(art.r), int(art.g)) + pixel).r > 0.5:
			return true
	return false
