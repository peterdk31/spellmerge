extends "res://tests/support/suite.gd"
## The floating staff (living staffs H3, docs/milestones/M2-living-staffs.md, "The player"): each
## staff button puts its own head and personality on show, and the shot leaves from that head's
## tip in every direction; pressing an empty staff still shows it; the staff hovers on the hand
## and the face goes with it; down, it lies flat with its eyes shut, and stands up again when
## revived; the hurt circle covers the face and the grip; while it swings (melee I2) the body
## shows the column of its swing, not of its aim. The real wizard scene and the four
## starter heads, on the stand-in spell runtime.
const WizardFixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const HEADS: Array[StringName] = [&"curl", &"star", &"moon", &"crystal"]
const HEAD_STAFFS: Array[StaffBase] = [
	preload("res://content/wizard/staffs/curl/curl.tres"),
	preload("res://content/wizard/staffs/star/star.tres"),
	preload("res://content/wizard/staffs/moon/moon.tres"),
	preload("res://content/wizard/staffs/crystal/crystal.tres"),
]
const BUTTONS: Array[StringName] = [&"staff_1", &"staff_2", &"staff_3", &"staff_4"]
const BOLTS: Array = [[&"bolt"], [&"bolt"], [&"bolt"], [&"bolt"]]

var _world: WizardFixture
var _heads: Array[StaffBase] = []


func before_each() -> void:
	_world = WizardFixture.new(root, true)
	_heads.assign(HEAD_STAFFS)


func after_each() -> void:
	_world.free_all()


func _wizard(cards: Array = BOLTS) -> Actor:
	return _world.wizard(0, Vector2(100.0, 100.0), cards, null, true, _heads)


## Press and let go of staff button `at`, and wait out the poof (H4) that swaps the body.
func _press(at: int) -> void:
	_world.hold(0, BUTTONS[at])
	_world.run(1, false)
	_world.release(0, BUTTONS[at])
	_world.run(roundi(StaffLook.POOF_TIME / WizardFixture.STEP) + 1, false)


func _face(body: Actor) -> Face:
	return body.get_node(^"Face") as Face


func test_each_button_shows_its_head_and_personality() -> void:
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	_world.run(1, false)
	check_equal(look.shown_staff(), 0, "the RB staff shows first")
	for at in [1, 3, 2, 0]:
		_press(at)
		check_equal(body.caster.current, at, "staff %d is on show after its press" % at)
		check(sprite.texture == _heads[at].head, "the %s head shows" % HEADS[at])
		check_equal(int(_face(body).style), _heads[at].face_style, "with the %s personality's eyes" % HEADS[at])
		check_equal(int(_face(body).resting_mood), _heads[at].resting_mood, "and its resting brows")


func test_an_empty_staff_still_shows_when_pressed() -> void:
	var body := _wizard([[&"bolt"], [], [], []])
	_world.fake.origins.clear()
	_press(2)
	check_equal(body.caster.current, 2, "the empty LB staff is on show")
	check(_world.fake.origins.is_empty(), "and casts nothing")


func test_the_shot_leaves_from_the_tip_of_the_head_on_show_in_every_direction() -> void:
	var body := _wizard()
	for at in HEADS.size():
		for aim: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2(-1.0, 1.0).normalized()]:
			_world.input.send_virtual_aim(0, aim)
			_world.fake.origins.clear()
			_press(at)
			var expected: Vector2 = body.aim_pivot() + aim * _heads[at].tip
			check(not _world.fake.origins.is_empty() and _world.fake.origins[0].distance_to(expected) < 0.01,
					"%s aimed %s: the shot leaves its tip %s, got %s" % [HEADS[at], aim, expected, _world.fake.origins])
			check(body.muzzle_position().distance_to(expected) < 0.01, "and the muzzle is there")


## A staff's `butt` (S6 item 9: the swap's look covers the staff from there to its tip) is where its
## head sheet's art ends behind the grip, pointing right (column 0), to a pixel; and the actor's
## `butt_position` is that far behind the hand, against the aim, for the staff on show.
func test_the_butt_is_where_the_staffs_art_ends_behind_the_grip() -> void:
	for staff: StaffBase in _heads:
		# Measured in world pixels: a sheet at 2x detail (ArtDetail) has two art pixels a world pixel.
		var image: Image = staff.head.get_image()
		var detail: int = ArtDetail.of(staff.head)
		var frame: int = StaffLook.FRAME_SIZE * detail
		var left: int = frame
		for x in frame:
			for y in frame:
				if image.get_pixel(x, y).a > 0.1:
					left = mini(left, x)
		var behind: float = StaffLook.GRIP.x - float(left) / float(detail)
		check(absf(behind - staff.butt) <= 1.0, "%s: its art ends %.1f px behind the grip, its butt says %.0f" % [staff.id, behind, staff.butt])
	var body := _wizard()
	for at in _heads.size():
		_press(at)
		var butt: float = body.caster.staff_of(body.caster.current).butt
		check(body.butt_position().is_equal_approx(body.aim_pivot() - body.aim * butt), "staff %d: the butt is %.0f px behind the hand" % [at, butt])


func test_it_hovers_on_the_hand_and_the_face_goes_with_it() -> void:
	var body := _wizard()
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var face := _face(body)
	var heights: Dictionary = {}
	for i in 40:
		_world.run(1, false)
		var lift: float = sprite.position.y - body.hand_offset.y
		check(absf(lift) <= ceilf(StaffLook.HOVER_BOB), "the grip stays on the hand, give or take the bob (got %.1f)" % lift)
		check_equal(face.body_offset, sprite.position - body.hand_offset, "the face is told where the body is")
		heights[lift] = true
	check(heights.size() > 1, "it bobs")


func test_down_it_lies_flat_with_its_eyes_shut_and_stands_up_when_revived() -> void:
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	_world.input.send_virtual_aim(0, Vector2.LEFT)
	_world.run(1, false)
	_world.hurt(body, body.health.max_health)
	_world.run(1, false)
	check(body.is_down(), "it is down")
	check(sprite.position.y < -StaffLook.DOWN_LIFT - 4.0, "it falls, never at once")
	_world.run(ceili(PlayerMotion.FALL_TIME / WizardFixture.STEP), false)
	check_equal(sprite.position, Vector2(0.0, -StaffLook.DOWN_LIFT), "on the floor")
	check_equal(look.direction(), StaffLook.DIRECTIONS / 2, "lying flat the way it faced (left)")
	check(_face(body).is_shut() and _face(body).mood() == Face.Mood.WORRIED, "eyes shut, brows worried")
	WizardFixture.downed(body).revive(1)
	_world.run(1, false)
	check(not body.is_down(), "revived")
	_world.run(ceili(PlayerMotion.RISE_TIME / WizardFixture.STEP), false)
	check(absf(sprite.position.y - body.hand_offset.y) <= ceilf(StaffLook.HOVER_BOB), "back up on the hand")


func test_the_hurt_circle_covers_the_face_and_the_grip() -> void:
	var body := _wizard()
	var hurtbox: Hurtbox = body.hurtbox
	var face := _face(body)
	# The middle of the eyes (9 x 5 px from the anchor) and the grip.
	var eyes: Vector2 = face.anchor + Vector2(4.5, 2.5)
	check(eyes.distance_to(hurtbox.offset) <= hurtbox.radius, "the eyes are inside the hurt circle")
	check(body.hand_offset.distance_to(hurtbox.offset) <= hurtbox.radius, "and so is the grip")
	check(hurtbox.radius >= 8.0, "as big as the wizard's was")


func test_while_it_swings_the_body_shows_the_swing_not_the_aim() -> void:
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	_world.run(1, false)
	check_equal(look.direction(), 0, "aimed right, the right column")
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3(deg_to_rad(60.0), 0.0, 0.0)]
	_world.run(1, false)
	check_equal(look.direction(), StaffLook.direction_of(Vector2.from_angle(deg_to_rad(60.0))), "mid-swing, the column of the swing")
	check_equal(sprite.frame_coords.x, look.direction(), "and the sprite shows it")
	_world.fake.staff_poses.erase(body.id)
	_world.run(1, false)
	check_equal(look.direction(), 0, "after the swing, the aim again")


func test_a_pose_lifts_and_pushes_the_body_and_leaves_its_shadow() -> void:
	# A slam's wind-up: risen 10 px and drawn back 5 along the aim.
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	_world.run(1, false)
	var rest: Vector2 = sprite.position - Vector2(0.0, sprite.position.y - body.hand_offset.y)
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3(0.0, 10.0, -5.0)]
	_world.run(1, false)
	check_equal(look.pose_offset(0.0), Vector2(-5.0, -10.0), "up 10, back 5")
	check(absf(sprite.position.x - (rest.x - 5.0)) < 0.01, "the body is drawn back: %s" % sprite.position)
	check(sprite.position.y < body.hand_offset.y - 8.0, "and risen: %s" % sprite.position)
	var shadow := body.get_node(^"Shadow") as Node2D
	check_equal(shadow.position, Vector2.ZERO, "its shadow stays on the floor")
	_world.fake.staff_poses.erase(body.id)
	_world.run(1, false)
	check_equal(look.pose_offset(0.0), Vector2.ZERO, "back on its hover after")


func test_a_landing_pose_puts_the_tip_on_the_point_struck_whichever_way_it_faces() -> void:
	# A slam's strike: turned 35 degrees at the floor, its tip landed 20 px along the aim.
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	for aim: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1.0, 1.0).normalized()]:
		var side: float = 1.0 if aim.x >= 0.0 else -1.0
		_world.fake.staff_poses[body.id] = [aim, Vector3(deg_to_rad(35.0) * side, 0.0, 6.0), 0.0, 0.0, &"", Color.WHITE, 1.0, aim * 20.0]
		_world.run(1, false)
		var tip: Vector2 = sprite.position + Vector2.RIGHT.rotated(look.direction() * TAU / StaffLook.DIRECTIONS) * body.reach()
		var struck: Vector2 = body.hand_offset + aim * 20.0
		check(tip.distance_to(struck) <= 1.0, "aiming %s the tip %s lands on the point struck %s" % [aim, tip, struck])
		check(look.tip_position().distance_to(body.global_position + struck) <= 1.0, "and says so: %s" % look.tip_position())
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3(deg_to_rad(35.0), 0.0, 6.0), 0.0, 0.0, &"", Color.WHITE, 0.5, Vector2(20.0, 0.0)]
	_world.run(1, false)
	var half: Vector2 = sprite.position
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3(deg_to_rad(35.0), 0.0, 6.0), 0.0, 0.0, &"", Color.WHITE, 0.0, Vector2(20.0, 0.0)]
	_world.run(1, false)
	check(sprite.position.distance_to(half) > 3.0, "half a land is half way there, none is the plain pose: %s, %s" % [half, sprite.position])
	_world.fake.staff_poses.erase(body.id)
	_world.run(1, false)
	check_equal(look.pose_offset(0.0), Vector2.ZERO, "back on its hover after")


func test_a_glowing_pose_lights_the_body_in_its_colour_then_lets_go() -> void:
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	_world.run(1, false)
	check(not look.is_glowing(sprite) and sprite.material == null, "no glow at rest")
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3(0.0, 10.0, -5.0), 0.8]
	_world.run(1, false)
	check(look.is_glowing(sprite), "glowing while the pose does")
	var material := sprite.material as ShaderMaterial
	check(is_equal_approx(material.get_shader_parameter(&"sprite_glow") as float, 0.8 * StaffLook.POSE_GLOW), "as strongly as the pose says")
	check((material.get_shader_parameter(&"glow_color") as Color).is_equal_approx(look.light_color()), "in its ramp's colour")
	check_equal((material.get_shader_parameter(&"core_override") as Color).a, 0.0, "keeping the staff's own colours")
	_world.fake.staff_poses.erase(body.id)
	_world.run(1, false)
	check(not look.is_glowing(sprite) and sprite.material == null, "the sprite is given back after")


func test_a_hammer_pose_grows_a_hammer_on_the_staff_then_lets_go() -> void:
	# A slam's `form` channel with its `staff_form` "hammer" (the owner, 2026-11-08): the staff's Hammer node, over the staff and
	# under its face, shown while the pose turns it, where the staff is and pointing as it does.
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var hammer: Node2D = look.hammer_node()
	check(hammer != null and hammer.get_parent().get_index() == sprite.get_index() + 1, "drawn right over the staff (its forms node)")
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	_world.run(1, false)
	check(not hammer.visible, "no hammer at rest")
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.0, &"", Color.WHITE, 0.0, Vector2.INF, 0.6, 1.0]
	_world.run(1, false)
	check(hammer.visible, "shown while the pose turns the staff into it")
	var material := hammer.material as ShaderMaterial
	check(material.shader == StaffLook.HAMMER_SHADER, "by the hammer's shader")
	check(is_equal_approx(material.get_shader_parameter(&"hammer") as float, 0.6), "as far as the pose says")
	check(is_equal_approx(material.get_shader_parameter(&"hammer_size") as float, 1.0), "a slam no card grew draws it at size 1")
	check((material.get_shader_parameter(&"hammer_dir") as Vector2).is_equal_approx(Vector2.RIGHT), "pointing as the staff's column does")
	check(is_equal_approx(material.get_shader_parameter(&"hammer_reach") as float, body.reach()), "over its tip")
	check_equal(hammer.scale, Vector2.ONE, "never scaled itself: its head smushes by its own rule")
	check_equal(hammer.position, sprite.position, "where the staff is")
	check_equal(material.get_shader_parameter(&"hammer_squash"), 0.0, "its head whole while the staff is not squashed")
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, -0.1, &"", Color.WHITE, 0.0, Vector2.INF, 1.0, 1.0]
	_world.run(1, false)
	check_equal(material.get_shader_parameter(&"hammer_squash"), 0.0, "not by a crouch while it is raised (not landed)")
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, -0.25, &"", Color.WHITE, 1.0, Vector2(20.0, 0.0), 1.0, 1.0]
	_world.run(1, false)
	check(is_equal_approx(material.get_shader_parameter(&"hammer_squash") as float, 0.25), "and smushed as the staff is squashed, landing")
	var drawn: Vector2 = sprite.global_transform * ArtDetail.to_art(sprite.texture, Vector2.RIGHT * body.reach())
	# Landed, its haft turns up the little it takes to bring its head's bottom end onto the point (the
	# owner, 2026-12-18), drawn as much longer as that takes, from the drawn tip of the squashed staff.
	var reach: float = material.get_shader_parameter(&"hammer_reach") as float
	var own: float = (drawn - sprite.global_position).length()
	check(reach >= own - 0.001 and reach < own + 6.0, "on the drawn tip of the squashed staff, a little longer (%.1f, its staff %.1f)" % [reach, own])
	check((material.get_shader_parameter(&"hammer_dir") as Vector2).y < 0.0, "turned up, its bottom end on the point")
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.3, &"", Color.WHITE, 0.0, Vector2.INF, 1.0, 1.0]
	_world.run(1, false)
	check_equal(material.get_shader_parameter(&"hammer_squash"), 0.0, "not by a stretch (the smear of its fall)")
	check((material.get_shader_parameter(&"glow_color") as Color).is_equal_approx(look.light_color()), "bound in its ramp's colour")
	_world.fake.staff_poses.erase(body.id)
	_world.run(1, false)
	check(hammer.visible, "broken off, it falls back into the staff, never at once")
	_world.run(ceili(StaffLook.FORM_OFF / WizardFixture.STEP), false)
	check(not hammer.visible, "gone after")


func test_the_middle_of_the_hammers_bottom_end_is_what_strikes() -> void:
	# The owner, 2026-12-18: "the center of the bottom head. Like what a real hammer hits a nail with".
	# The point a landing puts on its strike is the tip, or while the staff is a hammer the middle of
	# its head's bottom end: half the head's length below the staff aimed right, its middle along it
	# (StaffLook.HAMMER_*), and its smush keeps that end.
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.0, &"", Color.WHITE, 0.0, Vector2.INF, 0.0, 1.0]
	_world.run(1, false)
	check(look.contact_position().is_equal_approx(look.tip_position()), "a staff strikes with its tip")
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.0, &"", Color.WHITE, 0.0, Vector2.INF, 1.0, 1.0]
	_world.run(1, false)
	var past: Vector2 = look.contact_position() - look.tip_position()
	check(is_equal_approx(past.x, floorf(StaffLook.HAMMER_HALF_THICK + 0.5) - StaffLook.HAMMER_BACK), "a hammer strikes with its head's middle along the staff (whole pixels): %s" % past)
	check(is_equal_approx(past.y, StaffLook.HAMMER_HALF_LONG), "with its bottom end, below the staff: %s" % past)
	var material := look.hammer_node().material as ShaderMaterial
	check_equal(material.get_shader_parameter(&"hammer_down"), Vector2(1.0, 0.0), "its smush keeps that end")


func test_a_hammer_binds_every_infusion_of_its_spell() -> void:
	# The owner, 2026-11-08: "I would like this for the hammer as well" (a beam shows each of its
	# infusions). Its shader is handed every one, in slot order (`StaffPoses.staff_infusions`).
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	var fire := Color(0.878, 0.349, 0.184, 1.0 / 255.0)
	var frost := Color(0.31, 0.839, 0.863, 2.0 / 255.0)
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.0, &"", Color(fire.r, fire.g, fire.b), 0.0, Vector2.INF, 1.0, 1.0, PackedColorArray([fire, frost])]
	_world.run(1, false)
	var material := look.hammer_node().material as ShaderMaterial
	check_equal(material.get_shader_parameter(&"hammer_infusion_count"), 2, "both infusions")
	var given: PackedColorArray = material.get_shader_parameter(&"hammer_infusions")
	check(given.size() == 2 and given[0].is_equal_approx(fire) and given[1].is_equal_approx(frost), "in slot order: %s" % [given])
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.0, &"", Color.WHITE, 0.0, Vector2.INF, 1.0, 1.0]
	_world.run(1, false)
	check_equal(material.get_shader_parameter(&"hammer_infusion_count"), 0, "a plain slam's: none, its bands in its ramp's colour")
	var code: String = FileAccess.get_file_as_string("res://core/projectiles/staff_hammer.gdshader")
	check(code.contains("uniform vec4 hammer_infusions[%d];" % StaffLook.HAMMER_INFUSIONS_MOST), "the shader holds as many as StaffLook hands it")


func test_a_bigger_spell_draws_a_bigger_hammer() -> void:
	# A bigger card grows the slam's spell (its radius_mult), and the hammer with it, with
	# no most; the look knows nothing of the slam's own numbers.
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.0, &"", Color.WHITE, 0.0, Vector2.INF, 1.0, 1.6]
	_world.run(1, false)
	check(is_equal_approx(look.hammer_size(), 1.6), "grown 1.6 times, it is drawn 1.6 times as big: %f" % look.hammer_size())
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.0, &"", Color.WHITE, 0.0, Vector2.INF, 1.0, 10.0]
	_world.run(1, false)
	check(is_equal_approx(look.hammer_size(), 10.0), "no most (the owner, 2026-11-08: \"remove the cap\"): %f" % look.hammer_size())
	check(is_equal_approx(look.hammer_extent(), 10.0), "its square grown with it, so it is never cut off: %f" % look.hammer_extent())
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.0, &"", Color.WHITE, 0.0, Vector2.INF, 1.0, 0.25]
	_world.run(1, false)
	check(is_equal_approx(look.hammer_size(), 1.0), "never smaller than a slam's")


func test_a_pose_stretches_the_body_and_shows_its_mood() -> void:
	var body := _wizard()
	var look: StaffLook = WizardFixture.look(body)
	var sprite := body.get_node(^"Sprite") as Sprite2D
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	_world.run(1, false)
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.0, 0.25, &"angry"]
	_world.run(1, false)
	# The stretch is the sprite's scale without its art's detail (a 2x head is drawn at half: ArtDetail).
	var stretch: Vector2 = sprite.scale * float(ArtDetail.of(sprite.texture))
	check(stretch.x > 1.2 and stretch.y < 0.85, "longer along the aim, thinner across: %s" % stretch)
	var face: Face = null
	for child in body.get_children():
		if child is Face:
			face = child as Face
	check(face != null and face.mood() == Face.Mood.ANGRY, "the face shows the pose's mood")
	_world.fake.staff_poses.erase(body.id)
	_world.run(1, false)
	check_equal(sprite.scale, ArtDetail.draw_scale(sprite.texture), "its scale back after")


func test_an_infused_glow_takes_the_infusions_colour() -> void:
	var body := _wizard()
	var sprite := body.get_node(^"Sprite") as Sprite2D
	_world.input.send_virtual_aim(0, Vector2.RIGHT)
	_world.fake.staff_poses[body.id] = [Vector2.RIGHT, Vector3.ZERO, 0.8, 0.0, &"", Color("e0592f")]
	_world.run(1, false)
	var material := sprite.material as ShaderMaterial
	check(material != null and (material.get_shader_parameter(&"glow_color") as Color).is_equal_approx(Color("e0592f")), "a fire charge glows fire")


## ART4 part 3: the aim reticle is a chevron at the art's detail, turning by whole steps
## (RETICLE_WAYS) to the nearest way to the aim, its Outline round it, open at its back.
func test_the_reticle_is_a_chevron_at_the_arts_detail() -> void:
	var right: PixelShape = StaffLook.reticle_shape(Vector2.RIGHT)
	var down: PixelShape = StaffLook.reticle_shape(Vector2.DOWN)
	check(right != down, "a chevron a way")
	check(StaffLook.reticle_shape(Vector2(1.0, 0.05).normalized()) == right, "a nearly level aim draws the level one")
	check(right.height > right.width and down.width > down.height, "its arms spread across its way")
	var middle: int = right.height / 2
	check_equal(right.tone_at(1, middle), -1, "open at its back (a chevron, not a triangle)")
	var filled: int = 0
	for y in right.height:
		for x in right.width:
			filled += 1 if right.tone_at(x, y) > PixelShape.OUTLINE else 0
	check(filled > 8, "its arms drawn (%d art pixels)" % filled)
