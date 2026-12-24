extends "res://tests/support/suite.gd"
## The face (living staffs H2, docs/milestones/M2-living-staffs.md, "The face layers"): the mood
## and the look pick the right frames of the eye and brow sheets; down, a windup, a hit and
## `show_mood` win over the resting mood in that order; the layers trail the body and pop on a
## cast, and a teleport is not trailed; blinks come at each style's pace; glances and raised
## brows only while idle, and never on a stray; a glance on purpose (`glance`, the AI's call); a
## face of its own (`FaceArt`, boss plan OB9): its sheets at their frame size, its row, a phase's row
## and back to its scene's.
const ActorFixture := preload("res://tests/gameplay/actor/actor_fixture.gd")


## A scripted controller that is winding up a cast while `winding` is on.
class Winding:
	extends ActorFixture.Scripted
	var winding: bool = false

	func is_telegraphing() -> bool:
		return winding


var _world: ActorFixture


func before_each() -> void:
	_world = ActorFixture.new(root)


func after_each() -> void:
	_world.free_all()


## An actor wearing a face of `style` and `resting`, driven by `controller` (a Scripted by
## default), with a caster when `caster` is on.
func _wearer(style: Face.Style, resting: Face.Mood = Face.Mood.NEUTRAL, controller: ActorController = null, caster: bool = false) -> Actor:
	var body := Actor.new()
	if caster:
		var cast := Caster.new()
		cast.start_cards = [[&"bolt"]]
		body.add_child(cast)
	body.add_child(controller if controller != null else ActorFixture.Scripted.new())
	var face := Face.new()
	face.name = "Face"
	face.style = style
	face.resting_mood = resting
	body.add_child(face)
	return _world.add(body, Vector2(100.0, 100.0))


## A sheet `columns` × `rows` frames of `frame` pixels (a plain colour: only its size matters).
func _sheet(frame: Vector2i, columns: int, rows: int) -> Texture2D:
	var image := Image.create(frame.x * columns, frame.y * rows, false, Image.FORMAT_RGBA8)
	image.fill(Color("f4f1ea"))
	return ImageTexture.create_from_image(image)


func _face(body: Actor) -> Face:
	return body.get_node(^"Face") as Face


## Steps until `seconds` have passed.
func _run(seconds: float) -> void:
	_world.run(roundi(seconds / ActorFixture.STEP))


func test_the_look_picks_the_eye_column_and_the_style_its_row() -> void:
	var body := _wearer(Face.Style.STERN)
	var controller := body.controller as ActorFixture.Scripted
	var cases: Array = [[Vector2.RIGHT, 5], [Vector2(-1.0, -1.0).normalized(), 0], [Vector2(0.2, 0.98).normalized(), 7], [Vector2.UP, 1]]
	for case: Array in cases:
		controller.aim = case[0]
		_world.run(1)
		var face := _face(body)
		if face.is_shut():
			_world.run(4)
		check_equal(face.eyes_frame(), Vector2i(case[1], Face.Style.STERN), "aiming %s" % str(case[0]))


## The performance pass (2026-11-21): the eyes and the brows are drawn from one texture, the two
## shared sheets copied onto one page, so a face's two layers are one draw call.
func test_a_faces_two_layers_are_drawn_from_one_page_of_the_sheets_own_pixels() -> void:
	var face := _face(_wearer(Face.Style.STERN))
	var layers: Array[AtlasTexture] = []
	for child in face.get_children():
		if child is Sprite2D:
			layers.append((child as Sprite2D).texture as AtlasTexture)
	check_equal(layers.size(), 2, "two layers, each a region of a page")
	if layers.size() != 2 or layers[0] == null or layers[1] == null:
		return
	check(layers[0].atlas == layers[1].atlas, "both on one page")
	var page: Image = Face.shared_page()
	for pair: Array in [[layers[0], Face.EYES_SHEET], [layers[1], Face.BROWS_SHEET]]:
		var region: AtlasTexture = pair[0]
		var sheet: Image = (pair[1] as Texture2D).get_image()
		sheet.convert(Image.FORMAT_RGBA8)
		check_equal(region.get_size(), Vector2(sheet.get_size()), "the region its sheet's size")
		check(page.get_region(Rect2i(region.region)).get_data() == sheet.get_data(), "the region its sheet's own pixels")


## The shared sheets are drawn at 2x detail (ART1): frames of 32x16 art pixels, 16x8 world units,
## ten eye columns and a row a style, five brow columns and two rows.
func test_the_shared_sheets_are_drawn_at_2x() -> void:
	for sheet: Texture2D in [Face.EYES_SHEET, Face.BROWS_SHEET]:
		check_equal(ArtDetail.of(sheet), 2, "%s: at 2x detail" % sheet.resource_path)
	check_equal(Vector2(Face.FRAME) / float(ArtDetail.DETAIL), Vector2(16.0, 8.0), "a frame is 16x8 world units")
	check_equal(Face.EYES_SHEET.get_size(), Vector2(Face.FRAME.x * 10, Face.FRAME.y * Face.Style.size()), "ten eye columns, a row a style")
	check_equal(Face.BROWS_SHEET.get_size(), Vector2(Face.FRAME.x * Face.Mood.size(), Face.FRAME.y * 2), "a brow column a mood, two rows")


## Regression (ART1's review): the shared page is a texture of its own, with no `@2x` name, so its
## regions are marked with their sheets' detail and a face on it is drawn at half size, 16x8 a frame.
func test_a_face_on_the_shared_page_is_drawn_at_its_sheets_detail() -> void:
	var shared: Array[Texture2D] = Face.shared_sheets()
	check_equal(ArtDetail.of(shared[0]), ArtDetail.of(Face.EYES_SHEET), "the eyes' region keeps their detail")
	check_equal(ArtDetail.of(shared[1]), ArtDetail.of(Face.BROWS_SHEET), "the brows' region keeps theirs")
	var face := _face(_wearer(Face.Style.STERN))
	for child in face.get_children():
		if child is Sprite2D:
			var layer := child as Sprite2D
			check_equal(layer.scale, Vector2(0.5, 0.5), "%s drawn at half its art's pixels" % layer.name)


func test_the_resting_mood_shows_and_neutral_is_the_personalitys() -> void:
	var sergeant := _wearer(Face.Style.STERN, Face.Mood.ANGRY)
	var optimist := _wearer(Face.Style.CHEER)
	_world.run(1)
	check_equal(_face(sergeant).brows_frame(), Vector2i(Face.Mood.ANGRY, 0), "the Sergeant rests angry")
	check_equal(_face(optimist).brows_frame(), Vector2i(Face.Mood.NEUTRAL, 0), "the Optimist rests neutral")


func test_a_one_eyed_stray_uses_the_single_brow_row_and_its_glow() -> void:
	var body := Actor.new()
	body.add_child(ActorFixture.Scripted.new())
	var face := Face.new()
	face.name = "Face"
	face.style = Face.Style.STRAY_ONE
	face.resting_mood = Face.Mood.ANGRY
	face.glow = Color(1.0, 0.64, 0.24)
	body.add_child(face)
	_world.add(body, Vector2.ZERO)
	_world.run(1)
	check_equal(face.brows_frame(), Vector2i(Face.Mood.ANGRY, 1), "one brow")
	check_equal(face.eyes_frame().y, int(Face.Style.STRAY_ONE), "one eye")
	check_equal((face.get_child(0) as Sprite2D).modulate, face.glow, "the eyes glow in the element colour")


func test_down_beats_a_windup_beats_a_shown_mood_beats_the_rest() -> void:
	var controller := Winding.new()
	var body := _wearer(Face.Style.STRAY, Face.Mood.ANGRY, controller)
	var face := _face(body)
	face.show_mood(Face.Mood.RAISED, 1.0)
	_world.run(1)
	check_equal(face.mood(), Face.Mood.RAISED, "a shown mood")
	controller.winding = true
	_world.run(1)
	check_equal(face.mood(), Face.Mood.FURIOUS, "a windup is furious, over a shown mood")
	body.set_down(true)
	_world.run(1)
	check_equal(face.mood(), Face.Mood.WORRIED, "down is worried")
	check(face.is_shut(), "down shuts the eyes")
	check_equal(face.eyes_frame().x, Face.BLINK_COLUMN, "shut eyes show the blink frame")
	body.set_down(false)
	controller.winding = false
	_run(1.5)
	check_equal(face.mood(), Face.Mood.ANGRY, "the shown mood ran out: back to resting")


func test_a_glance_looks_that_way_with_raised_brows_for_its_time() -> void:
	var body := _wearer(Face.Style.STRAY, Face.Mood.ANGRY)
	var controller := body.controller as ActorFixture.Scripted
	controller.aim = Vector2.RIGHT
	var face := _face(body)
	_world.run(1)
	face.glance(Vector2(0.0, -30.0), 0.5)
	_world.run(1)
	check(face.is_calling(), "a glance on purpose")
	check_equal(face.look(), Vector2i(0, -1), "it looks up, the way given, not along the aim")
	check_equal(face.mood(), Face.Mood.RAISED, "with its brows raised")
	if not face.is_shut():
		check_equal(face.eyes_frame().x, 1, "the eye frame looks up")
	_run(0.6)
	check(not face.is_calling(), "for its time only")
	check_equal(face.look(), Vector2i(1, 0), "then back along the aim")
	check_equal(face.mood(), Face.Mood.ANGRY, "and back to resting")


func test_a_hit_shows_worried_for_a_moment() -> void:
	var body := _wearer(Face.Style.CHEER)
	var face := _face(body)
	body.damaged.emit(0, 5, &"")
	_world.run(1)
	check_equal(face.mood(), Face.Mood.WORRIED, "a hit is worried")
	_run(Face.HURT_TIME + 0.25)
	check_equal(face.mood(), Face.Mood.NEUTRAL, "and then it passes")


func test_the_layers_trail_the_body_and_settle() -> void:
	var body := _wearer(Face.Style.CHEER)
	var face := _face(body)
	_world.run(1)
	check_equal(face.eye_offset(), Vector2.ZERO, "at rest the eyes sit on the anchor")
	# The body hops up 6 px: the eyes are left behind (below it), the brows further behind.
	face.body_offset = Vector2(0.0, -6.0)
	_world.run(1)
	check(face.eye_offset().y > 0.0, "the eyes trail the hop (got %s)" % str(face.eye_offset()))
	check(face.eye_offset().y <= Face.MAX_LAG, "by at most MAX_LAG")
	check(face.brow_offset().y > 0.0, "the brows trail the eyes (got %s)" % str(face.brow_offset()))
	_run(1.0)
	check_equal(face.eye_offset(), Vector2.ZERO, "the eyes settle")
	check_equal(face.brow_offset(), Vector2.ZERO, "the brows settle")


func test_a_teleport_is_not_trailed() -> void:
	var body := _wearer(Face.Style.CHEER)
	var face := _face(body)
	_world.run(1)
	body.position += Vector2(80.0, 0.0)
	_world.run(1)
	check_equal(face.eye_offset(), Vector2.ZERO, "a long jump snaps the face along")


func test_a_cast_pops_the_eyes_and_more_the_brows() -> void:
	var body := _wearer(Face.Style.CHEER, Face.Mood.NEUTRAL, null, true)
	var face := _face(body)
	_world.run(1)
	body.caster.cast_done.emit(0, body.global_position, Vector2.RIGHT)
	_world.run(1)
	check_equal(face.eye_offset().y, -Face.POP_EYES, "the eyes pop up")
	check_equal(face.brow_offset().y, -Face.POP_BROWS, "the brows pop up further")
	_run(Face.POP_TIME + 0.1)
	check_equal(face.eye_offset(), Vector2.ZERO, "and come back")


## Blinks (and their total shut time) over a minute.
func _blinks(style: Face.Style) -> Vector2:
	var face := _face(_wearer(style))
	var count: int = 0
	var shut: float = 0.0
	var was_shut: bool = false
	for i in roundi(60.0 / ActorFixture.STEP):
		_world.run(1)
		if face.is_shut():
			shut += ActorFixture.STEP
			if not was_shut:
				count += 1
		was_shut = face.is_shut()
	return Vector2(count, shut)


func test_each_style_blinks_at_its_own_pace() -> void:
	var sergeant: Vector2 = _blinks(Face.Style.STERN)
	var dozer: Vector2 = _blinks(Face.Style.SLEEPY)
	# About 60 s / 4.0 s and 60 s / 2.4 s.
	check(sergeant.x >= 10.0 and sergeant.x <= 21.0, "the Sergeant blinks about every 4 s (got %d)" % int(sergeant.x))
	check(dozer.x >= 18.0 and dozer.x <= 34.0, "the Dozer about every 2.4 s (got %d)" % int(dozer.x))
	check(dozer.y > sergeant.y * 3.0, "the Dozer's eyes are shut much longer (%.2f s, %.2f s)" % [dozer.y, sergeant.y])


func test_glances_and_raised_brows_only_while_idle_and_never_on_a_stray() -> void:
	var walker := _wearer(Face.Style.EAGER)
	(walker.controller as ActorFixture.Scripted).move = Vector2.RIGHT
	var stander := _wearer(Face.Style.EAGER)
	var stray := _wearer(Face.Style.STRAY, Face.Mood.ANGRY)
	var glances: Array[int] = [0, 0, 0]
	var raises: Array[int] = [0, 0, 0]
	var bodies: Array[Actor] = [walker, stander, stray]
	for i in roundi(30.0 / ActorFixture.STEP):
		_world.run(1)
		for k in bodies.size():
			var face := _face(bodies[k])
			glances[k] += 1 if face.is_glancing() else 0
			raises[k] += 1 if face.mood() == Face.Mood.RAISED else 0
	check(glances[1] > 0 and raises[1] > 0, "a standing Show-off glances and raises a brow")
	check(glances[0] == 0 and raises[0] == 0, "a moving one does neither")
	check(glances[2] == 0 and raises[2] == 0, "a stray does neither")


func test_a_face_of_its_own_draws_its_art_and_a_phase_its_row() -> void:
	var art := FaceArt.new()
	art.frame = Vector2i(24, 8)
	art.eyes = _sheet(art.frame, 10, 2)
	art.brows = _sheet(art.frame, 5, 2)
	art.eyes_origin = Vector2(1.0, 0.0)
	art.brows_origin = Vector2(1.0, 6.0)
	var body := Actor.new()
	var controller := ActorFixture.Scripted.new()
	body.add_child(controller)
	var face := Face.new()
	face.name = "Face"
	face.style = Face.Style.STERN
	face.resting_mood = Face.Mood.ANGRY
	face.art = art
	face.anchor = Vector2(-10.0, -37.0)
	body.add_child(face)
	_world.add(body, Vector2(100.0, 100.0))
	controller.aim = Vector2.RIGHT
	_world.run(1)
	if face.is_shut():
		_world.run(10)
	var eyes := face.get_child(0) as Sprite2D
	var brows := face.get_child(1) as Sprite2D
	check(eyes.texture == art.eyes and brows.texture == art.brows, "its own sheets, not the shared ones")
	check_equal(Vector2i(eyes.hframes, eyes.vframes), Vector2i(10, 2), "the eyes cut at its frame size")
	check_equal(Vector2i(brows.hframes, brows.vframes), Vector2i(5, 2), "and the brows")
	check_equal(eyes.offset, -art.eyes_origin, "its eyes' origin")
	check_equal(brows.offset, -art.brows_origin, "its brows' origin")
	check_equal(face.eyes_frame(), Vector2i(5, 0), "its first row, whatever its style (looking right)")
	check_equal(face.brows_frame(), Vector2i(Face.Mood.ANGRY, 0), "its brows' first row")
	face.restyle(-1, Color(0.0, 0.0, 0.0, 0.0), 1)
	_world.run(1)
	if face.is_shut():
		_world.run(10)
	check_equal(face.eyes_frame(), Vector2i(5, 1), "a phase shows its second row")
	check_equal(face.brows_frame(), Vector2i(Face.Mood.ANGRY, 1), "the brows too")
	check_equal(face.style, Face.Style.STERN, "its style, its habits, kept")
	face.restyle(-1, Color(0.0, 0.0, 0.0, 0.0), 7)
	_world.run(1)
	if face.is_shut():
		_world.run(10)
	check_equal(face.eyes_frame().y, 1, "a row past the sheet shows its last")
	face.restyle(Face.Style.CHEER, Color.RED, 0)
	face.unstyle()
	_world.run(1)
	check_equal(face.art_row, 0, "back to its scene's row")
	check_equal(face.style, Face.Style.STERN, "and style")
	check_equal(eyes.modulate, Color.WHITE, "and glow")


## A wind-up told by the body's look (`winding_told`, which asked its AI this frame: `CreatureLook`)
## is shown for that step and forgotten; untold, the face asks its controller (performance,
## 2026-11-28).
func test_a_told_windup_is_shown_once_then_the_controller_is_asked() -> void:
	var controller := Winding.new()
	var body := _wearer(Face.Style.STRAY, Face.Mood.ANGRY, controller)
	var face := _face(body)
	_world.run(1)
	face.winding_told = 1
	face.step(1.0 / 60.0)
	check_equal(face.brows_frame().x, int(Face.Mood.FURIOUS), "told, it is furious")
	check_equal(face.winding_told, -1, "and forgets it")
	face.step(1.0 / 60.0)
	check_equal(face.brows_frame().x, int(Face.Mood.ANGRY), "untold, it asks the controller: not winding")
	controller.winding = true
	face.winding_told = 0
	face.step(1.0 / 60.0)
	check_equal(face.brows_frame().x, int(Face.Mood.ANGRY), "told it is not, it is not")
	face.step(1.0 / 60.0)
	check_equal(face.brows_frame().x, int(Face.Mood.FURIOUS), "then it asks, and it is")


## A face's habits are seeded by its body's key (`Actors.key_of`), never its instance id: the same
## body in another world (a run played again) blinks at the same moments, and the body beside it at
## others, so face screenshots are the same every run.
func _blink_steps(world: ActorFixture) -> Array:
	var made: Array[Actor] = []
	for i in 2:
		var body := Actor.new()
		body.add_child(ActorFixture.Scripted.new())
		var face := Face.new()
		face.name = "Face"
		face.style = Face.Style.EAGER
		body.add_child(face)
		made.append(world.add(body, Vector2(100.0 + 40.0 * i, 100.0)))
	var shut: Array = [[], []]
	for n in roundi(12.0 / ActorFixture.STEP):
		world.run(1)
		for i in 2:
			if _face(made[i]).is_shut():
				shut[i].append(n)
	return shut


func test_a_face_blinks_by_its_bodys_key_the_same_every_run() -> void:
	var first: Array = _blink_steps(_world)
	_world.free_all()
	_world = ActorFixture.new(root)
	var again: Array = _blink_steps(_world)
	check(not (first[0] as Array).is_empty(), "it blinks")
	check_equal(again, first, "the same bodies blink at the same steps in a world made again")
	check(first[0] != first[1], "two bodies blink apart")


## The players' looks: the eyes narrow about their middle as their look asks, a blink eases where asked,
## and a face whose look asks for neither is drawn as its sheets are.
func test_lids_close_the_eyes_about_their_middle_and_blinks_ease() -> void:
	var body := _wearer(Face.Style.STERN)
	var face := _face(body)
	var eyes := face._eyes
	_world.run(2)
	var full: float = eyes.scale.y
	var at: Vector2 = face.eye_offset()
	_run(4.0)
	check_equal(eyes.scale.y, full, "asked for nothing it is drawn whole, blinks and all")
	face.lids = 0.5
	while face.is_shut():
		_world.run(1)
	_world.run(1)
	check(is_equal_approx(eyes.scale.y, full * 0.5), "half shut")
	check(face.eye_offset().distance_to(at) < 0.01, "about their middle")
	face.lids = 0.0
	_world.run(1)
	check(eyes.scale.y >= full * Face.LID_LEAST - 0.001, "never thinner than a slit")
	face.lids = 1.0
	face.eased_blinks = true
	var between: bool = false
	for i in 1200:
		body.step(1.0 / 60.0)
		between = between or (eyes.scale.y < full * 0.99)
	check(between, "a blink closes and opens on the way")
