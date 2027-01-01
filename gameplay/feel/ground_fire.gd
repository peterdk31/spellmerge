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
## The cells that burn or still die down (each once: `_listed`).
var _burning: PackedInt32Array = PackedInt32Array()
var _listed: PackedByteArray = PackedByteArray()
var _easing: bool = false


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
	_listed.resize(cells)
	_listed.fill(0)
	_burning.resize(0)
	_easing = false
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
	_easing = true
	if _listed[cell] == 0:
		_listed[cell] = 1
		_burning.append(cell)


## How high cell `cell` burns at Feel's clock `now`.
func height_of(cell: int, now: float) -> float:
	var goal: float = _goal[cell]
	return move_toward(_from[cell], goal, maxf(now - _since[cell], 0.0) / (RISE if goal > _from[cell] else FALL))


## Whether `hand` would change nothing.
func is_settled() -> bool:
	return not _easing


## The picture at Feel's clock `now`, handed over while any cell catches or dies down.
func hand(now: float) -> void:
	if not _easing:
		return
	_easing = false
	var low := Vector2i(_picture.get_width(), _picture.get_height())
	var high := Vector2i.ZERO
	var kept: int = 0
	for cell in _burning:
		var height: float = height_of(cell, now)
		var at := Vector2i(cell % _columns + PAD, cell / _columns + PAD)
		_picture.set_pixelv(at, Color(height, height, height))
		_easing = _easing or height != _goal[cell]
		if height <= 0.0 and _goal[cell] <= 0.0:
			_listed[cell] = 0
			continue
		_burning[kept] = cell
		kept += 1
		low = low.min(at)
		high = high.max(at + Vector2i.ONE)
	_burning.resize(kept)
	texture = _upload.hand(_picture)
	visible = kept > 0
	if kept > 0:
		low -= Vector2i(ROUND, OVER)
		high += Vector2i(ROUND, ROUND)
		region_rect = Rect2(low, high - low)
		offset = Vector2(low)
