extends Node2D
## The Favourite once it has fallen, for the rest of the ending: the very picture its body left lying (`PartToppling`, taken
## from Feel's remnants), or, where there is none (a machine that joined after it fell), one laid as it would lie. This
## node's place is its foot as it lies, or the crook it hangs by (`hang`). Its face: the one it fell with, and over it one
## that looks up, hopeful (`hopes`). View only.

const SCENE: PackedScene = preload("res://content/bosses/favourite/favourite.tscn")
const FACE: Texture2D = preload("res://content/bosses/favourite/face@2x.png")
const EYES: Texture2D = preload("res://content/bosses/favourite/eyes@2x.png")
const BROWS: Texture2D = preload("res://content/bosses/favourite/brows@2x.png")

const VIEW_ONLY: bool = true

const ART: float = 0.5
## The crook's top, and its face's middle, from its foot (its art's pixels).
const CROOK: Vector2 = Vector2(6.0, -368.0)
const FACE_AT: Vector2 = Vector2(6.0, -300.0)
## The eye sheet's row for a face with nothing to hide, and its columns; the brows'.
const ROW: int = 1
const EYE_CELL: Vector2i = Vector2i(120, 100)
const EYES_OFF: Vector2 = Vector2(0.0, -8.0)
const HOPING: int = 4

## How much of its hopeful face is there (0 to 1), and which way it looks (-1 to 1 each way, in its own upright).
var hopes: float = 0.0
var look: Vector2i = Vector2i(0, -1)

var _body: PartToppling = null
var _over: Array[Sprite2D] = []


## Takes `left` (its parent let go of it), or with none lays its own with its foot at `foot`.
func take(left: PartToppling, foot: Vector2) -> void:
	_body = left
	if _body == null:
		_body = _laid()
		global_position = foot
		rotation = -PI * 0.5
	else:
		global_position = _body.global_position
		rotation = _body.global_rotation
		z_index = _body.z_index
		if _body.get_parent() != null:
			_body.get_parent().remove_child(_body)
	_body.position = Vector2.ZERO
	_body.rotation = 0.0
	_body.modulate.a = 1.0
	_body.z_index = 0
	add_child(_body)
	var plate := _body.find_child("Plate", true, false) as Sprite2D
	if plate == null:
		return
	for sheet: Texture2D in [FACE, EYES, BROWS]:
		var part := Sprite2D.new()
		part.texture = sheet
		part.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		part.offset = plate.offset
		if sheet != FACE:
			part.hframes = sheet.get_width() / EYE_CELL.x
			part.vframes = sheet.get_height() / EYE_CELL.y
			part.offset += EYES_OFF
		part.modulate.a = 0.0
		plate.add_child(part)
		_over.append(part)


## One of its own, as a body that falls leaves it: a machine that joined too late has no other.
static func _laid() -> PartToppling:
	var body: Node = SCENE.instantiate()
	var shaft := body.get_node(^"Sprite/Shaft") as BodyPart
	var left: PartToppling = PartToppling.of(shaft, 0.0)
	left.scale = Vector2.ONE * ART
	body.free()
	return left


## Its faces as `hopes` and `look` say; `delta` seconds on its size comes to rest (it was struck as it fell).
func step(delta: float) -> void:
	if _body == null:
		return
	_body.scale = _body.scale.lerp(Vector2.ONE * ART, 1.0 - exp(-4.0 * delta))
	for i in _over.size():
		_over[i].modulate.a = hopes
	if _over.size() == 3:
		_over[1].frame_coords = Vector2i((look.y + 1) * 3 + look.x + 1, ROW)
		_over[2].frame = HOPING


## Where its face's middle is (the world's pixels, or its parent's canvas').
func face_at() -> Vector2:
	return global_transform * (_body.transform * FACE_AT if _body != null else FACE_AT * ART)


## Held by its crook at `at` (its parent's pixels), swung by `turn`.
func hang(at: Vector2, turn: float) -> void:
	rotation = turn
	position = at - (CROOK * ART).rotated(turn) * scale


## About its own middle at `at`, turned by `turn`: as it falls.
func tumble(at: Vector2, turn: float) -> void:
	rotation = turn
	position = at - (CROOK * ART * 0.55).rotated(turn) * scale
