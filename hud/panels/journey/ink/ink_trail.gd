extends Node2D
## One stretch of the road on the map: red dashes as far as it is walked, dots over what is still ahead. It is drawn again
## only as the way walked grows into it.

const PartsScript := preload("res://hud/panels/journey/ink/ink_parts.gd")

## Px of the road for a dash and the gap after it.
const APART: float = 15.0
const KINDS: int = 4
const NAMES: Array[StringName] = [&"dash_0", &"dash_1", &"dash_2", &"dash_3"]
const DOTS: Array[StringName] = [&"dot_0", &"dot_1", &"dot_2", &"dot_3"]

var _parts: PartsScript = null
var _at: PackedVector2Array = PackedVector2Array()
var _turned: PackedFloat32Array = PackedFloat32Array()
var _from: float = 0.0
## How many dashes are inked, the last of them perhaps only partly.
var _inked: float = -1.0


## The road from `from` to `to` (along the whole of it).
func lay(parts: PartsScript, road: JourneyRoad, from: float, to: float) -> void:
	_parts = parts
	_from = from
	for index in int((to - from) / APART):
		var middle: float = from + (float(index) + 0.5) * APART
		_at.append(road.at(middle))
		_turned.append((road.at(middle + 4.0) - road.at(middle - 4.0)).angle())


func show_walked(walked: float) -> void:
	var inked: float = clampf((walked - _from) / APART, 0.0, float(_at.size()))
	if inked != _inked:
		_inked = inked
		queue_redraw()


func _draw() -> void:
	for index in _at.size():
		var share: float = clampf(_inked - float(index), 0.0, 1.0)
		if share > 0.0:
			_parts.draw(self, NAMES[(index * 7 + index / 3) % KINDS], _at[index], _turned[index], Vector2(share, 1.0))
		elif index % 2 == 0:
			_parts.draw(self, DOTS[(index / 2) % KINDS], _at[index])
