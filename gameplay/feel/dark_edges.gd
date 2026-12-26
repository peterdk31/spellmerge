extends RefCounted
## How dark a hall is at each point of a laid world, running softly over its edge as its light does
## (`NearestRooms.softened`, the picture the light is drawn from): 1 in a dark hall, 0 in a lit room, between
## the two over about three cells where they meet. So what is drawn over the dark (`dark_halls.gd`) fades
## with the dark itself. View only.

const NearestRoomsScript := preload("res://gameplay/feel/nearest_rooms.gd")

const VIEW_ONLY: bool = true

## The numbers of a lit room and a dark hall.
const LIT: int = 0
const DARK: int = 1

var _corner: Vector2 = Vector2.ZERO
var _cell: float = NearestRoomsScript.CELL
var _columns: int = 0
var _rows: int = 0
## A cell's share of dark, row by row.
var _cells: PackedFloat32Array = PackedFloat32Array()


## The rooms of `nearest`, each numbered LIT or DARK.
func _init(nearest: NearestRoomsScript) -> void:
	_corner = nearest.corner
	_cell = nearest.cell
	_columns = nearest.columns
	_rows = nearest.rows
	var image: Image = nearest.softened(PackedColorArray([Color.BLACK, Color.WHITE]))
	image.convert(Image.FORMAT_RF)
	_cells = image.get_data().to_float32_array()


## The share of dark (0 to 1) at world point `point`.
func at(point: Vector2) -> float:
	var x: float = clampf((point.x - _corner.x) / _cell - 0.5, 0.0, float(_columns - 1))
	var y: float = clampf((point.y - _corner.y) / _cell - 0.5, 0.0, float(_rows - 1))
	var column: int = mini(int(x), _columns - 2)
	var row: int = mini(int(y), _rows - 2)
	var first: int = row * _columns + column
	var above: float = lerpf(_cells[first], _cells[first + 1], x - column)
	var below: float = lerpf(_cells[first + _columns], _cells[first + _columns + 1], x - column)
	return lerpf(above, below, y - row)
