extends "res://tests/support/suite.gd"
## The forms a staff can take (`CarrierCard.STAFF_FORMS`, gameplay/player/staff_forms.gd): every
## name has a node that draws it and a point that strikes, one is shown at a time, and a spear's
## point is past the tip as far as its blade has grown.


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
	check(StaffBazooka.TUBE_HALF_WIDE * 2.0 > 4.0 and StaffBazooka.STOCK_LONG > 0.0, "a fat tube, the staff's whole length and a stock behind the grip")
