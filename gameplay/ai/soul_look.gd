class_name SoulLook
extends ActorLook
## A soul's look (`Entities`, gameplay/ai/README.md, "Souls"): the head of the staff it is a ghost of
## (its `StaffBase.head` sheet, as a wizard's staff is drawn: a frame per direction, the nearest to its
## aim, the row of its holder's ramp), washed a cool blue-white and well see-through (PALE, ALPHA: the
## owner, 2026-12-04, "more ghostly"), over a soft glow that breathes (GLOW: an effect's softness, the
## art itself stays crisp; docs/STYLE.md, "Smooth"), hovering a little above its feet with a slow bob,
## and wearing that staff's face (the actor's `Face`, told where the head is
## each step, with the staff's personality). It comes into view as it is placed: from nothing to its
## full look over APPEAR_TIME, growing from APPEAR_SCALE (docs/STYLE.md, "Smooth"); its going is drawn
## by Entities' `SoulWisps` (a fading wisp where it stood: the body is gone by then).
##
## It plays its staff's animations as a wizard's staff does (`StaffLook`; the owner, 2026-12-08: "so
## the slam shows when they slam"): the card's `staff_pose` turns its head through the columns (a
## swing's sweep), lifts, pushes, shakes, stretches and glows it (`ActorLook.apply_pose`,
## `pose_offset`), lands its tip on the point its carrier strikes (`land`) and turns its head into a
## slam's hammer or a javelin's spear (`StaffForms`, over the head), with the wizard's rules for each:
## its weapon as pale and see-through as its head (the owner, 2026-12-17: "Ghostly like the soul"; the
## forms take the sprite's modulate).
##
## It reads its body's view row and draws; it changes nothing the game plays by. Nodes are only set
## where they changed, and nothing allocates per step.

## How the head is washed out (a modulate above 1 pales the art toward white, more in blue: a cool
## blue-white) and how opaque it is.
const PALE: Color = Color(1.55, 1.9, 2.6)
const ALPHA: float = 0.36
## The face shows a little stronger than the head, so it reads through it, tinted as the head.
const FACE_TINT: Color = Color(0.8, 0.92, 1.0, 0.7)
## Its glow behind the head: its colour (added to what is under it), its width in pixels, how strong
## at most, and how it breathes (its strength and size rise and fall by BREATH at BREATH_RATE radians a
## second, out of step with the bob).
const GLOW: Color = Color(0.45, 0.72, 1.0)
const GLOW_SIZE: float = 44.0
const GLOW_ALPHA: float = 0.55
const BREATH: float = 0.18
const BREATH_RATE: float = 2.3
## The glow's art (a soft round, white at its middle, fading to nothing at its rim, GLOW_PIXELS wide)
## and its adding blend: resources, loaded once with the script and shared by every soul.
const GLOW_ART: GradientTexture2D = preload("res://gameplay/ai/soul_glow.tres")
const GLOW_BLEND: CanvasItemMaterial = preload("res://gameplay/ai/soul_glow_blend.tres")
## GLOW_PIXELS is the art's width as `soul_glow.tres` has it (test_souls holds the two the same).
const GLOW_PIXELS: int = 64
## Where the glow sits from the middle of the head's frame (on the head, above the grip).
const GLOW_LIFT: Vector2 = Vector2(0.0, -4.0)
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
var glow: Sprite2D = null
## The forms its head turns into (a slam's hammer, a javelin's spear; shown only while its
## animation's `form` is above 0).
var forms: StaffForms = null
var _face: Face = null
## Seconds since it was placed (its look's own clock, drawing only).
var _age: float = 0.0
## Where its body was last drawn (INF: not yet).
var _drawn_at: Vector2 = Vector2.INF
## What was last set on the nodes, so a step sets only what changed.
var _shown_alpha: float = -1.0
var _shown_size: Vector2 = -Vector2.ONE
## Its animation's stretch as last drawn (one while it plays none).
var _shown_stretch: Vector2 = Vector2.ONE
## How far its weapon's drawn tip is past its staff's own while it lands a grown one (`_landed`).
var _longer: Vector2 = Vector2.ZERO


func _init() -> void:
	glow = Sprite2D.new()
	glow.name = "Glow"
	glow.texture = GLOW_ART
	glow.material = GLOW_BLEND
	glow.modulate = Color(GLOW, 0.0)
	add_child(glow)
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.modulate = Color(PALE, 0.0)
	add_child(sprite)
	forms = StaffForms.new()
	add_child(forms)


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	_face = _face_of(owner_actor)
	_age = 0.0
	_drawn_at = Vector2.INF
	_shown_alpha = -1.0
	_shown_size = -Vector2.ONE
	_shown_stretch = Vector2.ONE
	forms.hide_form()
	_draw_appearing()


## Show `staff`'s head and face (its holder's staff), from the start of its coming into view.
func show_staff(staff: StaffBase) -> void:
	_age = 0.0
	_shown_alpha = -1.0
	_shown_size = -Vector2.ONE
	_shown_stretch = Vector2.ONE
	forms.hide_form()
	if _face == null:
		_face = _face_of(get_parent())
	sprite.texture = staff.worn_head() if staff != null else null
	if sprite.texture != null:
		sprite.hframes = StaffLook.DIRECTIONS
		sprite.vframes = StaffLook.RAMPS
	if _face != null:
		_face.wear_art(staff.face if staff != null else null)
		_face.rides_at = staff.face_at if staff != null else 0.0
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
	# Its staff's animation, read once for the step (`ActorLook.pose_dir`: zero while it plays none).
	var dir: Vector2 = pose_dir()
	_shown_stretch = pose_scale(dir)
	_draw_appearing()
	apply_pose(sprite, _face, true, dir)
	var column: int = StaffLook.direction_of(dir.rotated(pose_turn()) if not dir.is_zero_approx() else seen.aim)
	var at: Vector2 = actor.hand_offset + Vector2(0.0, -LIFT + roundf(sin(_age * BOB_RATE + float(maxi(actor.ramp, 0))) * BOB)) + pose_offset(_age, dir)
	at = _landed(at, column, dir)
	if sprite.position != at:
		sprite.position = at
	if sprite.texture != null:
		var frame := Vector2i(column, clampi(actor.ramp, 0, StaffLook.RAMPS - 1))
		if sprite.frame_coords != frame:
			sprite.frame_coords = frame
	_place_form(column, dir)
	if _face != null:
		_face.body_offset = at - actor.hand_offset
		StaffLook.carry_face(_face, sprite, column)
	var breath: float = sin(_age * BREATH_RATE + float(maxi(actor.ramp, 0)) * 1.7)
	var middle: Vector2 = at + Vector2(StaffLook.FRAME_SIZE, StaffLook.FRAME_SIZE) * 0.5 - StaffLook.GRIP + GLOW_LIFT
	if glow.position != middle:
		glow.position = middle
	var glow_size: float = GLOW_SIZE / float(GLOW_PIXELS) * lerpf(APPEAR_SCALE, 1.0, appeared()) * (1.0 + BREATH * 0.5 * breath)
	if glow.scale.x != glow_size:
		glow.scale = Vector2(glow_size, glow_size)
	var glow_alpha: float = GLOW_ALPHA * appeared() * (1.0 - BREATH + BREATH * breath)
	if glow.modulate.a != glow_alpha:
		glow.modulate = Color(GLOW, glow_alpha)


## The drawn tip from the grip for column `column`, as its animation stretches it.
func _tip(column: int) -> Vector2:
	return StaffLook.tip_of(column, seen.reach()) * _shown_stretch * lerpf(APPEAR_SCALE, 1.0, appeared())


## How far its staff is in its form now and how big (`StaffLook`'s rule): none while it plays no
## animation.
func _form_now(dir: Vector2) -> Vector2:
	if dir.is_zero_approx():
		return Vector2(0.0, 1.0)
	return Vector2(shown_poses().staff_form(actor.id), maxf(shown_poses().staff_grown(actor.id), 1.0))


## The head at `at`, moved its animation's `land` of the way to where its drawn point that strikes
## lies on the point its carrier strikes (as `StaffLook._landed`: a slam's hammer comes down on its
## impact; a grown weapon by its longer haft, `_longer`).
func _landed(at: Vector2, column: int, dir: Vector2) -> Vector2:
	_longer = Vector2.ZERO
	if dir.is_zero_approx():
		return at
	var land: float = shown_poses().staff_land(actor.id)
	if land <= 0.0:
		return at
	var form: StringName = shown_poses().staff_form_id(actor.id)
	var point: Vector2 = shown_poses().staff_land_point(actor.id)
	var tip: Vector2 = _tip(column)
	var made: Vector2 = _form_now(dir)
	var grip: Vector2 = shown_poses().staff_land_grip(actor.id)
	var weapon: Vector2 = StaffForms.weapon_tip(point, shown_poses().staff_land_plain(actor.id), form, tip, made, grip)
	_longer = StaffForms.drawn_tip(tip, weapon, land) - tip
	return StaffForms.landed_at(at, actor.hand_offset, land, point, form, tip, weapon, made, grip)


## The form on its head while its animation turns it into one (as `StaffLook._place_form`), in its
## glow's colour.
func _place_form(column: int, dir: Vector2) -> void:
	var made: Vector2 = _form_now(dir)
	if made.x <= 0.0 or sprite.texture == null:
		forms.hide_form()
		return
	var tint: Color = shown_poses().staff_glow_tint(actor.id)
	var colour: Color = ProjectilesScript.ramp_light(actor.ramp) if tint.is_equal_approx(Color.WHITE) else Color(tint.r, tint.g, tint.b, 1.0)
	var squash: float = maxf(-shown_poses().staff_stretch(actor.id), 0.0) * shown_poses().staff_land(actor.id)
	# A flail's head whirls out to the point its carrier strikes (`StaffForm.reach`).
	forms.reach_to(actor.hand_offset + shown_poses().staff_land_point(actor.id))
	forms.show_form(shown_poses().staff_form_id(actor.id), sprite, _tip(column) + _longer, made.x, made.y, squash, colour, shown_poses().staff_glow(actor.id), shown_poses().staff_infusions(actor.id))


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
			_face.modulate = Color(FACE_TINT, FACE_TINT.a * shown)
	# Its size as far as it has come, stretched by its animation.
	var size: Vector2 = Vector2.ONE * lerpf(APPEAR_SCALE, 1.0, shown) * _shown_stretch
	if size != _shown_size and sprite.texture != null:
		_shown_size = size
		var detail: float = float(ArtDetail.of(sprite.texture))
		sprite.offset = (Vector2(StaffLook.FRAME_SIZE, StaffLook.FRAME_SIZE) * 0.5 - StaffLook.GRIP) * detail
		ArtDetail.fit(sprite, size)
