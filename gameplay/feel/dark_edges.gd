extends RefCounted
## How dark a hall is at each point of a laid world, running softly over its edge as its light does
## (`NearestRooms.softened`, the picture the light is drawn from): 1 in a dark hall, 0 in a lit room, between
## the two over about three cells where they meet. So what is drawn over the dark (`dark_halls.gd`) fades
## with the dark itself. View only.

const NearestRoomsScript := preload("res://gameplay/feel/nearest_rooms.gd")

const VIEW_ONLY: bool = true

var _corner: Vector2 = Vector2.ZERO
var _cell: float = NearestRoomsScript.CELL
var _columns: int = 0
var _rows: int = 0
## Two numbers a cell, row by row: its share of dark, and the light there where nothing lights it.
var _cells: PackedFloat32Array = PackedFloat32Array()


## The rooms of `nearest`, whose numbers are places in `ambients` (each look's own light) and `is_dark`.
func _init(nearest: NearestRoomsScript, ambients: PackedFloat32Array, is_dark: PackedByteArray) -> void:
	var colours := PackedColorArray()
	for look in ambients.size():
		colours.append(Color(float(is_dark[look]), ambients[look], 0.0))
	_corner = nearest.corner
	_cell = nearest.cell
	_columns = nearest.columns
	_rows = nearest.rows
	var image: Image = nearest.softened(colours)
	image.convert(Image.FORMAT_RGF)
	_cells = image.get_data().to_float32_array()


## At world point `at`: x the share of dark (0 to 1), y the rooms' own light there.
func at(point: Vector2) -> Vector2:
	var x: float = clampf((point.x - _corner.x) / _cell - 0.5, 0.0, float(_columns - 1))
	var y: float = clampf((point.y - _corner.y) / _cell - 0.5, 0.0, float(_rows - 1))
	var column: int = mini(int(x), _columns - 2)
	var row: int = mini(int(y), _rows - 2)
	var first: int = (row * _columns + column) * 2
	var above: Vector2 = _of(first).lerp(_of(first + 2), x - column)
	var below: Vector2 = _of(first + _columns * 2).lerp(_of(first + _columns * 2 + 2), x - column)
	return above.lerp(below, y - row)


func _of(first: int) -> Vector2:
	return Vector2(_cells[first], _cells[first + 1])
