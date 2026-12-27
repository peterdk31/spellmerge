class_name StrikeScar
extends Node2D
## What a heavy blow leaves in the floor (`BearerGesture.scars`): wide cracks that break open round where it struck, hot
## at first, and close again seconds later; a crater in their middle; a thick ring that runs out as far as the blow's
## shock does; stones thrown up that fall and lie about until the cracks close. Its owner (`StaffBearer`) plays it again
## for the next blow. Its floor is one square with a shader, its stones are drawn straight.
##
## Drawn only; it allocates nothing but its floor as a blow lands.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## Seconds it lasts, and how many of them it takes to close.
const LASTS: float = 5.0
const CLOSES: float = 1.4
## Seconds the ring runs, and how much farther than the cracks the square reaches for it.
## The floor it lies on is read in squares so wide (px): it shows on no wall and over no hole.
const FLOOR_STEP: float = 4.0
const RING_FOR: float = 0.42
## The stones: how many, how long the slowest flies (s), how high the highest goes (px).
const STONES: int = 18
const FLIES: float = 0.85
const HIGH: float = 58.0
## Over the bodies, as Feel's motes.
const STONES_Z: int = 16
const STONE: Color = Color(0.29, 0.22, 0.24)
const STONE_LIT: Color = Color(0.55, 0.43, 0.38)
const STONE_DARK: Color = Color(0.10, 0.08, 0.13)

var _age: float = INF
var _wide: float = 0.0
var _turn: float = 0.0
var _floor: Sprite2D = null
## Where there is floor in its square (`RoomGrid.floor_mask`), so many dots across.
var _mask := PackedByteArray()
var _across: int = 0
var _shade: ShaderMaterial = null


func _init(shader: Shader) -> void:
	top_level = true
	z_as_relative = false
	z_index = STONES_Z
	visible = false
	# Two pixels a side, so that half of it is a whole pixel: Godot rounds a sprite's offset.
	var blank: Image = Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	blank.fill(Color.WHITE)
	_shade = ShaderMaterial.new()
	_shade.shader = shader
	_floor = Sprite2D.new()
	_floor.name = "Floor"
	_floor.texture = ImageTexture.create_from_image(blank)
	_floor.material = _shade
	_floor.z_as_relative = false
	_floor.z_index = RoomBase.FLOOR_Z + 1
	add_child(_floor)


## A blow struck at `at` (global) on the floor `grid` knows: its cracks reach `wide` px, its ring runs `ring` px out.
func strike(at: Vector2, wide: float, ring: float, grid: RoomGrid) -> void:
	global_position = at.round()
	_wide = wide
	_turn = fposmod(at.x * 0.37 + at.y * 0.73, TAU)
	_age = 0.0
	var side: float = maxf(wide, ring + 8.0) * 2.0
	_floor.scale = Vector2.ONE * side * 0.5
	_shade.set_shader_parameter(&"size", side)
	_shade.set_shader_parameter(&"wide", wide)
	_shade.set_shader_parameter(&"ring_to", ring)
	_shade.set_shader_parameter(&"turn", _turn)
	_shade.set_shader_parameter(&"floor_here", _floor_round(side, grid))
	visible = true
	step(0.0)


## The floor in the square of `side` px round it, a dot a square of FLOOR_STEP.
func _floor_round(side: float, grid: RoomGrid) -> ImageTexture:
	_across = ceili(side / FLOOR_STEP)
	var corner: Vector2 = global_position - Vector2.ONE * side * 0.5
	_mask = grid.floor_mask(grid.place_at(global_position), Rect2(corner, Vector2.ONE * side), _across, _across, side / float(_across))
	return ImageTexture.create_from_image(Image.create_from_data(_across, _across, false, Image.FORMAT_R8, _mask))


func step(delta: float) -> void:
	if not visible:
		return
	_age += delta
	visible = _age < LASTS
	_shade.set_shader_parameter(&"age", _age)
	_shade.set_shader_parameter(&"open", _open())
	_shade.set_shader_parameter(&"ran", _age / RING_FOR)
	queue_redraw()


## How far the cracks stand open (0 to 1).
func _open() -> float:
	return smoothstep(0.0, 0.07, _age) * (1.0 - smoothstep(LASTS - CLOSES, LASTS, _age))


func _draw() -> void:
	var there: float = 1.0 - smoothstep(LASTS - CLOSES, LASTS, _age)
	for n in STONES:
		var luck: float = _roll(n, 1)
		var way := Vector2.from_angle(_turn + (float(n) + 0.7 * luck) / float(STONES) * TAU)
		var flies: float = FLIES * lerpf(0.55, 1.0, _roll(n, 2))
		var share: float = minf(_age / flies, 1.0)
		var lands: Vector2 = way * _wide * lerpf(0.35, 1.0, _roll(n, 3))
		if not _is_floor(lands):
			continue
		var at: Vector2 = lands * share
		var up: float = HIGH * lerpf(0.35, 1.0, _roll(n, 4)) * 4.0 * share * (1.0 - share)
		var big: float = lerpf(2.5, 6.0, luck * luck) * minf(there * 2.0, 1.0)
		if big < 0.5:
			continue
		at = (at * 2.0).round() * 0.5
		if up > 1.0:
			draw_rect(Rect2(at + Vector2(-big * 0.5, -1.0), Vector2(big, 2.0)), Color(STONE_DARK, 0.45))
		var stone := Rect2((at + Vector2(-big * 0.5, -big - up)).snappedf(0.5), Vector2(big, big * 0.8).snappedf(0.5))
		draw_rect(stone.grow(0.5), STONE_DARK)
		draw_rect(stone, STONE)
		draw_rect(Rect2(stone.position, Vector2(stone.size.x, maxf(stone.size.y * 0.35, 0.5))), STONE_LIT)


## Whether a stone that falls at `at` (from its middle) falls on floor.
func _is_floor(at: Vector2) -> bool:
	var side: float = _floor.scale.x * 2.0
	var dot: Vector2i = Vector2i(((at / side + Vector2.ONE * 0.5) * _across).floor())
	return dot.x >= 0 and dot.y >= 0 and dot.x < _across and dot.y < _across and _mask[dot.y * _across + dot.x] != 0


func _roll(n: int, what: int) -> float:
	return fposmod(sin(float(n * 37 + what * 101) + _turn * 13.0) * 4375.85, 1.0)
