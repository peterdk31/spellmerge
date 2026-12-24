extends "res://tests/support/suite.gd"
## Death remnants (boss plan OB8, gameplay/feel/remnants.gd): a dead layered body's parts
## (`BodyPart`s under its `Sprite`) are copied as they were drawn and fly apart from its middle, up
## and down to the floor at its feet, each as far as its `fling`; they bounce, lie, fade and go; a
## new room clears them; the pool never grows. Through Feel's `enemy_died`, a layered body leaves
## a remnant and breaks each part into a share of its motes, a body of one sprite breaks as before.
## Bodies made here (decision 28).
const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const RemnantsScript := preload("res://gameplay/feel/remnants.gd")
const FadeLookScript := preload("res://gameplay/feel/fade_look.gd")
const BodyDissolveScript := preload("res://gameplay/feel/body_dissolve.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")

const STEP: float = 1.0 / 60.0


func _art(size: Vector2i) -> Texture2D:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color("b27a4a"))
	return ImageTexture.create_from_image(image)


## A body at `at` (its feet) whose `Sprite` holds a head with a handle on it (a layered body), or,
## not `layered`, shows one sprite of art.
func _body(at: Vector2, layered: bool = true) -> Node2D:
	var body := own(Node2D.new()) as Node2D
	Actor.set_local_place_of(body, at)
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	body.add_child(sprite)
	if layered:
		var head := BodyPart.new()
		head.name = "Head"
		head.texture = _art(Vector2i(24, 8))
		head.position = Vector2(0.0, -4.0)
		head.fling = 2.0
		sprite.add_child(head)
		var handle := BodyPart.new()
		handle.name = "Handle"
		handle.texture = _art(Vector2i(4, 16))
		handle.position = Vector2(0.0, -6.0)
		handle.offset = Vector2(0.0, -8.0)
		handle.rotation = 0.3
		handle.fling = 0.5
		head.add_child(handle)
	else:
		sprite.texture = _art(Vector2i(16, 16))
		sprite.position = Vector2(0.0, -8.0)
	root.add_child(body)
	return body


func _remnants() -> RemnantsScript:
	var remnants: RemnantsScript = own(RemnantsScript.new()) as RemnantsScript
	root.add_child(remnants)
	return remnants


func test_the_parts_fly_apart_land_lie_and_fade() -> void:
	var remnants := _remnants()
	var body := _body(Vector2(200.0, 100.0))
	var head := body.get_node("Sprite/Head") as BodyPart
	var handle := body.get_node("Sprite/Head/Handle") as BodyPart
	check(remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(200.0, 88.0), 100.0), "a layered body leaves a remnant")
	check_equal(remnants.count(), 2, "a piece a part")
	var head_piece: Sprite2D = remnants.piece(0)
	var handle_piece: Sprite2D = remnants.piece(1)
	check(head_piece.texture == head.texture and handle_piece.texture == handle.texture, "each its part's art")
	check(head_piece.global_position.is_equal_approx(head.global_position), "where it was drawn")
	check(is_equal_approx(handle_piece.rotation, handle.global_rotation) and handle_piece.offset == handle.offset, "turned as it was, its art placed alike")
	check(head_piece.z_index == RemnantsScript.FLY_Z and handle_piece.z_index == RemnantsScript.FLY_Z, "flying over the bodies")
	body.free()
	check(is_equal_approx(remnants.height_of(0), 4.0) and is_equal_approx(remnants.height_of(1), 10.0), "each starts at its height over the feet")
	var highest: float = 0.0
	var steps: int = 0
	while not (remnants.is_lying(0) and remnants.is_lying(1)) and steps < 600:
		remnants.step(STEP)
		highest = maxf(highest, remnants.height_of(0))
		steps += 1
	check(highest > 20.0, "the head flew up (%.1f px)" % highest)
	check(remnants.is_lying(0) and remnants.is_lying(1), "both landed")
	check(is_zero_approx(remnants.height_of(0)) and is_zero_approx(remnants.height_of(1)), "on the floor")
	check(head_piece.global_position.is_equal_approx(remnants.ground_of(0).round()), "drawn where it lies")
	var feet := Vector2(200.0, 100.0)
	check(remnants.ground_of(0).distance_to(feet) > remnants.ground_of(1).distance_to(feet), "the head (fling 2) farther than the handle (0.5)")
	check(remnants.ground_of(0).y > feet.y, "the head out from the middle, below it (%s)" % remnants.ground_of(0))
	check(remnants.ground_of(0).distance_to(feet) < 160.0, "not far off (%s)" % remnants.ground_of(0))
	check_equal(head_piece.z_index, RemnantsScript.LIE_Z, "lying on the floor, under the bodies")
	remnants.step(RemnantsScript.LIE + RemnantsScript.FADE * 0.5)
	check(head_piece.modulate.a < 1.0 and head_piece.visible, "fading")
	remnants.step(RemnantsScript.FADE)
	check_equal(remnants.count(), 0, "then gone")


## A part its partner takes up (`BodyPart.taken_up`) is left only by the last of them.
func test_a_part_a_partner_takes_up_is_not_left() -> void:
	var remnants := _remnants()
	var body := _body(Vector2(200.0, 100.0))
	var sprite := body.get_node("Sprite") as Sprite2D
	(body.get_node("Sprite/Head") as BodyPart).taken_up = true
	remnants.leave(sprite, Vector2(200.0, 88.0), 100.0, Transform2D.IDENTITY, null, true)
	check_equal(remnants.count(), 1, "while partners stand, only the part nobody takes up is left")
	remnants.leave(sprite, Vector2(200.0, 88.0), 100.0)
	check_equal(remnants.count(), 3, "falling last, it leaves both")


func test_a_body_of_one_sprite_leaves_none_and_a_room_clears_them() -> void:
	var remnants := _remnants()
	var plain := _body(Vector2(100.0, 100.0), false)
	check(not remnants.leave(plain.get_node("Sprite") as Sprite2D, Vector2(100.0, 92.0), 100.0), "no parts: no remnant")
	check_equal(remnants.count(), 0, "nothing left")
	for i in RemnantsScript.MOST:
		var body := _body(Vector2(10.0 * i, 50.0))
		remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(10.0 * i, 40.0), 50.0)
		body.free()
	check_equal(remnants.count(), RemnantsScript.MOST, "the pool fills")
	check_equal(remnants.get_child_count(), RemnantsScript.MOST, "and never grows")
	# Full: the oldest pieces give way, fresh (flying, whole).
	# Still showing (flying or lying), so the pool is full when the next body dies.
	remnants.step(0.5)
	var last := _body(Vector2(5000.0, 50.0))
	remnants.leave(last.get_node("Sprite") as Sprite2D, Vector2(5000.0, 40.0), 50.0)
	last.free()
	check_equal(remnants.count(), RemnantsScript.MOST, "still full, never more")
	var fresh: int = 0
	for i in remnants.count():
		var piece: Sprite2D = remnants.piece(i)
		if not remnants.is_lying(i) and piece.global_position.distance_to(Vector2(5000.0, 46.0)) < 12.0:
			fresh += 1
			check(piece.modulate.a == 1.0 and piece.z_index == RemnantsScript.FLY_Z and piece.visible, "a fresh piece is whole and flying")
	check_equal(fresh, 2, "the new body's two pieces took the oldest places")
	remnants.clear()
	check_equal(remnants.count(), 0, "a new room clears them")


## A body of one sprite whose look says it breaks (`CreatureLook.BREAKS`): bands of its own picture,
## which cover it all, each from where it was drawn.
func test_a_body_of_one_sprite_breaks_across() -> void:
	var remnants := _remnants()
	var plain := _body(Vector2(100.0, 100.0), false)
	var sprite := plain.get_node("Sprite") as Sprite2D
	remnants.leave_pieces(sprite, 3, Vector2(100.0, 92.0), 100.0)
	check_equal(remnants.count(), 3, "three pieces")
	var from: float = 0.0
	for i in 3:
		var piece: Sprite2D = remnants.piece(i)
		check(piece.texture == sprite.texture and piece.region_enabled, "piece %d: its art" % i)
		check(is_equal_approx(piece.region_rect.position.y, from) and piece.region_rect.size.y > 2.0 and piece.region_rect.size.x == 16.0, "piece %d: from where the last ended (%s)" % [i, piece.region_rect])
		check(is_equal_approx(piece.global_position.y, 84.0 + from + piece.region_rect.size.y * 0.5) and is_equal_approx(piece.global_position.x, 100.0), "piece %d: where it was drawn (%s)" % [i, piece.global_position])
		from = piece.region_rect.end.y
	check(is_equal_approx(from, 16.0), "all of the picture")
	remnants.clear()
	remnants.leave_pieces(sprite, 0, Vector2(100.0, 92.0), 100.0)
	check_equal(remnants.count(), 0, "none asked for: none")


func test_the_pieces_are_drawn_in_the_parts_order() -> void:
	var remnants := _remnants()
	var body := _body(Vector2(200.0, 100.0))
	var handle := body.get_node("Sprite/Head/Handle") as BodyPart
	handle.show_behind_parent = true
	remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(200.0, 88.0), 100.0)
	var head_piece: Sprite2D = null
	var handle_piece: Sprite2D = null
	for i in remnants.count():
		if remnants.piece(i).texture == handle.texture:
			handle_piece = remnants.piece(i)
		else:
			head_piece = remnants.piece(i)
	check(handle_piece != null and head_piece != null, "both left")
	check(handle_piece.get_index() < head_piece.get_index(), "the part behind its parent is drawn under it")
	body.free()


func test_feel_leaves_a_layered_body_s_remnant_when_it_dies() -> void:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var bus: EventsScript = own(EventsScript.new()) as EventsScript
	var feel: FeelScript = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = bus
	feel.registry = registry
	feel.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	feel.projectiles = own(ProjectilesScript.new()) as ProjectilesScript
	feel.drive_engine = false
	feel.preset = preset
	root.add_child(feel)
	var motes: MotesScript = feel.motes()
	var body := _body(Vector2(150.0, 120.0))
	var before: int = motes.next_row()
	bus.enemy_died.emit(0, body, Vector2(150.0, 120.0), -1)
	check_equal(feel.remnants().count(), 2, "its parts fly apart")
	check(feel.spectacle().broken_from() == (body.get_node("Sprite/Head/Handle") as BodyPart).texture, "each part broke into motes, the last its handle")
	check(motes.next_row() > before, "motes shed")
	body.free()
	var plain := _body(Vector2(250.0, 120.0), false)
	bus.enemy_died.emit(0, plain, Vector2(250.0, 120.0), -1)
	check_equal(feel.remnants().count(), 2, "a body of one sprite leaves no remnant")
	check(feel.spectacle().broken_from() == (plain.get_node("Sprite") as Sprite2D).texture, "it breaks as before")
	plain.free()
	bus.room_entered.emit(&"arena_01", 0)
	check_equal(feel.remnants().count(), 0, "a new room clears the remnant")
	# Killed mid-squash, its Sprite showing a strip of its own (a hurt pose): still layered, and its
	# pieces fly at its rest scale.
	var squashed := _body(Vector2(300.0, 120.0))
	(squashed.get_node("Sprite") as Sprite2D).texture = _art(Vector2i(8, 8))
	bus.damage_dealt.emit(0, squashed, 1, Vector2.ZERO)
	feel.step(STEP)
	check((squashed.get_node("Sprite") as Sprite2D).scale != Vector2.ONE, "squashed when it is killed")
	bus.enemy_died.emit(0, squashed, Vector2(300.0, 120.0), -1)
	check_equal(feel.remnants().count(), 2, "a layered body leaves its remnant whatever its Sprite shows")
	for i in feel.remnants().count():
		check(feel.remnants().piece(i).scale.is_equal_approx(Vector2.ONE), "piece %d at the rest scale (%s)" % [i, feel.remnants().piece(i).scale])
	squashed.free()
	# Killed half-way through a vanish: its pieces go on coming apart from there.
	bus.room_entered.emit(&"arena_01", 0)
	var fading := _body(Vector2(350.0, 120.0))
	var drawn := FadeLookScript.Fading.new()
	drawn.dissolve.show(Vector2(350.0, 120.0), 0.5, 0.0, Color.WHITE)
	feel._fade_look._drawn[fading.get_instance_id()] = drawn
	bus.enemy_died.emit(0, fading, Vector2(350.0, 120.0), -1)
	check_equal(feel.remnants().count(), 2, "it leaves its pieces")
	for i in feel.remnants().count():
		var paint := feel.remnants().piece(i).material as ShaderMaterial
		check(paint != null and paint.get_shader_parameter(&"gone") == 0.5, "piece %d is as far gone as its body was" % i)
	fading.free()


## The pieces of a body killed as it came apart begin as they were drawn, and go on till nothing is left;
## the next body's, in the same slots, are whole.
func test_the_pieces_of_a_fading_body_go_on_coming_apart() -> void:
	var remnants: RemnantsScript = _remnants()
	var body: Node2D = _body(Vector2(200.0, 100.0))
	var dissolve := BodyDissolveScript.new()
	dissolve.show(Vector2(200.0, 100.0), 0.4, 0.0, Color.WHITE)
	remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(200.0, 88.0), 100.0, Transform2D.IDENTITY, dissolve.material)
	var paint := remnants.piece(0).material as ShaderMaterial
	check(paint != null and paint != dissolve.material, "a paint of its own")
	check_equal(paint.get_shader_parameter(&"feet"), Vector2(200.0, 100.0), "eaten where its body was")
	var last: float = 0.4
	var frames: int = 0
	# One that lies already goes on too.
	remnants._lying[0] = 0.0
	while remnants.count() > 0 and frames < 120:
		remnants.step(STEP)
		frames += 1
		if remnants.count() == 2:
			var now: float = paint.get_shader_parameter(&"gone")
			check(now > last and now - last < 0.05, "a little more each frame: %s after %s" % [now, last])
			last = now
	check(last > 0.9 and frames < 40, "gone in the end: %s after %d frames" % [last, frames])
	remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(200.0, 88.0), 100.0)
	for i in 40:
		remnants.step(STEP)
	check(remnants.count() == 2 and remnants.piece(0).material == null, "the next one's pieces are whole")


## A part that leaves something of its own.
class Leaver:
	extends BodyPart

	func depart() -> PartLeaving:
		var going := Leaving.new()
		going.texture = texture
		return going


## What it leaves: over after 3 steps.
class Leaving:
	extends PartLeaving

	var steps: int = 0

	func step(_delta: float) -> bool:
		steps += 1
		return steps < 3


func test_a_part_may_leave_something_of_its_own() -> void:
	var remnants := _remnants()
	var body := _body(Vector2(200.0, 100.0))
	var spirit := Leaver.new()
	spirit.texture = _art(Vector2i(8, 8))
	spirit.position = Vector2(3.0, -20.0)
	spirit.z_index = 7
	body.get_node("Sprite").add_child(spirit)
	var at: Vector2 = spirit.global_position
	remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(200.0, 88.0), 100.0)
	check_equal(remnants.count(), 2, "the other parts fly as ever")
	check_equal(remnants.leaving().size(), 1, "its own goes its own way")
	var going: PartLeaving = remnants.leaving()[0]
	check(going.global_position.is_equal_approx(at), "from where it was drawn")
	check_equal(going.z_index, 7, "at its own height")
	body.free()
	remnants.step(STEP)
	remnants.step(STEP)
	check_equal(remnants.leaving().size(), 1, "till it is over")
	remnants.step(STEP)
	check(remnants.leaving().is_empty() and going.is_queued_for_deletion(), "then it is gone")


func test_a_new_room_clears_what_is_leaving() -> void:
	var remnants := _remnants()
	var body := _body(Vector2(200.0, 100.0))
	var spirit := Leaver.new()
	spirit.texture = _art(Vector2i(8, 8))
	body.get_node("Sprite").add_child(spirit)
	remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(200.0, 88.0), 100.0)
	var going: PartLeaving = remnants.leaving()[0]
	remnants.clear()
	check(remnants.leaving().is_empty() and going.is_queued_for_deletion(), "nothing left behind")


## A run left while a body falls apart: what left it is the remnants' own from the first, so it goes with them.
func test_what_is_leaving_is_freed_with_the_remnants() -> void:
	var remnants := _remnants()
	var body := _body(Vector2(200.0, 100.0))
	var spirit := Leaver.new()
	spirit.texture = _art(Vector2i(8, 8))
	body.get_node("Sprite").add_child(spirit)
	remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(200.0, 88.0), 100.0)
	var going: PartLeaving = remnants.leaving()[0]
	check(going.get_parent() == remnants, "it is theirs before it has taken a step")
	remnants.free()
	check(not is_instance_valid(going), "and freed with them")


func test_a_tinted_piece_comes_to_its_own_colours() -> void:
	var remnants := _remnants()
	var body := _body(Vector2(200.0, 100.0))
	var grey := Color(0.5, 0.5, 0.6)
	(body.get_node("Sprite/Head") as BodyPart).modulate = grey
	remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(200.0, 88.0), 100.0)
	check_equal(remnants.piece(0).modulate, grey, "it starts as it was drawn")
	remnants.step(STEP)
	check(remnants.piece(0).modulate.r < 0.7, "changes a little a frame")
	for i in 60:
		remnants.step(STEP)
	check(remnants.piece(0).modulate.r > 0.98, "and ends in its own colours")


## A body drawn brighter than its dark room (`body_lift.gd`) breaks into pieces as bright, never a frame's drop.
func test_a_lifted_body_s_pieces_start_as_bright() -> void:
	var remnants := _remnants()
	var body := _body(Vector2(200.0, 100.0))
	body.modulate = Color(1.7, 1.7, 1.7)
	remnants.leave(body.get_node("Sprite") as Sprite2D, Vector2(200.0, 88.0), 100.0)
	check_equal(remnants.piece(0).modulate, body.modulate, "as the body was drawn")
	for i in 60:
		remnants.step(STEP)
	check(remnants.piece(0).modulate.r < 1.02, "and comes to the room's own light")
