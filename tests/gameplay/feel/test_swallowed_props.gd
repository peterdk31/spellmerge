extends "res://tests/support/suite.gd"
## Props a black hole swallowed (docs/milestones/black-hole-carrier.md H8, gameplay/feel/swallowed_props.gd):
## a swallowed prop's body art is copied as it was drawn and falls into the hole's middle over its
## frames, faster as it nears it, a step smaller a frame, on whole pixels, then is gone; a body with no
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
	_props.on_swallowed(0, crate, Vector2(140.0, 50.0), 30.0, 1, 2)
	check_equal(_props.count(), 1, "one falling in")
	var piece: Sprite2D = _props.piece(0)
	check(piece.visible and piece.global_position.is_equal_approx(Vector2(100.0, 50.0)), "as it stood (%s)" % piece.global_position)
	var steps: Array[float] = []
	var sizes: Array[float] = []
	for frame in range(1, SwallowedScript.FRAMES + 1):
		_run(1.0 / SwallowedScript.FPS)
		steps.append(piece.global_position.x)
		sizes.append(piece.global_scale.x)
		check(piece.global_position == piece.global_position.round(), "on whole pixels")
	for k in range(1, steps.size()):
		check(steps[k] > steps[k - 1] and steps[k] - steps[k - 1] >= steps[k - 1] - (steps[k - 2] if k > 1 else 100.0), "faster as it nears it: %s" % [steps])
		check(sizes[k] < sizes[k - 1], "a step smaller a frame: %s" % [sizes])
	check(is_equal_approx(steps.back(), 140.0), "at the hole's middle at its last")
	_run(1.0 / SwallowedScript.FPS)
	check_equal(_props.count(), 0, "then gone")
	check(not piece.visible, "and no longer drawn")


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
