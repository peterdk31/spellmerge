class_name BrushLeaving
extends PartLeaving
## How a body of strands (`BrushBody`) goes when it dies: the binding lets go, and every strand of it is
## thrown up and out, turns over in the air, drifts down as straw does, lies where it fell and is gone one
## by one. One that burned glows as it flies and is char when it lies.
##
## Drawn in one call with the strands' own colours (its body's still); allocates nothing once made.

## Its strands, the seconds the last one lies until, and the ones each is gone in.
const STRANDS: int = 84
const SECONDS: float = 4.2
const FADES: float = 0.7
## How fast they are thrown (px/s, out and up), how hard they fall and how fast at most (they drift).
const OUT: Vector2 = Vector2(26.0, 120.0)
const UP: Vector2 = Vector2(60.0, 230.0)
const GRAVITY: float = 330.0
const DRIFT: float = 62.0
const DRAG: float = 1.9
## A strand's length (px, least and most), its width and how fast it turns over (radians a second).
const LENGTH: Vector2 = Vector2(6.0, 15.0)
const WIDTH: float = 1.0
const TURNS: float = 11.0
## The floor is seen from above and in front: what lies on it spreads this much less down than across.
const FLAT: float = 0.55
const EMBERS: Array[Color] = [Color("fff3a6"), Color("ffa23c"), Color("e0592f"), Color("8f2d2a"), Color("3d2a2e")]
## Seconds from one of them to the next.
const COOLS: float = 0.42
const DICE_SEED: int = 0x5752

var _age: float = 0.0
var _burnt: float = 0.0
var _at: PackedVector2Array = PackedVector2Array()
var _way: PackedVector2Array = PackedVector2Array()
var _height: PackedFloat32Array = PackedFloat32Array()
var _rise: PackedFloat32Array = PackedFloat32Array()
var _turn: PackedFloat32Array = PackedFloat32Array()
var _spin: PackedFloat32Array = PackedFloat32Array()
var _long: PackedFloat32Array = PackedFloat32Array()
var _until: PackedFloat32Array = PackedFloat32Array()
var _own: PackedColorArray = PackedColorArray()
var _points: PackedVector2Array = PackedVector2Array()
var _colours: PackedColorArray = PackedColorArray()


## The leaving of strands `half_width` px wide either side of their middle, which stands on the floor, in
## `colours` (their body's own), `burnt` of them alight, as they swung (`thrown`, px/s).
static func of(half_width: float, colours: PackedColorArray, burnt: float, thrown: Vector2) -> BrushLeaving:
	var going := BrushLeaving.new()
	going._burnt = burnt
	var dice := RandomNumberGenerator.new()
	dice.seed = DICE_SEED
	for n in STRANDS:
		var side: float = dice.randf_range(-1.0, 1.0)
		var up: float = dice.randf_range(0.0, 1.0)
		going._at.append(Vector2(side * half_width * 0.8, -dice.randf() * 6.0))
		going._height.append(4.0 + 22.0 * up)
		going._way.append(Vector2(side * dice.randf_range(OUT.x, OUT.y), dice.randf_range(-1.0, 1.0) * OUT.y * 0.6 * FLAT) + thrown * dice.randf_range(0.1, 0.35))
		going._rise.append(dice.randf_range(UP.x, UP.y))
		going._turn.append(PI * 0.5 - side * 0.7)
		going._spin.append(dice.randf_range(-TURNS, TURNS))
		going._long.append(dice.randf_range(LENGTH.x, LENGTH.y))
		going._until.append(dice.randf_range(SECONDS * 0.55, SECONDS - FADES))
		going._own.append(colours[dice.randi() % colours.size()] if not colours.is_empty() else Color.WHITE)
	going._points.resize(STRANDS * 2)
	going._colours.resize(STRANDS)
	return going


func step(delta: float) -> bool:
	if _age == 0.0:
		# In the world's pixels, whatever the detail and the lean of the part it was.
		global_rotation = 0.0
		global_scale = Vector2.ONE
	_age += delta
	if _age >= SECONDS:
		return false
	var slows: float = exp(-DRAG * delta)
	for n in _at.size():
		if _height[n] > 0.0:
			_rise[n] = maxf(_rise[n] - GRAVITY * delta, -DRIFT)
			_height[n] = maxf(_height[n] + _rise[n] * delta, 0.0)
			_way[n] *= slows
			_at[n] += _way[n] * delta
			# It sways as it drifts.
			_turn[n] += _spin[n] * delta * (1.0 if _rise[n] > 0.0 else 0.45)
		var lies: bool = _height[n] <= 0.0
		var along := Vector2.from_angle(_turn[n]) * _long[n] * 0.5
		if lies:
			along.y *= FLAT
		var middle: Vector2 = _at[n] - Vector2(0.0, _height[n])
		_points[n * 2] = middle - along
		_points[n * 2 + 1] = middle + along
		var shown: Color = _own[n]
		if _burnt > 0.0 and float(n) < _burnt * float(STRANDS):
			var cooled: float = clampf(_age / COOLS + float(n % 5) * 0.2, 0.0, float(EMBERS.size()) - 1.001)
			shown = EMBERS[int(cooled)].lerp(EMBERS[int(cooled) + 1], fmod(cooled, 1.0))
		shown.a = 1.0 - smoothstep(_until[n], _until[n] + FADES, _age)
		_colours[n] = shown
	queue_redraw()
	return true


func _draw() -> void:
	if _age > 0.0:
		draw_multiline_colors(_points, _colours, WIDTH)
