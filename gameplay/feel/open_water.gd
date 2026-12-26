class_name OpenWater
extends RefCounted
## How open the water of a flat cover look is round each place, 0 to 1 (`cover_flat.gd`), as a small picture
## the shader reads once a pixel (`cover_flat.gdshader`, `openness`): the light and shade on a sea narrow
## toward a shore by it. Worked out here, not in the shader, since a sea fills the screen (the owner's web
## build at 4K).
##
## A texel stands for PITCH x PITCH cells. A cell's water counts for the four texels round it by how near it
## is, so nothing has an edge at a texel's; what lies past the grid counts as nothing, so a sea goes on past
## it. A texel goes slowly to what its water says (IN and OUT seconds from end to end), so nothing on the sea
## jumps as it comes or goes. Drawn only; nothing is done or handed over while nothing changes.

const PITCH: int = 3
const IN: float = 2.0
const OUT: float = 1.0

## The picture, a byte a texel.
var picture: Image = null
var columns: int = 0
var rows: int = 0
## How much of each texel is water, all it could hold, and how open it is shown.
var _held: PackedFloat32Array = PackedFloat32Array()
var _whole: PackedFloat32Array = PackedFloat32Array()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _cell_columns: int = 0
var _upload: TextureUpload = TextureUpload.new()
var _easing: bool = false
var _at: float = 0.0


## A grid of `cell_columns` x `cell_rows` cells, all water (`full`) or none, at Feel's clock `now`.
func lay(cell_columns: int, cell_rows: int, full: bool, now: float) -> void:
	_cell_columns = cell_columns
	columns = (cell_columns - 1) / PITCH + 2
	rows = (cell_rows - 1) / PITCH + 2
	_held.resize(columns * rows)
	_held.fill(0.0)
	for cell in cell_columns * cell_rows:
		_count(cell, 1.0)
	_whole = _held.duplicate()
	_shown.resize(columns * rows)
	_shown.fill(1.0 if full else 0.0)
	if not full:
		_held.fill(0.0)
	picture = Image.create_empty(columns, rows, false, Image.FORMAT_L8)
	picture.fill(Color.WHITE if full else Color.BLACK)
	_easing = false
	_at = now


## Water stands on `cell` from now on (`stands`), or no longer. Told once a change.
func change(cell: int, stands: bool) -> void:
	_count(cell, 1.0 if stands else -1.0)
	_easing = true


## The picture's texture at Feel's clock `now`, a step nearer to what the water says.
func hand(now: float) -> ImageTexture:
	var delta: float = maxf(now - _at, 0.0)
	_at = now
	if _easing:
		_easing = false
		for at in _shown.size():
			var goal: float = clampf(_held[at] / _whole[at], 0.0, 1.0) if _whole[at] > 0.0 else 0.0
			if is_equal_approx(_shown[at], goal):
				continue
			_shown[at] = move_toward(_shown[at], goal, delta / (IN if goal > _shown[at] else OUT))
			picture.set_pixel(at % columns, at / columns, Color(_shown[at], _shown[at], _shown[at]))
			_easing = true
		if _easing:
			return _upload.hand(picture)
	return _upload.texture if _upload.texture != null else _upload.hand(picture)


## Nothing eased until Feel's clock `now`: what changes next eases from then.
func still_until(now: float) -> void:
	if not _easing:
		_at = now


## How open the texel over `cell` is shown (for tests).
func shown_at(cell: int) -> float:
	return _shown[cell / _cell_columns / PITCH * columns + cell % _cell_columns / PITCH]


## Whether anything still eases.
func is_easing() -> bool:
	return _easing


## `cell`'s water added to the four texels round its middle. A texel's own place is its first cell's corner.
func _count(cell: int, sign_of: float) -> void:
	var x: int = cell % _cell_columns
	var y: int = cell / _cell_columns
	var over: float = (float(x % PITCH) + 0.5) / float(PITCH)
	var down: float = (float(y % PITCH) + 0.5) / float(PITCH)
	var at: int = y / PITCH * columns + x / PITCH
	_held[at] += sign_of * (1.0 - over) * (1.0 - down)
	_held[at + 1] += sign_of * over * (1.0 - down)
	_held[at + columns] += sign_of * (1.0 - over) * down
	_held[at + columns + 1] += sign_of * over * down
