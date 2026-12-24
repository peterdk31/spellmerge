class_name FlameLeaving
extends PartLeaving
## How a flame goes as the body it burnt on dies (`FlamePart.depart`): it leaps once, then shrinks into its
## foot where it burnt, over SECONDS. Its body's embers and pieces fly as any other's.

const SECONDS: float = 0.4
## How much taller it leaps first (a share of its height), and how far it rises (px).
const LEAP: float = 0.5
const RISE: float = 5.0

var _age: float = 0.0
var _from: Transform2D = Transform2D.IDENTITY


static func of(flame: FlamePart) -> FlameLeaving:
	var going := FlameLeaving.new()
	going.texture = flame.texture
	going.offset = flame.offset
	going.self_modulate = flame.modulate * flame.self_modulate
	going.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return going


func step(delta: float) -> bool:
	if _age == 0.0:
		_from = global_transform
	_age += delta
	var share: float = minf(_age / SECONDS, 1.0)
	var left: float = 1.0 - share
	var stretch := Vector2(left, left * (1.0 + LEAP * sin(share * PI)))
	global_transform = Transform2D(_from.x * stretch.x, _from.y * stretch.y, _from.origin - Vector2(0.0, RISE * share))
	return share < 1.0
