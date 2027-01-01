class_name StaffForms
extends Node2D
## The forms one staff can take (`StaffForm`), as one node its look keeps over the staff's sprite: it
## shows the one its animation names (`StaffPoses.staff_form_id`, `CarrierCard.staff_form`) and hides
## the others. A form's node is made the first time it is shown, and kept. `contact` is where a
## form's striking point is, for the look that lands it on the point its carrier strikes.
##
## The whole staff morphs into its form (the owner, 2026-12-17: "it should morph the whole staff. This
## is how every morph animation should work"; `StaffMorph`): while a form shows, the staff's sprite is
## hidden (its `self_modulate`'s alpha, so its children, a hat, still show) and this node draws it
## instead, by its shader (MORPH_SHADER, core/projectiles/staff_morph.gdshader): the sprite's own art
## reshaping into the form's outline (`outline`), then handing over pixel by pixel to the weapon, its
## haft (`haft`) drawn here and its head by the form's node over it, so a whole form is the weapon
## alone. Feel's stand-ins and echoes draw the same by the same include (stand_in_ghosts.gd).
##
## A new form: its name in `CarrierCard.STAFF_FORMS`, its `StaffForm` script (its shape, its shader,
## its `outline` and `haft`), and one line in each of `make`, `contact`, `outline` and `haft`;
## tests/gameplay/player/test_staff_forms.gd fails for a name with none.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The staff reshaping into its form, drawn by this node.
const MORPH_SHADER: Shader = preload("res://core/projectiles/staff_morph.gdshader")
## Every form's haft (`haft`) at size 1, in world units: its butt behind the grip and its half width.
const HAFT_BUTT: float = -9.0
const HAFT_HALF: float = 1.0
## The square it draws in grows in steps of this many world units (redrawn only now and then).
const EXTENT_STEP: float = 16.0
## The meta a material carries when it is a hit's white flash (Feel's, put on a body's sprite while
## it flashes): a staff in a form flashes its reshaping art and its weapon white with it (the owner,
## 2026-12-17: "Fix it").
const HIT_FLASH: StringName = &"hit_flash"
## How far past white a lash's lines are lifted to flash (their modulate: they draw clamped white).
const LASH_FLASH: float = 16.0
## The longest drawn tip (world units from the grip) a form's square at its size is made for: a
## weapon drawn longer (`weapon_tip`) is drawn in one bigger by the rest (`far`).
const SQUARE_TIP: float = 24.0
## The forms drawn longer to reach a grown strike point (`weapon_tip`): the ones whose animations land
## (a slam's hammer, a javelin's spear); every other keeps its length.
const LONGER_FORMS: Array[StringName] = [&"hammer", &"spear"]
## The shortest haft (world units, grip to tip) a weapon whose caster stays needs (`least_kept`), however
## far its staff is stretched: a little longer than the longest staff at rest.
const KEPT_LEAST: float = 24.0

## The forms made so far, by name, and the one on show (null for none).
var _made: Dictionary = {}
var _shown: StaffForm = null
## Where the next form shown has its head out at (`reach_to`).
var _reach: Vector2 = Vector2.INF
## The sprite hidden while its staff morphs (null for none) and its own alpha before (put back after).
var _hidden: Sprite2D = null
var _hidden_alpha: float = 1.0
## The square drawn round the grip (0: none), and the outline handed to the shader: its form and size.
var _extent: float = 0.0
var _outline: PackedVector4Array = PackedVector4Array()
var _outline_form: StringName = &""
var _outline_size: float = 0.0
var _outline_far: float = 0.0
## The sheet and its frame last handed to the shader (its outline with it).
var _sheet: Texture2D = null
var _sheet_frame: int = -1
## Where the square was drawn round (the grip as last drawn).
var _drawn_at: Vector2 = Vector2.ZERO


func _init() -> void:
	name = "Forms"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var made := ShaderMaterial.new()
	made.shader = MORPH_SHADER
	material = made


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
		&"wrecker":
			return StaffFlail.new(true)
		&"bazooka":
			return StaffBazooka.new()
		&"claws":
			return StaffClaws.new()
		&"chakram":
			return StaffChakram.new()
		&"katana":
			return StaffKatana.new()
	return null


## The drawn point that strikes, from the grip, of a staff whose drawn tip is `tip` (from the grip, as
## stretched) and which is `made.x` of the way into the form `form`, `made.y` times its size: the tip
## with no form, the middle of a hammer head's striking end, a spear's point, a scythe blade's front edge, a lash's
## end, a flail's head on the tip, a bazooka's muzzle, the claws' middle talon's point, a chakram's ring's rim, a katana's point.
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
		&"flail", &"wrecker":
			return StaffFlail.contact(tip, made)
		&"bazooka":
			return StaffBazooka.contact(tip, made)
		&"claws":
			return StaffClaws.contact(tip, made)
		&"chakram":
			return StaffChakram.contact(tip, made)
		&"katana":
			return StaffKatana.contact(tip, made)
	return tip


## The drawn tip (from the grip) of the weapon of a staff whose animation lands it fully, so its
## drawn point that strikes comes down on `point`, the point its carrier strikes (from the hand), while
## its body lands where a plain weapon's would on `plain`, the point it would strike were its spell not
## grown (`StaffPoses.plain_point`). Its staff's own drawn tip is `tip` (from the grip, as stretched),
## and it is `made.x` of the way into the form `form`, `made.y` times its size. A bigger weapon moves
## its caster exactly as far as a plain one (the owner, 2026-12-18: "the caster stays in the same
## location but the weapons get longer/bigger like the rest of the weapons"): its haft is drawn longer
## by what the grown strike reaches further out, less what its grown head reaches itself (a hammer's
## thicker, longer head; a spear's longer blade), and turned the little it takes to point there (its
## shaders draw it along any way, its pixels and its head's detail as they are: `StaffMorph`). Never
## shorter than the staff (a grown head against a wall): then its body is moved back for the rest
## (`landed_at`). Its body is placed by its `anchor`, which for a hammer is not what strikes: its
## haft turns so its head's end strikes, at size 1 too. `tip` itself for a plain weapon whose anchor
## is what strikes, and for a staff in no form. With a `grip` (from the hand; `StaffPoses.grip_point`)
## its body stays there instead (`kept_grip`), and the haft is as long as reaches the point from it.
static func weapon_tip(point: Vector2, plain: Vector2, form: StringName, tip: Vector2, made: Vector2, grip: Vector2 = Vector2.INF) -> Vector2:
	if not LONGER_FORMS.has(form) or made.x <= 0.0 or not point.is_finite() or not plain.is_finite() or tip.is_zero_approx():
		return tip
	var way: Vector2 = tip.normalized()
	var least: float = tip.length()
	var want: Vector2 = Vector2.ZERO
	if grip.is_finite():
		want = point - kept_grip(grip, point, form, tip, made)
		least = least_kept(tip)
	else:
		var placed: Vector2 = anchor(form, tip, made.x)
		if made.y <= 1.0 and placed == contact(form, tip, Vector2(made.x, 1.0)):
			return tip
		want = point - plain + placed
	# The head's point that strikes in the haft's own frame (along it, across it), as on the staff's
	# own tip (`weapon_contact`): the haft is as long and turned as far as puts it on `want`.
	var off: Vector2 = contact(form, tip, made) - tip
	var along: float = off.dot(way)
	var across: float = off.dot(Vector2(-way.y, way.x))
	var out: float = want.length_squared() - across * across
	if out <= 0.0:
		return tip
	var reach: float = sqrt(out)
	var drawn: Vector2 = DMath.rotated(want.normalized(), -DMath.atan2(across, reach)) * maxf(reach - along, least)
	# Only a weapon is drawn longer: a staff not yet reshaped into it is its own length (its body
	# moved the rest, as ever), and one reshaping as far as it has (`StaffMorph.shaped`).
	return tip.lerp(drawn, StaffMorph.shaped(made.x))


## Where the grip of a weapon whose caster stays is drawn (from the hand): at `grip`, on the line to
## the point it strikes, `point`, or as far back along it as its shortest haft (`least_kept`) and its head
## need (against a wall). `tip` and `made` as for `contact`.
static func kept_grip(grip: Vector2, point: Vector2, form: StringName, tip: Vector2, made: Vector2) -> Vector2:
	var way: Vector2 = point.normalized()
	var least: float = contact(form, way * least_kept(tip), made).dot(way)
	return grip - way * maxf(least - (point - grip).dot(way), 0.0)


## The shortest haft of a weapon whose caster stays, on a staff whose drawn tip is `tip`: its staff's
## own, KEPT_LEAST at most.
static func least_kept(tip: Vector2) -> float:
	return minf(tip.length(), KEPT_LEAST)


## The drawn point (from the grip) a staff `made` of the way into the form `form` is landed from: where
## a plain (size 1) weapon's body is placed so that point lies on the point struck. Its point that
## strikes at size 1 (`contact`), but a hammer's: the middle of its head's side away from the grip
## (`StaffHammer.anchor`), where its body landed before its head's end struck, so the caster stays put
## and its haft turns (`weapon_tip`).
static func anchor(form: StringName, tip: Vector2, made: float) -> Vector2:
	if form == &"hammer":
		return StaffHammer.anchor(tip, made)
	return contact(form, tip, Vector2(made, 1.0))


## The drawn point that strikes (from the grip) of the weapon whose tip is `weapon` (`weapon_tip`)
## on a staff whose own drawn tip is `tip`, `made` as for `contact`: its head's point as `contact`
## puts it on the staff's own tip, turned with the haft. `contact` itself for a weapon no longer than
## its staff.
static func weapon_contact(form: StringName, tip: Vector2, weapon: Vector2, made: Vector2) -> Vector2:
	var at_tip: Vector2 = contact(form, tip, made)
	if weapon == tip or tip.is_zero_approx() or weapon.is_zero_approx():
		return at_tip - tip + weapon
	var off: Vector2 = at_tip - tip
	var from: Vector2 = tip.normalized()
	var way: Vector2 = weapon.normalized()
	var side: Vector2 = Vector2(-way.y, way.x)
	return weapon + way * off.dot(from) + side * off.dot(Vector2(-from.y, from.x))


## Where a staff's grip is put while its animation lands it (`land`, 0 to 1): `at`, moved `land` of
## the way to where the drawn point that strikes of its weapon (`weapon_contact`: its tip `weapon`
## from the grip, `weapon_tip`, on a staff whose own tip is `tip`) lies on `point`, the point its
## carrier strikes (from `hand`). With a grown weapon that is where a plain one's body lands
## (`weapon_tip`). With a `grip` it goes there and stays (`kept_grip`), even as its weapon turns back
## into the staff and no longer reaches. In whole pixels.
static func landed_at(at: Vector2, hand: Vector2, land: float, point: Vector2, form: StringName, tip: Vector2, weapon: Vector2, made: Vector2, grip: Vector2 = Vector2.INF) -> Vector2:
	if land <= 0.0 or not point.is_finite():
		return at
	if grip.is_finite():
		return at.lerp(hand + kept_grip(grip, point, form, tip, made), land).round()
	return at.lerp(hand + point - weapon_contact(form, tip, weapon, made), land).round()


## The drawn tip `land` of the way from the staff's own, `tip`, to its landed weapon's, `weapon`
## (`weapon_tip`): it grows as the staff lands, never in a jump (docs/STYLE.md, "Smooth").
static func drawn_tip(tip: Vector2, weapon: Vector2, land: float) -> Vector2:
	if land <= 0.0 or weapon == tip:
		return tip
	return tip.lerp(weapon, minf(land, 1.0))


## The outline a staff reshapes into to become the form `form` at size `size` (its stations: where
## along, from its tip or its grip, its middle's offset and its half width; `StaffMorph`), written in
## `into` (made `StaffMorph.STATIONS` long); false, and nothing written, for a name with none.
static func outline(form: StringName, size: float, into: PackedVector4Array) -> bool:
	match form:
		&"hammer":
			StaffHammer.outline(size, into)
		&"spear":
			StaffSpear.outline(size, into)
		&"scythe":
			StaffScythe.outline(size, into)
		&"whip":
			StaffWhip.outline(size, into)
		&"flail", &"wrecker":
			StaffFlail.outline(size, into)
		&"bazooka":
			StaffBazooka.outline(size, into)
		&"claws":
			StaffClaws.outline(size, into)
		&"chakram":
			StaffChakram.outline(size, into)
		&"katana":
			StaffKatana.outline(size, into)
		_:
			return false
	return true


## The haft of the form `form` at size `size`, drawn from the grip as the staff reshapes (x its butt
## from the grip, y its end from the tip, z its half width, in world units; z 0 for none): zero for a
## name with none.
static func haft(form: StringName, size: float) -> Vector4:
	match form:
		&"hammer":
			return StaffHammer.haft(size)
		&"spear":
			return StaffSpear.haft(size)
		&"scythe":
			return StaffScythe.haft(size)
		&"whip":
			return StaffWhip.haft(size)
		&"flail", &"wrecker":
			return StaffFlail.haft(size)
		&"bazooka":
			return StaffBazooka.haft(size)
		&"claws":
			return StaffClaws.haft(size)
		&"chakram":
			return StaffChakram.haft(size)
		&"katana":
			return StaffKatana.haft(size)
	return Vector4.ZERO


## How far each way round the grip the square of the form `form` reaches, for a staff whose drawn
## tip is `tip` and which is `made.x` of the way into it, `made.y` times its size, its head out at
## `head` (a flail's ball, a chakram's ring, from the grip): as its own node draws it (Feel's stand-ins' batch draws it
## in that square too, with the staff reshaping under it: never less than the staff's art,
## `StaffMorph.STAFF_EXTENT`).
## A weapon drawn longer than its staff (`weapon_tip`), its drawn tip `tip_length` out, reaches as
## much further past SQUARE_TIP (`far`).
static func square(form: StringName, made: Vector2, head: Vector2, tip_length: float = 0.0) -> float:
	var own: float = 0.0
	match form:
		&"hammer":
			own = StaffLook.HAMMER_EXTENT * made.y + far(tip_length)
		&"spear":
			own = StaffSpear.EXTENT * made.y + far(tip_length)
		&"scythe":
			own = StaffScythe.EXTENT * made.y
		&"flail", &"wrecker":
			own = maxf(StaffFlail.square(head, made.y), StaffFlail.EXTENT)
		&"bazooka":
			own = StaffBazooka.EXTENT * made.y
		&"claws":
			own = StaffClaws.EXTENT * made.y
		&"chakram":
			own = StaffChakram.square(head, made.y)
		&"katana":
			own = StaffKatana.EXTENT * made.y
	return maxf(own, StaffMorph.STAFF_EXTENT)


## How much further than its square at its size a weapon whose drawn tip is `tip_length` out reaches
## (`weapon_tip`: a grown hammer's or spear's haft), in steps of EXTENT_STEP (so a square is drawn
## again only now and then): 0 for one no longer than SQUARE_TIP.
static func far(tip_length: float) -> float:
	return ceilf(maxf(tip_length - SQUARE_TIP, 0.0) / EXTENT_STEP) * EXTENT_STEP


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
	if showing == null:
		_unmorph()
		return
	showing.reach = _reach
	showing.show_on(sprite, tip, amount, size, squash, colour, glow, infusions)
	_morph(form, sprite, tip, amount, size, infusions[0] if infusions.size() > 0 else colour)


## Where the forms shown from now on have their head out at, in this node's parent's frame (the
## hand plus `StaffPoses.staff_land_point`; INF for none): a flail's head on its chain, a whip's
## lash's end (`StaffForm.reach`).
func reach_to(point: Vector2) -> void:
	_reach = point


## Hides the form on show (the staff's sprite shows again).
func hide_form() -> void:
	if _shown != null:
		_shown.visible = false
	_shown = null
	_unmorph()


## Shows the form on show `amount` of the way formed (`StaffForm.fade`), the staff under it as far
## reshaped.
func fade(amount: float) -> void:
	if _shown != null:
		_shown.fade(amount)
	if amount <= 0.0:
		_unmorph()
	elif _hidden != null:
		(material as ShaderMaterial).set_shader_parameter(&"morph", amount)


## The sprite this node draws in its place while its staff morphs (null for none).
func hidden_sprite() -> Sprite2D:
	return _hidden


## The staff drawn by `sprite`, whose drawn tip is `tip` from the grip, `amount` of the way into the
## form `form` of size `size`, drawn here in the sprite's place (`MORPH_SHADER`), its haft bound in
## `band`. Only what changed is handed over again but the numbers that move.
func _morph(form: StringName, sprite: Sprite2D, tip: Vector2, amount: float, size: float, band: Color) -> void:
	if sprite.texture == null:
		_unmorph()
		return
	if _hidden != sprite:
		_unmorph()
		_hidden = sprite
		_hidden_alpha = sprite.self_modulate.a
	if sprite.self_modulate.a != 0.0:
		sprite.self_modulate.a = 0.0
	var shown := material as ShaderMaterial
	var reach: float = tip.length()
	if form != _outline_form or size != _outline_size:
		_outline_form = form
		_outline_size = size
		outline(form, size, _outline)
		_outline_far = maxf(StaffMorph.along(_outline[StaffMorph.STATIONS - 1], 0.0), 0.0)
		shown.set_shader_parameter(&"morph_outline", _outline)
		shown.set_shader_parameter(&"morph_haft", haft(form, size))
	if sprite.texture != _sheet or sprite.frame != _sheet_frame:
		if sprite.texture != _sheet:
			_sheet = sprite.texture
			shown.set_shader_parameter(&"morph_sheet", _sheet)
		_sheet_frame = sprite.frame
		shown.set_shader_parameter(&"morph_staff", StaffMorph.profile(sprite))
	var frames := Vector2(maxi(sprite.hframes, 1), maxi(sprite.vframes, 1))
	shown.set_shader_parameter(&"morph_frame", Vector4(sprite.frame_coords.x / frames.x, sprite.frame_coords.y / frames.y, 1.0 / frames.x, 1.0 / frames.y))
	var rect: Rect2 = sprite.get_rect()
	shown.set_shader_parameter(&"morph_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	shown.set_shader_parameter(&"morph_scale", sprite.scale)
	shown.set_shader_parameter(&"morph_flip", 1.0 if sprite.flip_h else 0.0)
	shown.set_shader_parameter(&"morph_grip", sprite.position)
	shown.set_shader_parameter(&"morph_turn", Vector2(cos(sprite.rotation), sin(sprite.rotation)))
	# The sprite's look (its modulates: a soul's pale see-through wash; a hit's white flash) on the
	# staff reshaping and on its weapon alike (the owner, 2026-12-17: a soul's weapon "Ghostly like
	# the soul", and the weapon flashes when hit as the staff does).
	var tint: Color = sprite.modulate * Color(sprite.self_modulate.r, sprite.self_modulate.g, sprite.self_modulate.b, _hidden_alpha)
	var flash: float = 1.0 if sprite.material != null and sprite.material.has_meta(HIT_FLASH) else 0.0
	shown.set_shader_parameter(&"morph_tint", tint)
	shown.set_shader_parameter(&"morph_flash", flash)
	_light_form(tint, flash)
	shown.set_shader_parameter(&"morph", amount)
	shown.set_shader_parameter(&"morph_dir", tip / reach if reach > 0.0 else Vector2.RIGHT)
	shown.set_shader_parameter(&"morph_reach", reach)
	shown.set_shader_parameter(&"morph_band", band)
	# Its square round the grip: the staff's art, and the weapon's outline as far as it reaches.
	var needed: float = maxf(StaffMorph.STAFF_EXTENT * maxf(absf(sprite.scale.x), absf(sprite.scale.y)) * float(ArtDetail.of(sprite.texture)), reach + _outline_far + 8.0)
	needed = ceilf(needed / EXTENT_STEP) * EXTENT_STEP
	# Drawn EXTENT_STEP bigger, round where the grip was: redrawn only when it grows or the grip
	# moves further than that (a hover's bob, a swing's push are not).
	var at: Vector2 = sprite.position
	var moved: Vector2 = (at - _drawn_at).abs()
	if needed != _extent or maxf(moved.x, moved.y) > EXTENT_STEP:
		_extent = needed
		_drawn_at = at
		queue_redraw()


## Leaving the tree (its look gone, or remade) puts its staff's sprite back.
func _exit_tree() -> void:
	_unmorph()


## The form on show tinted `tint` and flashing at `flash` 1 as its staff's sprite is: a shader form by
## its shader (`morph_weapon_tint`, `morph_flash`), a lash's lines by its modulate.
func _light_form(tint: Color, flash: float) -> void:
	if _shown == null:
		return
	var drawn := _shown.material as ShaderMaterial
	if drawn != null:
		drawn.set_shader_parameter(&"morph_weapon_tint", tint)
		drawn.set_shader_parameter(&"morph_flash", flash)
		return
	var lit: Color = Color(LASH_FLASH, LASH_FLASH, LASH_FLASH, tint.a) if flash > 0.0 else tint
	if _shown.modulate != lit:
		_shown.modulate = lit


## The staff's sprite shown again and nothing drawn here (no form on show).
func _unmorph() -> void:
	if _hidden != null and is_instance_valid(_hidden):
		_hidden.self_modulate.a = _hidden_alpha
	_hidden = null
	if _extent != 0.0:
		_extent = 0.0
		queue_redraw()


## The square the staff reshapes in, round its grip (none while no form shows).
func _draw() -> void:
	if _extent <= 0.0:
		return
	var half: float = _extent + EXTENT_STEP
	draw_rect(Rect2(_drawn_at - Vector2.ONE * half, Vector2.ONE * half * 2.0), Color.WHITE)
