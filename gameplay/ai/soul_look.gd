class_name SoulLook
extends ActorLook
## A soul's look (`Entities`, gameplay/ai/README.md, "Souls"): the head of the staff it is a ghost of
## (its `StaffBase.head` sheet, as a wizard's staff is drawn: a frame per direction, the nearest to its
## aim, the row of its holder's ramp), pale and partly see-through (PALE, ALPHA), hovering a little above
## its feet with a slow bob, and wearing that staff's face (the actor's `Face`, told where the head is
## each step, with the staff's personality). It comes into view as it is placed: from nothing to its
## full look over APPEAR_TIME, growing from APPEAR_SCALE (docs/STYLE.md, "Smooth"); its going is drawn
## by Entities (a fading wisp where it stood: the body is gone by then).
##
## It reads its body's view row and draws; it changes nothing the game plays by. Nodes are only set
## where they changed, and nothing allocates per step.

## How the head is washed out (a modulate above 1 pales the art toward white) and how opaque it is.
const PALE: Color = Color(1.45, 1.55, 1.75)
const ALPHA: float = 0.62
## The face shows a little stronger than the head, so it reads through it.
const FACE_ALPHA: float = 0.85
## Its coming into view: seconds, and the size it grows from.
const APPEAR_TIME: float = 0.4
const APPEAR_SCALE: float = 0.55
## It hovers this far above a wizard's staff, bobbing by BOB px at BOB_RATE radians a second.
const LIFT: float = 6.0
const BOB: float = 1.5
const BOB_RATE: float = 3.1
## A body put more than this many pixels from where it was last drawn (Entities brought it back to its
## holder) comes into view anew there.
const JUMP: float = 96.0

var sprite: Sprite2D = null
var _face: Face = null
## Seconds since it was placed (its look's own clock, drawing only).
var _age: float = 0.0
## Where its body was last drawn (INF: not yet).
var _drawn_at: Vector2 = Vector2.INF
## What was last set on the nodes, so a step sets only what changed.
var _shown_alpha: float = -1.0
var _shown_scale: float = -1.0


func _init() -> void:
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.modulate = Color(PALE, 0.0)
	add_child(sprite)


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	_face = _face_of(owner_actor)
	_age = 0.0
	_drawn_at = Vector2.INF
	_shown_alpha = -1.0
	_shown_scale = -1.0
	_draw_appearing()


## Show `staff`'s head and face (its holder's staff), from the start of its coming into view.
func show_staff(staff: StaffBase) -> void:
	_age = 0.0
	_shown_alpha = -1.0
	_shown_scale = -1.0
	if _face == null:
		_face = _face_of(get_parent())
	sprite.texture = staff.head if staff != null else null
	if sprite.texture != null:
		sprite.hframes = StaffLook.DIRECTIONS
		sprite.vframes = StaffLook.RAMPS
	if _face != null:
		_face.wear_art(staff.face if staff != null else null)
		if staff != null:
			_face.style = staff.face_style as Face.Style
			_face.resting_mood = staff.resting_mood as Face.Mood
	_draw_appearing()


func step(delta: float) -> void:
	_age += delta
	var here: Vector2 = actor.position
	if _drawn_at.is_finite() and here.distance_squared_to(_drawn_at) > JUMP * JUMP:
		_age = 0.0
	_drawn_at = here
	_draw_appearing()
	var at: Vector2 = actor.hand_offset + Vector2(0.0, -LIFT + roundf(sin(_age * BOB_RATE + float(maxi(actor.ramp, 0))) * BOB))
	if sprite.position != at:
		sprite.position = at
	if sprite.texture != null:
		var frame := Vector2i(StaffLook.direction_of(seen.aim), clampi(actor.ramp, 0, StaffLook.RAMPS - 1))
		if sprite.frame_coords != frame:
			sprite.frame_coords = frame
	if _face != null:
		_face.body_offset = at - actor.hand_offset


## The `Face` among `body`'s children, or null.
static func _face_of(body: Node) -> Face:
	if body == null:
		return null
	for child in body.get_children():
		if child is Face:
			return child as Face
	return null


## How far it has come into view (0 placed, 1 whole), eased.
func appeared() -> float:
	return smoothstep(0.0, APPEAR_TIME, _age)


## Its opacity and size as far as it has come into view.
func _draw_appearing() -> void:
	var shown: float = appeared()
	var alpha: float = ALPHA * shown
	if alpha != _shown_alpha:
		_shown_alpha = alpha
		sprite.modulate = Color(PALE, alpha)
		if _face != null:
			_face.modulate = Color(1.0, 1.0, 1.0, FACE_ALPHA * shown)
	var size: float = lerpf(APPEAR_SCALE, 1.0, shown)
	if size != _shown_scale and sprite.texture != null:
		_shown_scale = size
		var detail: float = float(ArtDetail.of(sprite.texture))
		sprite.offset = (Vector2(StaffLook.FRAME_SIZE, StaffLook.FRAME_SIZE) * 0.5 - StaffLook.GRIP) * detail
		ArtDetail.fit(sprite, Vector2(size, size))
