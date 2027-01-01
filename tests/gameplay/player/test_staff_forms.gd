extends "res://tests/support/suite.gd"
## The forms a staff can take (`CarrierCard.STAFF_FORMS`, gameplay/player/staff_forms.gd): every
## name has a node that draws it, a point that strikes and an outline its staff reshapes into, one is
## shown at a time with the staff's own sprite hidden under it (the whole staff morphs), and a spear's
## point is past the tip as far as the staff has reshaped.


func test_every_form_has_a_node_and_a_point_that_strikes() -> void:
	var tip := Vector2(16.0, 0.0)
	for form: StringName in CarrierCard.STAFF_FORMS:
		var made: StaffForm = StaffForms.make(form)
		check(made != null, "%s has a node" % form)
		if made != null:
			made.free()
		check(not StaffForms.contact(form, tip, Vector2(1.0, 1.0)).is_equal_approx(tip), "%s strikes with its own point, not the bare tip" % form)
	check(StaffForms.make(&"") == null, "no form, no node")
	check_equal(StaffForms.contact(&"", tip, Vector2(1.0, 1.0)), tip, "no form strikes with the tip")


func test_one_form_shows_at_a_time() -> void:
	var forms := StaffForms.new()
	var sprite := Sprite2D.new()
	root.add_child(forms)
	root.add_child(sprite)
	forms.show_form(&"hammer", sprite, Vector2(16.0, 0.0), 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	check(forms.shown() is StaffHammer and forms.shown().visible, "the hammer shows")
	forms.show_form(&"spear", sprite, Vector2(16.0, 0.0), 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	check(forms.shown() is StaffSpear and forms.shown().visible, "then the spear")
	check(not forms.node_of(&"hammer").visible, "and the hammer is hidden")
	forms.fade(0.0)
	check(not forms.shown().visible, "a fade to nothing hides it")
	forms.show_form(&"spear", sprite, Vector2(16.0, 0.0), 0.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	check(forms.shown() == null and not forms.node_of(&"spear").visible, "none shows at 0")
	forms.free()
	sprite.free()


func test_a_spears_point_grows_out_of_the_tip() -> void:
	var tip := Vector2(0.0, 16.0)
	check_equal(StaffSpear.contact(tip, Vector2(0.0, 1.0)), tip, "no spear: the tip")
	var half: Vector2 = StaffSpear.contact(tip, Vector2(0.4, 1.0))
	var whole: Vector2 = StaffSpear.contact(tip, Vector2(1.0, 1.0))
	check(half.y > tip.y and whole.y > half.y, "further out as it grows: %s, %s" % [half, whole])
	check(is_equal_approx(whole.y - tip.y, StaffSpear.BLADE_LONG), "a whole blade past the tip")
	check(is_equal_approx(StaffSpear.contact(tip, Vector2(1.0, 1.6)).y - tip.y, StaffSpear.BLADE_LONG * 1.6), "longer as its cards grew it")


func test_a_scythes_blade_grows_out_of_the_head() -> void:
	var tip := Vector2(16.0, 0.0)
	check_equal(StaffScythe.contact(tip, Vector2(0.0, 1.0)), tip, "no blade: the tip")
	var half: Vector2 = StaffScythe.contact(tip, Vector2(0.4, 1.0))
	var whole: Vector2 = StaffScythe.contact(tip, Vector2(1.0, 1.0))
	check(half.x > tip.x and whole.x > half.x, "further out as it grows: %s, %s" % [half, whole])
	check(is_equal_approx(whole.x - tip.x, StaffScythe.BLADE_FRONT), "its front edge past the tip")
	check(StaffScythe.BLADE_IN_RADIUS - StaffScythe.BLADE_IN_BACK < StaffScythe.BLADE_FRONT, "a crescent: its hollow's front is behind its edge")
	check(StaffScythe.BLADE_IN_RADIUS + StaffScythe.BLADE_IN_BACK > StaffScythe.BLADE_OUT_RADIUS + StaffScythe.BLADE_OUT_BACK, "and its hollow takes the back of the circle, so only the crescent is left")


func test_a_bazookas_muzzle_grows_out_of_the_tip() -> void:
	var tip := Vector2(16.0, 0.0)
	check_equal(StaffBazooka.contact(tip, Vector2(0.0, 1.0)), tip, "no bazooka: the tip")
	var half: Vector2 = StaffBazooka.contact(tip, Vector2(0.4, 1.0))
	var whole: Vector2 = StaffBazooka.contact(tip, Vector2(1.0, 1.0))
	check(half.x > tip.x and whole.x > half.x, "further out as it grows: %s, %s" % [half, whole])
	check(is_equal_approx(whole.x - tip.x, StaffBazooka.MUZZLE_LONG), "its muzzle's mouth past the tip")
	check(is_equal_approx(StaffBazooka.contact(tip, Vector2(1.0, 1.5)).x - tip.x, StaffBazooka.MUZZLE_LONG * 1.5), "longer as its cards grew it")
	check(StaffBazooka.TUBE_HALF_WIDE * 2.0 > 4.0 and StaffBazooka.TUBE_BUTT > 0.0, "a fat tube, the whole staff from behind the grip")


func test_a_katanas_point_grows_out_of_the_tip() -> void:
	var tip := Vector2(16.0, 0.0)
	check_equal(StaffKatana.contact(tip, Vector2(0.0, 1.0)), tip, "no katana: the tip")
	var half: Vector2 = StaffKatana.contact(tip, Vector2(0.4, 1.0))
	var whole: Vector2 = StaffKatana.contact(tip, Vector2(1.0, 1.0))
	check(half.x > tip.x and whole.x > half.x, "further out as it grows: %s, %s" % [half, whole])
	check(is_equal_approx(whole.x - tip.x, StaffKatana.BLADE_PAST), "its point a whole blade past the tip")
	check(whole.y < 0.0 and is_equal_approx(-whole.y, StaffKatana.BLADE_CURVE + StaffKatana.BLADE_HALF_WIDE), "curved back to its spine's side, against `across` (%s)" % whole.y)
	check(is_equal_approx(StaffKatana.contact(tip, Vector2(1.0, 2.0)).x - tip.x, StaffKatana.BLADE_PAST * 2.0), "longer as its cards grew it")
	var outline := PackedVector4Array()
	StaffKatana.outline(1.0, outline)
	check(is_equal_approx(outline[StaffMorph.STATIONS - 1].x, StaffKatana.BLADE_PAST) and outline[StaffMorph.STATIONS - 1].z == 0.0, "its outline ends on its point")
	check(is_equal_approx(outline[StaffMorph.STATIONS - 1].y, whole.y), "where its point strikes")
	check(StaffKatana.GUARD_HALF_WIDE > StaffKatana.GRIP_HALF_WIDE and StaffKatana.GUARD_HALF_WIDE > StaffKatana.BLADE_HALF_WIDE, "a guard wider than its grip and its blade")
	check_equal(StaffForms.haft(&"katana", 1.0), Vector4.ZERO, "its grip its own: no haft")


func test_every_form_has_an_outline_its_staff_reshapes_into() -> void:
	var into := PackedVector4Array()
	var reach: float = 16.0
	for form: StringName in CarrierCard.STAFF_FORMS:
		for size: float in [1.0, 1.6]:
			check(StaffForms.outline(form, size, into), "%s has an outline (StaffForms.outline and its form's `outline`)" % form)
			check_equal(into.size(), StaffMorph.STATIONS, "%s: all its stations written" % form)
			var last: float = -INF
			var widest: float = 0.0
			for station: Vector4 in into:
				var along: float = StaffMorph.along(station, reach)
				check(along >= last, "%s: its stations go from the grip out (%f after %f)" % [form, along, last])
				check(station.z >= 0.0, "%s: no station less than none wide" % form)
				last = along
				widest = maxf(widest, station.z)
			check(StaffMorph.along(into[0], reach) < 0.0, "%s: a whole weapon, from behind the grip" % form)
			check(last >= reach, "%s: out to its tip at least" % form)
			check(widest > 0.0, "%s: wide enough to be seen" % form)
			var haft: Vector4 = StaffForms.haft(form, size)
			check(haft.z >= 0.0 and (haft.z == 0.0 or haft.x < 0.0), "%s: a haft from behind the grip, or none" % form)
	check(not StaffForms.outline(&"", 1.0, into), "no form, no outline")
	check_equal(StaffForms.haft(&"", 1.0), Vector4.ZERO, "and no haft")


func test_the_morph_reshapes_then_hands_over() -> void:
	check_equal(StaffMorph.shaped(0.0), 0.0, "a staff at none")
	check(StaffMorph.shaped(0.25) > 0.0 and StaffMorph.shaped(0.25) < 1.0, "reshaping part way")
	check_equal(StaffMorph.shaped(StaffMorph.SHAPED_BY), 1.0, "reshaped by SHAPED_BY")
	check_equal(StaffMorph.handed(StaffMorph.HAND_FROM), 0.0, "the weapon takes over from there")
	check(StaffMorph.HAND_FROM >= StaffMorph.SHAPED_BY, "each stage ends where the next begins: no hand-over before the reshape is done")
	check_equal(StaffMorph.handed(StaffMorph.HAND_TO), 1.0, "the weapon alone by HAND_TO")
	check(StaffMorph.HAND_TO < 1.0, "a whole form is the weapon alone")
	var tip := Vector2(16.0, 0.0)
	for form: StringName in CarrierCard.STAFF_FORMS:
		if form == &"whip":
			continue
		check(StaffForms.contact(form, tip, Vector2(StaffMorph.SHAPED_BY, 1.0)).is_equal_approx(StaffForms.contact(form, tip, Vector2(1.0, 1.0))), "%s: strikes with its whole point once reshaped" % form)


func test_the_staffs_sprite_is_hidden_while_it_morphs() -> void:
	var forms := StaffForms.new()
	var sprite := Sprite2D.new()
	sprite.texture = load("res://content/wizard/staffs/curl/head@2x.png") as Texture2D
	sprite.hframes = StaffLook.DIRECTIONS
	sprite.vframes = StaffLook.RAMPS
	sprite.modulate = Color(1.0, 1.0, 1.0, 0.55)
	root.add_child(forms)
	root.add_child(sprite)
	for form: StringName in CarrierCard.STAFF_FORMS:
		forms.show_form(form, sprite, Vector2(16.0, 0.0), 0.3, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
		check(forms.hidden_sprite() == sprite and sprite.self_modulate.a == 0.0, "%s: the forms draw the staff, its sprite hidden" % form)
		check(is_equal_approx(sprite.modulate.a, 0.55), "%s: its look's own fade kept (handed to the morph)" % form)
		forms.show_form(form, sprite, Vector2(16.0, 0.0), 0.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
		check(forms.hidden_sprite() == null and sprite.self_modulate.a == 1.0, "%s: back to its sprite at none" % form)
	forms.show_form(&"hammer", sprite, Vector2(16.0, 0.0), 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	forms.hide_form()
	check_equal(sprite.self_modulate.a, 1.0, "and when the form is hidden")
	forms.show_form(&"spear", sprite, Vector2(16.0, 0.0), 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
	forms.fade(0.0)
	check_equal(sprite.self_modulate.a, 1.0, "and when it fades to none")
	forms.free()
	sprite.free()


func test_the_weapon_is_tinted_and_flashes_as_its_staff_is() -> void:
	var forms := StaffForms.new()
	var sprite := Sprite2D.new()
	sprite.texture = load("res://content/wizard/staffs/curl/head@2x.png") as Texture2D
	sprite.hframes = StaffLook.DIRECTIONS
	sprite.vframes = StaffLook.RAMPS
	root.add_child(forms)
	root.add_child(sprite)
	# A soul's look: pale and see-through (the owner, 2026-12-17: "Ghostly like the soul").
	var ghostly := Color(1.55, 1.9, 2.6, 0.36)
	sprite.modulate = ghostly
	for form: StringName in CarrierCard.STAFF_FORMS:
		forms.show_form(form, sprite, Vector2(16.0, 0.0), 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
		var drawn := forms.shown().material as ShaderMaterial
		if drawn != null:
			check((drawn.get_shader_parameter(&"morph_weapon_tint") as Color).is_equal_approx(ghostly), "%s: its weapon as ghostly as its staff" % form)
			check_equal(drawn.get_shader_parameter(&"morph_flash"), 0.0, "%s: no flash unhit" % form)
		else:
			check(forms.shown().modulate.is_equal_approx(ghostly), "%s: its lines as ghostly as its staff" % form)
		check((((forms.material as ShaderMaterial).get_shader_parameter(&"morph_tint")) as Color).is_equal_approx(ghostly), "%s: its staff reshaping as ghostly as its sprite" % form)
	# A hit's flash on the sprite (Feel's material, marked `HIT_FLASH`) flashes the weapon too.
	var flash := ShaderMaterial.new()
	flash.set_meta(StaffForms.HIT_FLASH, true)
	sprite.material = flash
	sprite.modulate = Color.WHITE
	for form: StringName in CarrierCard.STAFF_FORMS:
		forms.show_form(form, sprite, Vector2(16.0, 0.0), 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
		var drawn := forms.shown().material as ShaderMaterial
		if drawn != null:
			check_equal(drawn.get_shader_parameter(&"morph_flash"), 1.0, "%s: its weapon flashes with its staff" % form)
		else:
			check(forms.shown().modulate.r > 1.0, "%s: its lines flash white" % form)
		check_equal((forms.material as ShaderMaterial).get_shader_parameter(&"morph_flash"), 1.0, "%s: and the staff under it" % form)
	forms.free()
	sprite.free()


## The owner, 2026-12-18: a bigger hammer or spear is a longer weapon, its caster where a plain one's
## is. For every one of the head sheet's directions (and between), a weapon grown 6.55 times
## (`weapon_tip`) puts its drawn point that strikes (`weapon_contact`) on its grown strike point while
## its grip lands (`landed_at`) where a plain weapon's does; it is never shorter than its staff, a
## plain one is the staff's own, and while the staff is not reshaped into it, it is the staff's own.
func test_a_grown_hammer_and_spear_reach_out_while_their_grip_stays() -> void:
	var grown: float = pow(1.6, 4.0)
	for form: StringName in [&"hammer", &"spear"]:
		for n in StaffLook.DIRECTIONS * 2:
			var column: float = floorf(n * 0.5) * TAU / StaffLook.DIRECTIONS
			var tip: Vector2 = Vector2(16.0, 0.0).rotated(column)
			var aim: Vector2 = Vector2.RIGHT.rotated(n * TAU / (StaffLook.DIRECTIONS * 2))
			var plain: Vector2 = aim * 32.0
			var point: Vector2 = plain * grown
			var made := Vector2(1.0, grown)
			var weapon: Vector2 = StaffForms.weapon_tip(point, plain, form, tip, made)
			var plain_weapon: Vector2 = StaffForms.weapon_tip(plain, plain, form, tip, Vector2(1.0, 1.0))
			var plain_grip: Vector2 = StaffForms.landed_at(Vector2.ZERO, Vector2.ZERO, 1.0, plain, form, tip, plain_weapon, Vector2(1.0, 1.0))
			var grip: Vector2 = StaffForms.landed_at(Vector2.ZERO, Vector2.ZERO, 1.0, point, form, tip, weapon, made)
			var what: String = "a grown %s aiming %s" % [form, aim]
			check(grip.distance_to(plain_grip) <= 1.0, "%s lands its grip at %s, where a plain one's is (%s)" % [what, grip, plain_grip])
			check((grip + StaffForms.weapon_contact(form, tip, weapon, made)).distance_to(point) <= 1.0, "%s: its point on the point it strikes" % what)
			check(weapon.length() > tip.length() * 4.0, "%s is drawn longer (%.0f, its staff %.0f)" % [what, weapon.length(), tip.length()])
			if form == &"hammer":
				# The owner, 2026-12-18: "the center of the bottom head": the middle of its head's
				# striking end, off the haft's line by half the head's length, is what lands.
				var way: Vector2 = weapon.normalized()
				var off: Vector2 = grip + weapon - point
				var long: float = floorf(StaffLook.HAMMER_HALF_LONG * grown + 0.5)
				var across: float = off.dot(Vector2(-way.y, way.x))
				check(absf(across + StaffHammer.end_side(tip) * long) <= 0.5, "%s: its striking end's middle comes down on the ring's middle (%.2f across, not %.0f)" % [what, across, -StaffHammer.end_side(tip) * long])
		var tip := Vector2(16.0, 0.0)
		if form == &"spear":
			check_equal(StaffForms.weapon_tip(Vector2(32.0, 0.0), Vector2(32.0, 0.0), form, tip, Vector2(1.0, 1.0)), tip, "a plain %s is the staff's own length" % form)
		check_equal(StaffForms.weapon_tip(Vector2(200.0, 0.0), Vector2(32.0, 0.0), form, tip, Vector2(0.0, 6.0)), tip, "a staff not yet a %s is its own length" % form)
		check(StaffForms.weapon_tip(Vector2(20.0, 0.0), Vector2(20.0, 0.0), form, tip, Vector2(1.0, 6.0)).length() >= tip.length() - 0.001, "a grown %s against a wall is never shorter than its staff" % form)
		check(StaffForms.haft(form, 4.0).z > StaffForms.haft(form, 1.0).z * 3.9, "a grown %s's haft is as many times as thick" % form)
	var half: Vector2 = StaffForms.drawn_tip(Vector2(16.0, 0.0), Vector2(116.0, 0.0), 0.5)
	check_equal(half, Vector2(66.0, 0.0), "it grows as the staff lands, never in a jump")


## A wizard's spear (a `grip` that stays) beside a wall: its point on the wall, its shaft no shorter than its
## staff and its body only as far back as that needs, for a short staff, a long one and one stretched.
func test_a_spear_whose_caster_stays_ends_at_a_wall_beside_them() -> void:
	var made := Vector2(1.0, 1.0)
	for long: float in [14.0, 20.0, 29.0]:
		for out: float in [6.0, 20.0, 30.0, 60.0]:
			var tip := Vector2(long, 0.0)
			var point := Vector2(out, 0.0)
			var keeps := Vector2(-3.0, 0.0)
			var weapon: Vector2 = StaffForms.weapon_tip(point, point, &"spear", tip, made, keeps)
			var grip: Vector2 = StaffForms.landed_at(Vector2.ZERO, Vector2.ZERO, 1.0, point, &"spear", tip, weapon, made, keeps)
			var what: String = "a staff %.0f long, a wall %.0f away" % [long, out]
			check((grip + StaffForms.weapon_contact(&"spear", tip, weapon, made)).distance_to(point) <= 1.0, "%s: its point is on it" % what)
			var least: float = minf(long, StaffForms.KEPT_LEAST)
			check(weapon.length() >= least - 0.001, "%s: its shaft is no shorter than its staff (%.1f)" % [what, weapon.length()])
			check(absf(grip.x - minf(keeps.x, out - StaffSpear.BLADE_LONG - least)) <= 1.0, "%s: its body only as far back as it needs (%.1f)" % [what, grip.x])


## The owner, 2026-12-18: "the center of the bottom head. Like what a real hammer hits a nail with".
## A hammer of any size pointing any way strikes with the middle of one end of its head (a block
## across the staff, its middle along it): the end its swing brings down (`StaffPoses.up_side`), the
## bottom one on screen, and its smush keeps that end (`kept`).
func test_a_hammer_strikes_with_the_middle_of_its_heads_bottom_end() -> void:
	for size: float in [1.0, 1.6, pow(1.6, 4.0)]:
		for n in StaffLook.DIRECTIONS:
			var tip: Vector2 = Vector2(16.0, 0.0).rotated(n * TAU / StaffLook.DIRECTIONS)
			var past: Vector2 = StaffHammer.contact(tip, Vector2(1.0, size)) - tip
			var way: Vector2 = tip.normalized()
			var side: Vector2 = Vector2(-way.y, way.x)
			var thick: float = floorf(StaffLook.HAMMER_HALF_THICK * size + 0.5)
			var long: float = floorf(StaffLook.HAMMER_HALF_LONG * size + 0.5)
			var what: String = "a hammer %.2f times its size pointing %s" % [size, tip]
			check(is_equal_approx(past.dot(way), thick - StaffLook.HAMMER_BACK), "%s strikes with its head's middle along the staff: %s" % [what, past])
			check(is_equal_approx(absf(past.dot(side)), long), "%s strikes with an end of its head, %.0f off the staff's line: %s" % [what, long, past])
			var end: Vector2 = side * StaffHammer.end_side(tip)
			if absf(way.x) > 0.01:
				check(end.y > 0.0, "%s strikes with its head's bottom end: %s" % [what, past])
			# The end its swing brings down: the swing turns it toward that end (`up_side`'s turn).
			var swing: Vector2 = side * float(StaffPoses.up_side(Vector2(snappedf(way.x, 0.001), way.y)))
			check(end.dot(swing) > 0.0, "%s strikes with the end its swing leads with" % what)
			check_equal(StaffHammer.kept(tip), Vector2(StaffHammer.end_side(tip), 0.0), "%s keeps that end where it struck as it smushes" % what)


## Its smush keeps the end its staff's column strikes with, whichever way the landed haft is turned
## (`kept_on`: by the sprite's column, not the drawn tip, which can turn past straight up).
func test_a_hammer_keeps_the_end_its_column_strikes_with() -> void:
	var sprite := Sprite2D.new()
	sprite.hframes = StaffLook.DIRECTIONS
	for n in StaffLook.DIRECTIONS:
		sprite.frame_coords = Vector2i(n, 0)
		var tip: Vector2 = StaffLook.tip_of(n, 16.0)
		check_equal(StaffHammer.kept_on(sprite), StaffHammer.kept(tip), "column %d keeps the end it strikes with" % n)
	sprite.free()


## The owner, 2026-12-18 (#1461): its caster stays put. A plain hammer's body lands where it did when
## the middle of its head's long side struck (`StaffForms.anchor`), its haft turned (and drawn the
## little longer it takes) so the middle of its striking end lands on the point instead.
func test_a_plain_hammer_lands_its_caster_where_it_did() -> void:
	for n in StaffLook.DIRECTIONS:
		var tip: Vector2 = Vector2(16.0, 0.0).rotated(n * TAU / StaffLook.DIRECTIONS)
		var point: Vector2 = tip.normalized() * 32.0
		var made := Vector2(1.0, 1.0)
		var weapon: Vector2 = StaffForms.weapon_tip(point, point, &"hammer", tip, made)
		var grip: Vector2 = StaffForms.landed_at(Vector2.ZERO, Vector2.ZERO, 1.0, point, &"hammer", tip, weapon, made)
		var before: Vector2 = (point - tip - tip.normalized() * (floorf(StaffLook.HAMMER_HALF_THICK + 0.5) * 2.0 - StaffLook.HAMMER_BACK)).round()
		check(grip.distance_to(before) <= 1.0, "a plain hammer pointing %s lands its grip at %s, where it did (%s)" % [tip, grip, before])
		check((grip + StaffForms.weapon_contact(&"hammer", tip, weapon, made)).distance_to(point) <= 1.0, "pointing %s, its striking end's middle on the point" % tip)
		check(weapon.length() >= tip.length() and weapon.length() < tip.length() + 6.0, "pointing %s, its haft only a little longer (%.1f)" % [tip, weapon.length()])


## A smash's form, the wrecker, has no ball while that is out; hauled home it is whole on the tip at once, let go of far out
## a new one grows there, never at a jump (docs/STYLE.md, "Smooth").
func test_a_wreckers_ball_leaves_it_and_never_jumps_back() -> void:
	var form := StaffForms.make(&"wrecker") as StaffFlail
	var sprite := Sprite2D.new()
	root.add_child(form)
	root.add_child(sprite)
	var show: Callable = func(reach: Vector2) -> Vector2:
		form.reach = reach
		form.show_on(sprite, Vector2(16.0, 0.0), 1.0, 1.0, 0.0, Color.WHITE, 0.5, PackedColorArray())
		return (form.material as ShaderMaterial).get_shader_parameter(&"flail_head")
	check(show.call(Vector2(100.0, 0.0)) == StaffFlail.OFF, "none while it is out")
	check(show.call(Vector2(20.0, 0.0)) == StaffFlail.OFF and form.whole() == 1.0, "none while Feel's is on the tip")
	check(show.call(Vector2.INF) != StaffFlail.OFF and form.whole() == 1.0, "its own, whole, once that is home")
	show.call(Vector2(100.0, 0.0))
	show.call(Vector2.INF)
	check(form.whole() < 0.5, "let go of out there: a small one first (%.2f)" % form.whole())
	for _n in 600:
		show.call(Vector2.INF)
	check(form.get_process_delta_time() <= 0.0 or form.whole() == 1.0, "then whole again (%.2f)" % form.whole())
	form.free()
	sprite.free()
