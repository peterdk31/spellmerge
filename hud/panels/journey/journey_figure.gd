class_name JourneyFigure
extends Node2D
## One of the party in the journey's picture: its own staff's sheet, upright, with the face of its personality. Its origin
## is its foot on the road. A style may give it a `material` of its own (the whole of it is drawn through that), and draws
## its shadow itself. It draws in the art's own pixels: one of the sheet's is one of the picture's.

const EYES: Texture2D = preload("res://art/faces/eyes@2x.svg")
const BROWS: Texture2D = preload("res://art/faces/brows@2x.svg")
const PLAIN: StaffBase = preload("res://content/wizard/staffs/curl/curl.tres")

## The upright staff's part of its sheet (`StaffHead.BODY`), its shaft's middle in that part, and a frame of the face's
## sheets, all in the sheet's pixels (2 a world unit).
const FRAME: float = 96.0
const UP_COLUMN: float = 12.0
const BODY: Rect2 = Rect2(28.0, 14.0, 36.0, 66.0)
const SHAFT_X: float = 20.0
const FACE: Vector2 = Vector2(32.0, 16.0)
const BLINK_COLUMN: int = 9
## The face's top left from the foot.
const EYES_AT: Vector2 = Vector2(-16.0, -40.0)
const BROWS_AT: Vector2 = Vector2(-16.0, -56.0)

## The staff's foot is this far over the body's lower edge.
const FOOT: float = 2.0

var staff: JourneyView.Staff = null

## What it is drawn as now.
var _base: StaffBase = null
var _look: Vector2i = Vector2i.ZERO
var _is_shut: bool = false


## Drawn as `of` stands now.
func wear(of: JourneyView.Staff) -> void:
	staff = of
	position = Vector2(of.foot.x, of.foot.y - of.lift).round()
	transform = Transform2D(of.lean, Vector2(1.0 + of.squash * 0.5, 1.0 - of.squash), 0.0, position)
	var shut: bool = of.lids > 0.5
	if of.base != _base or of.look != _look or shut != _is_shut:
		_base = of.base
		_look = of.look
		_is_shut = shut
		queue_redraw()


## Whether `base`'s eyes are on its `still` sheet: its face rides its head (`StaffBase.face_at`). Every other's are drawn
## here.
static func has_eyes_drawn(base: StaffBase) -> bool:
	return base.still != null and base.face_at > 0.0


func _draw() -> void:
	if staff == null:
		return
	var base: StaffBase = staff.base if staff.base != null else PLAIN
	var sheet: Texture2D = base.still_head()
	var detail: float = float(ArtDetail.of(sheet)) / 2.0
	var part := Rect2((Vector2(UP_COLUMN, float(staff.seat)) * FRAME + BODY.position) * detail, BODY.size * detail)
	draw_texture_rect_region(sheet, Rect2(Vector2(-SHAFT_X, FOOT - BODY.size.y), BODY.size), part)
	if has_eyes_drawn(base):
		return
	var row: int = base.face_style
	var column: int = BLINK_COLUMN if staff.lids > 0.5 else (staff.look.y + 1) * 3 + staff.look.x + 1
	draw_texture_rect_region(EYES, Rect2(EYES_AT, FACE), Rect2(Vector2(float(column), float(row)) * FACE, FACE))
	draw_texture_rect_region(BROWS, Rect2(BROWS_AT, FACE), Rect2(Vector2(float(base.resting_mood), 0.0) * FACE, FACE))
