class_name StaffForms
extends Node2D
## The forms one staff can take (`StaffForm`), as one node its look keeps over the staff's sprite: it
## shows the one its animation names (`StaffPoses.staff_form_id`, `CarrierCard.staff_form`) and hides
## the others. A form's node is made the first time it is shown, and kept. `contact` is where a
## form's striking point is, for the look that lands it on the point its carrier strikes.
##
## A new form: its name in `CarrierCard.STAFF_FORMS`, its `StaffForm` script (its shape, its shader),
## and one line in `make` and one in `contact`; tests/gameplay/player/test_staff_forms.gd fails for a
## name with none.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The forms made so far, by name, and the one on show (null for none).
var _made: Dictionary = {}
var _shown: StaffForm = null
## Where the next form shown has its head out at (`reach_to`).
var _reach: Vector2 = Vector2.INF


func _init() -> void:
	name = "Forms"


## A new node of the form `form` (`CarrierCard.STAFF_FORMS`), null for a name with none.
static func make(form: StringName) -> StaffForm:
	match form:
		&"hammer":
			return StaffHammer.new()
		&"spear":
			return StaffSpear.new()
		&"scythe":
			return StaffScythe.new()
		&"whip":
			return StaffWhip.new()
		&"flail":
			return StaffFlail.new()
		&"chakram":
			return StaffChakram.new()
		&"bazooka":
			return StaffBazooka.new()
		&"claws":
			return StaffClaws.new()
	return null


## The drawn point that strikes, from the grip, of a staff whose drawn tip is `tip` (from the grip, as
## stretched) and which is `made.x` of the way into the form `form`, `made.y` times its size: the tip
## with no form, a hammer head's lowest corner, a spear's point, a scythe blade's front edge, a lash's
## end, a flail's head on the tip, a bazooka's muzzle, the claws' middle talon's point, a chakram's ring's rim.
static func contact(form: StringName, tip: Vector2, made: Vector2) -> Vector2:
	match form:
		&"hammer":
			return StaffHammer.contact(tip, made)
		&"spear":
			return StaffSpear.contact(tip, made)
		&"scythe":
			return StaffScythe.contact(tip, made)
		&"whip":
			return StaffWhip.contact(tip, made)
		&"flail":
			return StaffFlail.contact(tip, made)
		&"chakram":
			return StaffChakram.contact(tip, made)
		&"bazooka":
			return StaffBazooka.contact(tip, made)
		&"claws":
			return StaffClaws.contact(tip, made)
	return tip


## How far each way round the grip the square of the form `form` reaches, for a staff whose drawn
## tip is `tip` and which is `made.x` of the way into it, `made.y` times its size, its head out at
## `head` (a flail's ball, from the grip): as its own node draws it (Feel's stand-ins' batch draws it
## in that square too).
static func square(form: StringName, made: Vector2, head: Vector2) -> float:
	match form:
		&"hammer":
			return StaffLook.HAMMER_EXTENT * made.y
		&"spear":
			return StaffSpear.EXTENT * made.y
		&"scythe":
			return StaffScythe.EXTENT * made.y
		&"flail":
			return maxf(StaffFlail.square(head, made.y), StaffFlail.EXTENT)
		&"bazooka":
			return StaffBazooka.EXTENT * made.y
		&"claws":
			return StaffClaws.EXTENT * made.y
		&"chakram":
			return StaffChakram.square(head, made.y)
	return 0.0


## The node of the form `form`, made now if it was not (null for a name with none).
func node_of(form: StringName) -> StaffForm:
	var made: StaffForm = _made.get(form, null)
	if made == null:
		made = make(form)
		if made == null:
			return null
		_made[form] = made
		add_child(made)
	return made


## The form on show, null for none.
func shown() -> StaffForm:
	return _shown


## Shows the form `form` on the staff (`StaffForm.show_on`'s numbers), and none of the others; hides
## every one for `&""`, a name with none or an `amount` of 0.
func show_form(form: StringName, sprite: Sprite2D, tip: Vector2, amount: float, size: float, squash: float, colour: Color, glow: float, infusions: PackedColorArray) -> void:
	var showing: StaffForm = node_of(form) if form != &"" and amount > 0.0 else null
	if _shown != null and _shown != showing:
		_shown.visible = false
	_shown = showing
	if showing != null:
		showing.reach = _reach
		showing.show_on(sprite, tip, amount, size, squash, colour, glow, infusions)


## Where the forms shown from now on have their head out at, in this node's parent's frame (the
## hand plus `StaffPoses.staff_land_point`; INF for none): a flail's head on its chain, a whip's
## lash's end (`StaffForm.reach`).
func reach_to(point: Vector2) -> void:
	_reach = point


## The share of the staff's drawn tip past which its sprite is not drawn now (`StaffForm.cut_share`:
## the form on show's, INF for none).
func cut_share() -> float:
	return _shown.cut_share() if _shown != null and _shown.visible else INF


## Cuts the staff drawn by `sprite` (by `material`, the shots' sprite shader on it) past `share` of its
## tip `tip` (from the grip, in world units, before any stretch: its column's), or draws it whole
## again for an INF `share`: what a look does with `cut_share` each time it shows a form.
static func cut_sprite(material: ShaderMaterial, sprite: Sprite2D, tip: Vector2, share: float) -> void:
	if material == null:
		return
	if not is_finite(share) or sprite.texture == null or tip.is_zero_approx():
		material.set_shader_parameter(&"staff_cut", Vector4.ZERO)
		return
	var detail: float = float(ArtDetail.of(sprite.texture))
	var frame: Vector2 = sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
	var grip: Vector2 = frame * 0.5 - sprite.offset
	material.set_shader_parameter(&"staff_cut", Vector4(tip.x * detail, tip.y * detail, share, 1.0))
	material.set_shader_parameter(&"staff_frame", Vector4(frame.x, frame.y, grip.x, grip.y))


## Hides the form on show.
func hide_form() -> void:
	if _shown != null:
		_shown.visible = false
	_shown = null


## Shows the form on show `amount` of the way formed (`StaffForm.fade`).
func fade(amount: float) -> void:
	if _shown != null:
		_shown.fade(amount)
