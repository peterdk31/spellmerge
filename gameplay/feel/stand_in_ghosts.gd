extends Node2D
## The stand-ins' and echoes' drawing (`stand_ins.gd`; the owner, 2026-12-17: "Batch those next (one
## shared ghost shader)"): every copy of a body and every staff form they show is an instance of a
## batch drawn by one shader (core/projectiles/staff_ghost.gdshader), never a node and a material
## each. There is a batch a sheet (a texture: a staff's head sheet), drawing the copies on that sheet
## and, each in place of its own copy, the forms on their staffs (a hammer, a spear, a scythe, a flail, a bazooka, a chakram,
## claws, a katana, a whip's handle: each its row of numbers in `rows`, which the shader reads as its form's own shader
## and its staff's forms' node read their uniforms: the copy reshaping into the form and handing over
## to it, `StaffMorph`, so a copy in a form is drawn by its form alone, `copy_row`) and a whip's lash
## (its strokes and points its row), in the order a stand-in node each drew them. So a crowd of
## stand-ins is a draw a sheet.
##
## A frame: `begin`, then each copy (`add_copy`; a copy in a form instead its numbers, `copy_row`),
## form (`add_form`, its row written by `write_row` while it is placed, kept while it goes) and lash
## (`add_lash`) in the order they are drawn, then `finish`, which hands the batches their instances and the rows their texture. Nothing
## is allocated a frame but a batch's or the rows' room when more show than ever (pooled, kept).

const BatchesScript := preload("res://core/projectiles/batches.gd")
const SHADER: Shader = preload("res://core/projectiles/staff_ghost.gdshader")

## The kinds of a batch's forms (GHOST_* in the shader): each shader form, and a whip's lash.
const GHOST_KINDS: Dictionary = {&"hammer": 1, &"spear": 2, &"scythe": 3, &"flail": 4, &"wrecker": 4, &"bazooka": 6, &"claws": 7, &"chakram": 8, &"whip": 9, &"katana": 10}
const GHOST_LASH: int = 5
## Floats an instance: its transform (2D: x, y and origin in two rows of four), its colour and its
## custom data.
const STRIDE: int = 16
## RGBA float texels a form's row (the shader's `ghost_row`): its amount, size, glow and squash; its
## way, reach and count of infusions; its glow's colour and fade; its hammer's kept point (its striking end) and its
## flail's ball; its infusions (four at most); from ROW_COPY its copy's look (tint and opacity; dissolve,
## glow, own colours and frame code) and its sprite's rect, at ROW_HAFT its haft, from ROW_OUTLINE its
## outline's stations, at ROW_SCALE its sprite's scale, from ROW_STAFF its staff's own outline
## (`StaffMorph.profile`; the shader's).
## A lash's from LASH_AT on (`add_lash`; a whip's form, its handle, is the row's start): its five
## strokes' widths, its thick and cracker segments, its fade, the cracker's colour, then its points in
## the world, two a texel from LASH_POINTS_AT.
const ROW_TEXELS: int = 52
const LASH_AT: int = 32
const ROW_INFUSIONS_MOST: int = 4
const ROW_COPY: int = 8
const ROW_HAFT: int = 11
const ROW_OUTLINE: int = 12
const ROW_SCALE: int = 20
const ROW_STAFF: int = 21
const LASH_POINTS_AT: int = 3
## Where the mesh's lash quads start (their VERTEX x; the shader's LASH_QUADS).
const LASH_QUADS: float = 16.0
## Instances a batch has room for at first, and rows the forms' texture has.
const ROOM_START: int = 16

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true


## One batch: its node, its instances' floats and how many are written this frame.
class Batch extends RefCounted:
	var node: MultiMeshInstance2D = null
	var rows: PackedFloat32Array = PackedFloat32Array()
	var count: int = 0
	var shown: int = 0


## The sheets' batches by texture.
var _sheets: Dictionary = {}
var _mesh: ArrayMesh = null
## How many copies and forms (a lash each) are written this frame.
var _copies_drawn: int = 0
var _forms_drawn: int = 0
## The forms' rows, and their texture (written through its own upload, as Feel's textures are).
var _rows: Image = null
var _upload: TextureUpload = TextureUpload.new()
var _rows_changed: bool = false
var _rows_texture: Texture2D = null
## For each row a lash was laid in: its lash's `changes` then, plus 1 (0: none laid).
var _lash_changes: PackedInt64Array = PackedInt64Array()
## For each row the form and size its outline and haft were written for (written again on a change),
## and the outline's room (reused).
var _outline_forms: Array[StringName] = []
var _outline_sizes: PackedFloat32Array = PackedFloat32Array()
var _outline: PackedVector4Array = PackedVector4Array()


func _init() -> void:
	name = "Ghosts"
	_mesh = _unit_quad()
	_rows = Image.create_empty(ROW_TEXELS, ROOM_START, false, Image.FORMAT_RGBAF)


## A frame's drawing begins: no instance yet.
func begin() -> void:
	for texture: Texture2D in _sheets:
		(_sheets[texture] as Batch).count = 0
	_copies_drawn = 0
	_forms_drawn = 0


## The copy `sprite` (its texture, frames, rect and flip) drawn where `place` puts its rect (its
## parent's place times its own transform), its pixels turning `tint` as it falls `dissolve` apart,
## glowing `glow`, `alpha` opaque; with `own_colours` its warm pixels keep their colours (an echo).
func add_copy(sprite: Sprite2D, place: Transform2D, tint: Color, alpha: float, dissolve: float, glow: float, own_colours: bool) -> void:
	if sprite.texture == null:
		return
	var batch: Batch = _sheet_of(sprite)
	var rect: Rect2 = sprite.get_rect()
	var drawn: Transform2D = place * Transform2D(0.0, rect.size, 0.0, rect.position)
	var code: float = float(sprite.frame + 1) * (-1.0 if sprite.flip_h else 1.0)
	_write(batch, drawn, Color(tint.r, tint.g, tint.b, alpha), Color(dissolve, glow, 1.0 if own_colours else 0.0, code))
	_copies_drawn += 1


## A form of the kind `form` (one of GHOST_KINDS) on the staff `on` (its copy's sprite: drawn in its sheet's
## batch, over it), drawn from row `row`, in a square `extent` each way round the grip at `grip`.
func add_form(on: Sprite2D, form: StringName, row: int, grip: Vector2, extent: float) -> void:
	# Upright: a stand-in's staff is never turned (`StandIns._place`), so the shader's square is in the
	# world's axes. A turned one would need its turn here and in the shader.
	var drawn := Transform2D(0.0, Vector2.ONE * extent * 2.0, 0.0, grip - Vector2.ONE * extent)
	_write(_sheet_of(on), drawn, Color.WHITE, Color(float(GHOST_KINDS[form]), float(row), 0.0, 0.0))
	_forms_drawn += 1


## Row `row`'s numbers (the shader's `ghost_row`): the form `form` `amount` formed, `size` big, glowing
## `glow` in `colour`, `alpha` opaque, its staff's tip `tip` from the grip, squashed `squash`; its
## kept point `down` (a hammer's striking end, `StaffHammer.kept`) and its ball at `head` (a flail's; a chakram's ring); its `infusions`; its outline
## and haft (a whip's lash keeps its own texels, from LASH_AT) (`StaffForms.outline`, `haft`), written when its form or size changed.
func write_row(row: int, form: StringName, amount: float, size: float, glow: float, squash: float, tip: Vector2, colour: Color, alpha: float, down: Vector2, head: Vector2, infusions: PackedColorArray) -> void:
	_room_for_row(row)
	if _outline_forms[row] != form or _outline_sizes[row] != size:
		_outline_forms[row] = form
		_outline_sizes[row] = size
		StaffForms.outline(form, size, _outline)
		for n in StaffMorph.STATIONS:
			var station: Vector4 = _outline[n]
			_rows.set_pixel(ROW_OUTLINE + n, row, Color(station.x, station.y, station.z, station.w))
		var haft: Vector4 = StaffForms.haft(form, size)
		_rows.set_pixel(ROW_HAFT, row, Color(haft.x, haft.y, haft.z, haft.w))
	var dir: Vector2 = tip.normalized() if not tip.is_zero_approx() else Vector2.RIGHT
	var count: int = mini(infusions.size(), ROW_INFUSIONS_MOST)
	_rows.set_pixel(0, row, Color(amount, size, glow, squash))
	_rows.set_pixel(1, row, Color(dir.x, dir.y, tip.length(), float(count)))
	_rows.set_pixel(2, row, Color(colour.r, colour.g, colour.b, alpha))
	_rows.set_pixel(3, row, Color(down.x, down.y, head.x if head.is_finite() else 0.0, head.y if head.is_finite() else 0.0))
	for n in count:
		_rows.set_pixel(4 + n, row, infusions[n])
	_rows_changed = true


## Row `row`'s copy, drawn by its form reshaping (in place of `add_copy`, with its numbers): `sprite`,
## its pixels turning `tint` as it falls `dissolve` apart, glowing `glow`, `alpha` opaque; with
## `own_colours` its warm pixels keep their colours (an echo).
func copy_row(row: int, sprite: Sprite2D, tint: Color, alpha: float, dissolve: float, glow: float, own_colours: bool) -> void:
	_room_for_row(row)
	var rect: Rect2 = sprite.get_rect()
	var code: float = float(sprite.frame + 1) * (-1.0 if sprite.flip_h else 1.0)
	_rows.set_pixel(ROW_COPY, row, Color(tint.r, tint.g, tint.b, alpha))
	_rows.set_pixel(ROW_COPY + 1, row, Color(dissolve, glow, 1.0 if own_colours else 0.0, code))
	_rows.set_pixel(ROW_COPY + 2, row, Color(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	_rows.set_pixel(ROW_SCALE, row, Color(sprite.scale.x, sprite.scale.y, 0.0, 0.0))
	var staff: PackedVector4Array = StaffMorph.profile(sprite)
	for n in StaffMorph.PROFILE_TEXELS:
		var pair: Vector4 = staff[n]
		_rows.set_pixel(ROW_STAFF + n, row, Color(pair.x, pair.y, pair.z, pair.w))
	_rows_changed = true
	_copies_drawn += 1


## Row `row` drawn `amount` formed and `alpha` opaque, the rest as it was written (a form going).
func fade_row(row: int, amount: float, alpha: float) -> void:
	var made: Color = _rows.get_pixel(0, row)
	var glow: Color = _rows.get_pixel(2, row)
	if made.r == amount and glow.a == alpha:
		return
	made.r = amount
	glow.a = alpha
	_rows.set_pixel(0, row, made)
	_rows.set_pixel(2, row, glow)
	_rows_changed = true


## The lash `whip` on the staff `on` (as `add_form`), its grip at `at` in the world, `alpha`
## opaque: one instance, its numbers row `row` (its strokes' widths, which segments are thick and
## which the cracker, the cracker's colour, and its points from the grip, laid again only when the
## lash changed: `StaffWhip.changes`), whose quads in the mesh (`_unit_quad`) the shader puts on
## its strokes' segments as the lash's node's polylines draw them, in their order.
func add_lash(on: Sprite2D, row: int, whip: StaffWhip, at: Vector2, alpha: float) -> void:
	_room_for_row(row)
	if _lash_changes.size() <= row:
		_lash_changes.resize(_rows.get_height())
	if _lash_changes[row] != whip.changes() + 1 and whip.lay():
		_lash_changes[row] = whip.changes() + 1
		var points: PackedVector2Array = whip.laid_points()
		var hot: Color = whip.stroke_colour(StaffWhip.STROKES - 1)
		_rows.set_pixel(LASH_AT + 0, row, Color(whip.stroke_width(0), whip.stroke_width(1), whip.stroke_width(2), whip.stroke_width(3)))
		_rows.set_pixel(LASH_AT + 1, row, Color(whip.stroke_width(4), float(whip.stroke_to(1)), float(whip.stroke_from(StaffWhip.STROKES - 1)), 0.0))
		_rows.set_pixel(LASH_AT + 2, row, Color(hot.r, hot.g, hot.b, 0.0))
		for n in range(0, StaffWhip.SEGMENTS + 1, 2):
			var second: Vector2 = points[n + 1] if n < StaffWhip.SEGMENTS else points[n]
			_rows.set_pixel(LASH_AT + LASH_POINTS_AT + n / 2, row, Color(points[n].x, points[n].y, second.x, second.y))
		_rows_changed = true
	_write(_sheet_of(on), Transform2D(0.0, at), Color(1.0, 1.0, 1.0, alpha), Color(float(GHOST_LASH), float(row), 0.0, 0.0))
	_forms_drawn += 1


## Row `row` is another's now (a form's, or a lash laid anew): a lash there is laid again.
func forget_lash(row: int) -> void:
	if row < _lash_changes.size():
		_lash_changes[row] = 0


## Hands each batch its instances, and the rows their texture when they changed.
func finish() -> void:
	if _rows_changed:
		_rows_changed = false
		var texture: Texture2D = _upload.hand(_rows)
		if texture != _rows_texture:
			_rows_texture = texture
			for sheet: Texture2D in _sheets:
				_rows_on(_sheets[sheet] as Batch)
	for texture: Texture2D in _sheets:
		_hand(_sheets[texture] as Batch)


## How many instances the sheets' batches and the forms' batch draw now (for tests and the
## benchmark): [copies (a copy its form draws too), forms and strokes, batches drawing].
func drawn() -> Vector3i:
	var batches: int = 0
	for texture: Texture2D in _sheets:
		batches += 1 if (_sheets[texture] as Batch).count > 0 else 0
	return Vector3i(_copies_drawn, _forms_drawn, batches)


## The batches (for tests).
func batches() -> Array[MultiMeshInstance2D]:
	var all: Array[MultiMeshInstance2D] = []
	for texture: Texture2D in _sheets:
		all.append((_sheets[texture] as Batch).node)
	return all


func _hand(batch: Batch) -> void:
	var multimesh: MultiMesh = batch.node.multimesh
	if batch.count > 0 or batch.shown > 0:
		multimesh.visible_instance_count = batch.count
		if batch.count > 0:
			multimesh.buffer = batch.rows
	batch.shown = batch.count


func _write(batch: Batch, drawn: Transform2D, colour: Color, custom: Color) -> void:
	if batch.count >= batch.node.multimesh.instance_count:
		_grow(batch)
	var rows: PackedFloat32Array = batch.rows
	var i: int = batch.count * STRIDE
	rows[i] = drawn.x.x
	rows[i + 1] = drawn.y.x
	rows[i + 2] = 0.0
	rows[i + 3] = drawn.origin.x
	rows[i + 4] = drawn.x.y
	rows[i + 5] = drawn.y.y
	rows[i + 6] = 0.0
	rows[i + 7] = drawn.origin.y
	rows[i + 8] = colour.r
	rows[i + 9] = colour.g
	rows[i + 10] = colour.b
	rows[i + 11] = colour.a
	rows[i + 12] = custom.r
	rows[i + 13] = custom.g
	rows[i + 14] = custom.b
	rows[i + 15] = custom.a
	batch.count += 1


## Twice the room (its instances written again this frame from the first).
func _grow(batch: Batch) -> void:
	var multimesh: MultiMesh = batch.node.multimesh
	var room: int = maxi(multimesh.instance_count * 2, ROOM_START)
	multimesh.instance_count = room
	multimesh.visible_instance_count = 0
	batch.rows.resize(room * STRIDE)


## Room for row `row` in the rows (twice as many when it has none).
func _room_for_row(row: int) -> void:
	var height: int = _rows.get_height()
	if _outline_forms.size() < height:
		_outline_forms.resize(height)
		_outline_sizes.resize(height)
	if row < height:
		return
	while height <= row:
		height *= 2
	var grown: Image = Image.create_empty(ROW_TEXELS, height, false, Image.FORMAT_RGBAF)
	grown.blit_rect(_rows, Rect2i(0, 0, ROW_TEXELS, _rows.get_height()), Vector2i.ZERO)
	_rows = grown
	_outline_forms.resize(height)
	_outline_sizes.resize(height)


## The batch of `sprite`'s sheet, made the first time a copy on it shows.
func _sheet_of(sprite: Sprite2D) -> Batch:
	var batch: Batch = _sheets.get(sprite.texture, null)
	if batch != null:
		return batch
	batch = _make_batch(sprite.texture)
	(batch.node.material as ShaderMaterial).set_shader_parameter(&"ghost_frames", Vector2(sprite.hframes, sprite.vframes))
	_rows_on(batch)
	_sheets[sprite.texture] = batch
	return batch


## The forms' rows on `batch`'s material.
func _rows_on(batch: Batch) -> void:
	(batch.node.material as ShaderMaterial).set_shader_parameter(&"ghost_rows", _rows_texture)


func _make_batch(texture: Texture2D) -> Batch:
	var multimesh: MultiMesh = BatchesScript.multimesh()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _mesh
	multimesh.instance_count = ROOM_START
	multimesh.visible_instance_count = 0
	var node := MultiMeshInstance2D.new()
	node.multimesh = multimesh
	node.texture = texture
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_shape(material)
	node.material = material
	add_child(node)
	var batch := Batch.new()
	batch.node = node
	batch.rows.resize(ROOM_START * STRIDE)
	return batch


## The forms' shapes, from their scripts' constants (as each form's own node sets them).
static func _shape(material: ShaderMaterial) -> void:
	StaffHammer.shape(material)
	StaffSpear.shape(material)
	StaffScythe.shape(material)
	StaffFlail.shape(material)
	StaffBazooka.shape(material)
	StaffClaws.shape(material)
	StaffChakram.shape(material)
	StaffKatana.shape(material)
	StaffWhip.shape(material)


## The batches' mesh: a quad from 0 to 1, its UV the same (a copy, a form), then a lash's quads, a
## segment of each stroke in the order they are drawn (VERTEX x LASH_QUADS plus its segment, y its
## stroke; UV its corner), which the shader places from a lash's row (and folds away for the rest).
static func _unit_quad() -> ArrayMesh:
	var vertices := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
	var uvs := PackedVector2Array(vertices)
	for stroke in StaffWhip.STROKES:
		for k in StaffWhip.SEGMENTS:
			for corner: Vector2 in [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]:
				vertices.append(Vector2(LASH_QUADS + k, stroke))
				uvs.append(corner)
	var indices := PackedInt32Array()
	for quad in vertices.size() / 4:
		var first: int = quad * 4
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
