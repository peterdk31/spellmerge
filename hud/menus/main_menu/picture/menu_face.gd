extends Node2D
## A face of the menu's picture: two eyes with pupils that look, lids that close and brows. Drawn only.

const PartsScript := preload("res://hud/menus/main_menu/picture/menu_parts.gd")
## The faces' measures in a staff's world units (gameplay/actor/face.gd's, drawn large): half the way between
## the eyes, the brows' height, how far a pupil goes, and how fast it gets there (a second).
const APART: float = 2.31
const BROWS_UP: float = 4.4
const PUPIL_REACH: Vector2 = Vector2(0.95, 1.35)
const LOOK_SPEED: float = 9.0
const LID_SPEED: float = 16.0
const BLINK: float = 0.11

## How far its lids hang when it is awake (0 open, 1 shut), and each brow's slope (outward end up).
var lids: float = 0.0
var brow_slope: float = 0.0
var brow_lift: float = 0.0
## Where it looks (a direction, at most 1 long), and what it eases to.
var look: Vector2 = Vector2.ZERO
var _looked: Vector2 = Vector2.ZERO
var _shut: float = 0.0
var _until_blink: float = 2.0
var _blinks: int = 0
var _scale: float = 1.0
var _pupils: Array[Sprite2D] = []
var _lids: Array[Sprite2D] = []
var _brows: Array[Sprite2D] = []


## Builds the face of the staff (or the wizard) `tag`, `apart` times as wide between the eyes.
func build(parts: PartsScript, tag: String, unit: float, apart: float = 1.0) -> void:
	_scale = unit
	for side: float in [-1.0, 1.0]:
		var eye: Sprite2D = parts.sprite("eye_" + tag)
		eye.position = Vector2(side * APART * apart * unit, 0.0)
		add_child(eye)
		var pupil: Sprite2D = parts.sprite("pupil_" + tag)
		eye.add_child(pupil)
		_pupils.append(pupil)
		var lid: Sprite2D = parts.sprite("lid_" + tag)
		lid.position = Vector2(0.0, lid.region_rect.size.y * -0.5)
		eye.add_child(lid)
		_lids.append(lid)
	for side: float in [-1.0, 1.0]:
		var brow: Sprite2D = parts.sprite("brow_" + tag)
		brow.position = Vector2(side * APART * apart * unit, 0.0)
		add_child(brow)
		_brows.append(brow)
	settle()


## Everything where it is going, at once (the first picture).
func settle() -> void:
	_looked = look
	_shut = lids
	_show()


func step(delta: float) -> void:
	_until_blink -= delta
	if _until_blink < -BLINK:
		# Uneven, but the same every time the menu opens.
		_until_blink = 1.7 + fposmod(_scale * 0.37 + _blinks * 1.7, 3.4)
		_blinks += 1
	_looked = _looked.lerp(look, 1.0 - exp(-LOOK_SPEED * delta))
	_shut = move_toward(_shut, 1.0 if _until_blink < 0.0 else lids, LID_SPEED * delta)
	_show()


func _show() -> void:
	for pupil: Sprite2D in _pupils:
		pupil.position = _looked * PUPIL_REACH * _scale
	for lid: Sprite2D in _lids:
		lid.visible = _shut > 0.02
		lid.scale.y = _shut
	for i in _brows.size():
		var side: float = -1.0 if i == 0 else 1.0
		_brows[i].position.y = -(BROWS_UP + brow_lift - _shut * 0.4) * _scale
		_brows[i].rotation = -side * brow_slope
