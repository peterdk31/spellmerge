extends Node2D
## A player's staff drawn apart from its body, for what the wizard does with it (its grip at this node's place): the head
## of the staff it held in its player's colour, and its eyes and brows, awake whether it was down or not. Copied from the
## body's own look (`copy`), so it takes its place unseen. View only.

const STAFF_HEAD: Texture2D = preload("res://content/wizard/staffs/curl/head@2x.png")

const VIEW_ONLY: bool = true

const ART: float = 0.5
## The head sheet's column that points up, and the eye sheet's shut one.
const UP: int = 12
const BLINK: int = 9
## The face from the grip, with no body to read it off (gameplay/flow/intro.gd's).
const FACE_AT: Vector2 = Vector2(-5.0, -8.0)
const RAMPS: int = 4
## Seconds the eyes trail a move by, and at most how far (world units): eyes float.
const LAG: float = 0.09
const LAG_MOST: float = 5.0

## Where it looks (-1 to 1 each way), its brows (`Face.Mood`), and whether its eyes are shut.
var look: Vector2i = Vector2i.ZERO
var mood: Face.Mood = Face.Mood.NEUTRAL
var shut: bool = false
## Which of the head sheet's directions it points.
var column: int = UP

var _head: Sprite2D = Sprite2D.new()
var _eyes: Sprite2D = Sprite2D.new()
var _brows: Sprite2D = Sprite2D.new()
var _row: int = 0
var _face_at: Vector2 = FACE_AT
## Its face's middle from the corner its sheets are drawn from.
var _face_middle: Vector2 = Face.SHARED_MIDDLE
var _trail: Vector2 = Vector2.ZERO
var _was: Vector2 = Vector2.INF


func _init() -> void:
	for part: Sprite2D in [_head, _eyes, _brows]:
		part.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		part.scale = Vector2.ONE * ART
		add_child(part)
	_head.hframes = StaffLook.DIRECTIONS
	_head.vframes = StaffLook.RAMPS
	_eyes.centered = false
	_brows.centered = false
	wear(0)


## The plain staff in ramp `ramp`.
func wear(ramp: int) -> void:
	_head.texture = STAFF_HEAD
	_head.offset = (Vector2.ONE * StaffLook.FRAME_SIZE * 0.5 - StaffLook.GRIP) / ART
	_head.frame_coords = Vector2i(UP, clampi(ramp, 0, RAMPS - 1))
	_sheet(_eyes, Face.EYES_SHEET, Face.FRAME)
	_sheet(_brows, Face.BROWS_SHEET, Face.FRAME)
	_eyes.offset = -Face.EYES_ORIGIN
	_brows.offset = -Face.BROWS_ORIGIN
	_row = 0
	_face_at = FACE_AT
	_face_middle = Face.SHARED_MIDDLE


## `body`'s own staff, as its look shows it: its head's sheet and its face's.
func copy(body: Actor) -> void:
	wear(body.ramp)
	var sprite := body.get_node_or_null(^"Sprite") as Sprite2D
	if sprite != null and sprite.texture != null and sprite.hframes == StaffLook.DIRECTIONS:
		_head.texture = sprite.texture
		_head.offset = sprite.offset
	for child in body.get_children():
		var face := child as Face
		if face == null:
			continue
		_row = clampi(int(face.style), 0, _eyes.vframes - 1)
		_face_at = face.anchor - body.hand_offset
		if face.rides_at > 0.0 and face.art != null:
			_wear_own(face)


## Its grip at `at` (its parent's pixels), turned by `turn`, a drawn frame `delta` after the last.
func lay(at: Vector2, turn: float, delta: float) -> void:
	position = at
	_head.rotation = turn
	_head.frame_coords = Vector2i(posmod(column, StaffLook.DIRECTIONS), _head.frame_coords.y)
	if _was.is_finite():
		var moved: Vector2 = _was - at
		_trail = ((_trail + moved) * exp(-delta / LAG)).limit_length(LAG_MOST)
	_was = at
	# The eyes ride where the head is, level however it turns.
	var middle: Vector2 = _face_at + _face_middle
	var trail: Vector2 = _trail if _face_middle != Vector2.ZERO else Vector2.ZERO
	var face: Vector2 = middle.rotated(turn) - _face_middle + trail
	_eyes.position = face
	_brows.position = face + trail * 0.6
	_eyes.frame_coords = Vector2i(BLINK if shut else (look.y + 1) * 3 + look.x + 1, _row)
	_brows.frame_coords = Vector2i(int(mood), _brows.frame_coords.y)


## It was put under another parent: its next place is no move its eyes trail by.
func settle() -> void:
	_was = Vector2.INF


## The sheets of `face`, which rides its staff's own head, and the place of that head on the staff as it stands.
func _wear_own(face: Face) -> void:
	_sheet(_eyes, face.art.eyes, face.art.frame)
	_sheet(_brows, face.art.brows, face.art.frame)
	_eyes.offset = -face.art.eyes_origin
	_brows.offset = -face.art.brows_origin
	_row = 0
	_face_at = StaffLook.tip_of(UP, face.rides_at)
	_face_middle = Vector2.ZERO


func _sheet(part: Sprite2D, art: Texture2D, cell: Vector2i) -> void:
	part.texture = art
	part.hframes = maxi(art.get_width() / cell.x, 1)
	part.vframes = maxi(art.get_height() / cell.y, 1)
