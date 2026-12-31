extends Node2D
## A place's name on the map: a slip of paper laid on it, and the name written on that.

const WRITING: Shader = preload("res://hud/panels/journey/ink/ink_writing.gdshader")

const FONT_SIZE: int = 14
const LARGER: float = 2.0
const INK: Color = Color(0.106, 0.071, 0.149)
const PAPER: Color = Color(0.985, 0.925, 0.775)
const SHADE: Color = Color(0.106, 0.071, 0.149, 0.30)
## Px of the slip past the name to each side, and its half height.
const MARGIN: float = 18.0
const HALF_HIGH: float = 18.0
## How ragged its torn ends are, and how far askew it lies.
const TORN: float = 5.0
const ASKEW: float = 0.022
## The share of the time the slip takes to unroll; the rest is the writing's.
const SLIP_SHARE: float = 0.35

var _name: String = ""
var _half: float = 0.0
var _slip: PackedVector2Array = PackedVector2Array()
var _shown: float = -1.0
var _writing: ShaderMaterial = ShaderMaterial.new()
var _letters: Node2D = null


func write(name_of: String, at: Vector2, index: int) -> void:
	_name = name_of
	position = at
	rotation = ASKEW * (1.0 if index % 2 == 0 else -1.0)
	_half = UiText.font().get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x * LARGER * 0.5
	var wide: float = _half + MARGIN
	for side: float in [1.0, -1.0]:
		for step in 7:
			var y: float = lerpf(-HALF_HIGH, HALF_HIGH, float(step) / 6.0) * side
			_slip.append(Vector2(side * (wide - (TORN if (step + index) % 2 == 1 else 0.0)), y).round())
	_writing.shader = WRITING
	_writing.set_shader_parameter(&"span", Vector2(-_half, _half) / LARGER)
	_letters = Node2D.new()
	_letters.scale = Vector2.ONE * LARGER
	_letters.material = _writing
	_letters.draw.connect(_draw_letters)
	add_child(_letters)


## `named` of it is done, 0 to 1.
func show_at(named: float) -> void:
	if named == _shown:
		return
	_shown = named
	visible = named > 0.0
	_writing.set_shader_parameter(&"written", clampf((named - SLIP_SHARE) / (1.0 - SLIP_SHARE), 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	var open: float = maxf(smoothstep(0.0, SLIP_SHARE, _shown), 0.01)
	draw_set_transform(Vector2(4.0, 4.0), 0.0, Vector2(open, 1.0))
	draw_colored_polygon(_slip, SHADE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(open, 1.0))
	draw_colored_polygon(_slip, PAPER)
	for index in _slip.size():
		draw_line(_slip[index], _slip[(index + 1) % _slip.size()], INK, 2.0)


func _draw_letters() -> void:
	var font: Font = UiText.font()
	var corner := Vector2(-_half / LARGER, float(FONT_SIZE) * 0.5 - 2.0)
	# Twice, a picture's pixel apart: the thin face as a pen that is pressed.
	for off: Vector2 in [Vector2.ZERO, Vector2(0.5, 0.0)]:
		_letters.draw_string(font, corner + off, _name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, INK)
