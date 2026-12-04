extends "res://tests/support/suite.gd"
## Props a black hole swallowed (docs/milestones/black-hole-carrier.md H8, gameplay/feel/swallowed_props.gd):
## a swallowed prop's body art is copied as it was drawn and spirals into the hole's middle smoothly,
## faster as it nears it, smaller and turning a little every frame, fading at its end, then is gone; a body with no
## art leaves nothing; the pool never grows and a new room clears it. Bodies made here.
const SwallowedScript := preload("res://gameplay/feel/swallowed_props.gd")

const STEP: float = 1.0 / 60.0

var _props: SwallowedScript = null


func before_each() -> void:
	_props = own(SwallowedScript.new()) as SwallowedScript
	root.add_child(_props)


func after_each() -> void:
	if is_instance_valid(_props):
		_props.free()


## A prop's body at `at` with art in its `Sprite` (none with `art` false).
func _prop(at: Vector2, art: bool = true) -> Node2D:
	var body := own(Node2D.new()) as Node2D
	body.position = at
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.scale = Vector2(0.5, 0.5)
	if art:
		var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		image.fill(Color("8a5a3a"))
		sprite.texture = ImageTexture.create_from_image(image)
	body.add_child(sprite)
	root.add_child(body)
	return body


func _run(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		_props.step(STEP)


func test_it_falls_into_the_hole_and_is_gone() -> void:
	var crate: Node2D = _prop(Vector2(100.0, 50.0))
	var middle := Vector2(140.0, 50.0)
	_props.on_swallowed(0, crate, middle, 30.0, 1, 2)
	check_equal(_props.count(), 1, "one falling in")
	var piece: Sprite2D = _props.piece(0)
	check(piece.visible and _drawn_at(piece).is_equal_approx(Vector2(100.0, 50.0)), "as it stood (%s)" % _drawn_at(piece))
	var last: float = 40.0
	var last_size: float = piece.global_scale.x
	var last_turn: float = piece.global_rotation
	var faded: bool = false
	var between: int = 0
	var frames: int = 0
	while _props.count() > 0 and frames < 60:
		_run(STEP)
		frames += 1
		if _props.count() == 0:
			break
		var at: Vector2 = _drawn_at(piece)
		var distance: float = at.distance_to(middle)
		check(distance <= last + 0.001 and last - distance < 6.0, "in a little a frame: %s after %s" % [distance, last])
		check(piece.global_scale.x < last_size, "smaller a little a frame")
		check(piece.global_rotation < last_turn and last_turn - piece.global_rotation < 0.5, "turning a little a frame, the hole's way: %s after %s" % [piece.global_rotation, last_turn])
		last_turn = piece.global_rotation
		if piece.modulate.a < 1.0:
			faded = true
		check(piece.global_position == piece.global_position.floor(), "its node on a whole pixel")
		if at != at.round():
			between += 1
		last = distance
		last_size = piece.global_scale.x
	check(between > 0, "drawn between pixels: smooth")
	check(faded, "fading at its end")
	check(frames >= roundi(SwallowedScript.FALL_TIME / STEP) - 1, "over its fall: %d frames" % frames)
	check(last < 2.0, "at the hole's middle at its end: %s" % last)
	check_equal(_props.count(), 0, "then gone")
	check(not piece.visible, "and no longer drawn")


func test_it_spirals_in_and_fades_at_its_end() -> void:
	var from := Vector2(100.0, 50.0)
	var to := Vector2(140.0, 50.0)
	var half: Vector2 = SwallowedScript.spot_of(from, to, 0.5)
	check(absf(half.y - to.y) > 1.0, "turned off the straight line: %s" % half)
	check(SwallowedScript.fade_of(0.2) == 1.0 and SwallowedScript.fade_of(1.0) == 0.0 and SwallowedScript.fade_of(0.85) < 1.0, "whole, then fading at its end")


## Where piece `piece` draws its art's middle: its node's place and its offset turned and scaled.
func _drawn_at(piece: Sprite2D) -> Vector2:
	return piece.global_position + (piece.offset * piece.global_scale).rotated(piece.global_rotation)


func test_it_keeps_its_own_turn_and_tint() -> void:
	var barrel: Node2D = _prop(Vector2(100.0, 50.0))
	var art := barrel.get_node("Sprite") as Sprite2D
	art.rotation = 0.3
	art.modulate = Color(1.0, 0.5, 0.5, 0.8)
	_props.on_swallowed(0, barrel, Vector2(140.0, 50.0), 30.0, 1, 2)
	var piece: Sprite2D = _props.piece(0)
	check(is_equal_approx(piece.global_rotation, 0.3), "turned as it stood: %s" % piece.global_rotation)
	check(piece.modulate.is_equal_approx(Color(1.0, 0.5, 0.5, 0.8)), "tinted as it was: %s" % piece.modulate)


func test_a_body_with_no_art_leaves_nothing() -> void:
	_props.on_swallowed(0, _prop(Vector2.ZERO, false), Vector2(10.0, 0.0), 30.0, 1, 2)
	check_equal(_props.count(), 0, "nothing to draw")


func test_the_pool_never_grows_and_a_room_clears_it() -> void:
	var children: int = _props.get_child_count()
	for i in SwallowedScript.MOST + 3:
		_props.on_swallowed(0, _prop(Vector2(float(i) * 10.0, 0.0)), Vector2.ZERO, 30.0, 1, 2)
		_run(STEP)
	check_equal(_props.count(), SwallowedScript.MOST, "at most its pool")
	check_equal(_props.get_child_count(), children, "no new nodes")
	_props.clear()
	check_equal(_props.count(), 0, "a new room clears them")
