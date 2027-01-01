extends Sprite2D
## The fire on one room's ground (`ground_fire.gdshader`): all its burning cover, of whatever kind, as one sheet
## of flame. A cover state says how high its cells burn (`CoverState.flames`); `cover.gd` tells each cell's change
## (`show_cell`) and hands the picture over once a frame (`hand`). It knows cells and heights, never kinds.
##
## The picture is a byte a cell, the cell's height now: it goes to what its state says over RISE or FALL seconds, so
## fire catches and dies down, never jumps, whatever moment a cell changes at. Cells lie PAD in from the picture's
## sides, so flames at the room's edge stand over it and none begins past it. Only the box of the cells that burn is
## drawn, and nothing while none does. View only; nothing is worked out or handed over while no cell changes.

const SHADER: Shader = preload("res://gameplay/feel/ground_fire.gdshader")
## What its flames are read from (tools/ground_fire_art.py).
const HEARTHS: Texture2D = preload("res://gameplay/feel/ground_fire_hearths.png")
const GRAIN: Texture2D = preload("res://gameplay/feel/ground_fire_grain.png")

## The seconds a cell takes from not burning to burning in full, and back.
const RISE: float = 0.15
const FALL: float = 0.5
## The cells the picture goes on past the grid, and how far past the cells that burn it is drawn: up (its flames)
## and to the other sides (what its smooth shape spreads).
const PAD: int = 2
const OVER: int = 2
const ROUND: int = 1

var _columns: int = 0
var _picture: Image = null
var _upload: TextureUpload = TextureUpload.new()
## Each cell's height as its last change began, what it goes to, and when that was (Feel's clock).
var _from: PackedFloat32Array = PackedFloat32Array()
var _goal: PackedFloat32Array = PackedFloat32Array()
var _since: PackedFloat32Array = PackedFloat32Array()
## The cells on their way to what they go to (each once: `_eases`): only those are worked out again.
var _easing: PackedInt32Array = PackedInt32Array()
var _eases: PackedByteArray = PackedByteArray()
## Whether a cell burns or still dies down, and how many do in each of the picture's columns and rows: their box.
var _burns: PackedByteArray = PackedByteArray()
var _in_column: PackedInt32Array = PackedInt32Array()
var _in_row: PackedInt32Array = PackedInt32Array()


## The ground of `laid`, nothing burning.
func lay(laid: CoverLayout) -> void:
	_columns = maxi(laid.columns, 1)
	var rows: int = maxi(laid.rows, 1)
	var cells: int = _columns * rows
	_from.resize(cells)
	_from.fill(0.0)
	_goal.resize(cells)
	_goal.fill(0.0)
	_since.resize(cells)
	_since.fill(0.0)
	_eases.resize(cells)
	_eases.fill(0)
	_easing.resize(0)
	_burns.resize(cells)
	_burns.fill(0)
	_in_column.resize(_columns + 2 * PAD)
	_in_column.fill(0)
	_in_row.resize(rows + 2 * PAD)
	_in_row.fill(0)
	_picture = Image.create_empty(_columns + 2 * PAD, rows + 2 * PAD, false, Image.FORMAT_L8)
	centered = false
	region_enabled = true
	position = laid.origin - Vector2.ONE * float(PAD * CoverLayout.CELL)
	scale = Vector2.ONE * float(CoverLayout.CELL)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture = _upload.hand(_picture)
	var made := ShaderMaterial.new()
	made.shader = SHADER
	var fire: PackedColorArray = Palette.shades_of(&"fire")
	made.set_shader_parameter(&"shades", PackedColorArray([fire[0], fire[1], fire[2], Palette.shades_of(&"spark")[2]]))
	made.set_shader_parameter(&"corner", position)
	made.set_shader_parameter(&"hearths", HEARTHS)
	made.set_shader_parameter(&"grains", GRAIN)
	material = made
	visible = false


## Its flames played in full, or in slow frames (the effects' Low row).
func set_shimmer(on: bool) -> void:
	(material as ShaderMaterial).set_shader_parameter(&"shimmer", on)


## Cell `cell` burns `high` (0: not) from Feel's clock `now` on.
func show_cell(cell: int, high: float, now: float) -> void:
	if cell < 0 or cell >= _goal.size() or is_equal_approx(_goal[cell], high):
		return
	_from[cell] = height_of(cell, now)
	_goal[cell] = high
	_since[cell] = now
	if _eases[cell] == 0:
		_eases[cell] = 1
		_easing.append(cell)


## How high cell `cell` burns at Feel's clock `now`.
func height_of(cell: int, now: float) -> float:
	var goal: float = _goal[cell]
	return move_toward(_from[cell], goal, maxf(now - _since[cell], 0.0) / (RISE if goal > _from[cell] else FALL))


## Whether `hand` would change nothing.
func is_settled() -> bool:
	return _easing.is_empty()


## The picture at Feel's clock `now`, handed over while any cell catches or dies down.
func hand(now: float) -> void:
	if _easing.is_empty():
		return
	var kept: int = 0
	for cell in _easing:
		var height: float = height_of(cell, now)
		var at := Vector2i(cell % _columns + PAD, cell / _columns + PAD)
		_picture.set_pixelv(at, Color(height, height, height))
		var burns: int = 1 if height > 0.0 or _goal[cell] > 0.0 else 0
		if burns != _burns[cell]:
			_in_column[at.x] += burns - _burns[cell]
			_in_row[at.y] += burns - _burns[cell]
			_burns[cell] = burns
		if height == _goal[cell]:
			_eases[cell] = 0
			continue
		_easing[kept] = cell
		kept += 1
	_easing.resize(kept)
	texture = _upload.hand(_picture)
	_fit()


## What is drawn, cut to the box of the cells that burn.
func _fit() -> void:
	var low := Vector2i(_first(_in_column), _first(_in_row))
	visible = low.x >= 0
	if visible:
		var high := Vector2i(_last(_in_column), _last(_in_row)) + Vector2i.ONE
		low -= Vector2i(ROUND, OVER)
		high += Vector2i(ROUND, ROUND)
		region_rect = Rect2(low, high - low)
		offset = Vector2(low)


## The first and the last place of `counts` that holds any (-1: none).
static func _first(counts: PackedInt32Array) -> int:
	for at in counts.size():
		if counts[at] > 0:
			return at
	return -1


static func _last(counts: PackedInt32Array) -> int:
	for at in range(counts.size() - 1, -1, -1):
		if counts[at] > 0:
			return at
	return -1
