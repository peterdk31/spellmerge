extends "res://tests/support/suite.gd"
## Where a body with a bar is drawn on the screen (gameplay/feel/drawn_bosses.gd), told as it moves.
const DrawnBossesScript := preload("res://gameplay/feel/drawn_bosses.gd")
const EventsScript := preload("res://core/events/events.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

var _boxes: Array[Rect2] = []


func before_each() -> void:
	_boxes.clear()


func test_it_tells_where_a_body_with_a_bar_is_drawn_and_only_as_it_moves() -> void:
	var world := Fixture.new(root)
	var events := own(EventsScript.new()) as EventsScript
	events.boss_drawn.connect(func(_actor: int, box: Rect2) -> void: _boxes.append(box))
	var drawn := DrawnBossesScript.new()
	drawn.bind(events)
	var body: Actor = world.players[0]
	var sprite := body.get_node(^"Sprite") as Sprite2D
	if sprite.texture == null:
		sprite.texture = PlaceholderTexture2D.new()
		(sprite.texture as PlaceholderTexture2D).size = Vector2(20.0, 40.0)
	var part := BodyPart.new()
	part.texture = PlaceholderTexture2D.new()
	(part.texture as PlaceholderTexture2D).size = Vector2(10.0, 10.0)
	part.position = Vector2(0.0, -100.0)
	sprite.add_child(part)
	var views := ScreenViews.new()
	var at: Vector2 = sprite.global_position
	views.set_single(Vector2(640.0, 360.0), Transform2D(0.0, Vector2(320.0, 180.0) - at), 1)
	drawn.step(world.actors.view, views)
	check_equal(_boxes.size(), 0, "no bar, nothing told")
	events.boss_shown.emit(body.id, "One", "", PackedFloat32Array(), false)
	drawn.step(world.actors.view, views)
	check_equal(_boxes.size(), 1, "told")
	check(_boxes[0].position.y < 0.4 and _boxes[0].end.y > 0.5, "its part high over it with it (%s)" % _boxes[0])
	drawn.step(world.actors.view, views)
	check_equal(_boxes.size(), 1, "standing it is told once")
	views.set_single(Vector2(640.0, 360.0), Transform2D(0.0, Vector2(3000.0, 180.0) - at), 1)
	drawn.step(world.actors.view, views)
	check(_boxes.size() == 2 and not _boxes[1].has_area(), "out of the picture: an empty box")
	events.boss_hidden.emit(body.id)
	check_equal(drawn.count(), 0, "gone, it is followed no more")
	world.free_all()


func test_split_the_copy_nearest_the_bars_is_told() -> void:
	var world := Fixture.new(root)
	var events := own(EventsScript.new()) as EventsScript
	events.boss_drawn.connect(func(_actor: int, box: Rect2) -> void: _boxes.append(box))
	var drawn := DrawnBossesScript.new()
	drawn.bind(events)
	var body: Actor = world.players[0]
	var sprite := body.get_node(^"Sprite") as Sprite2D
	var at: Vector2 = sprite.global_position
	var views := ScreenViews.new()
	views.count = 2
	views.screen = Vector2(640.0, 360.0)
	views.set_view(0, 1, Transform2D(0.0, Vector2(40.0, 20.0) - at), Vector2(160.0, 180.0))
	views.set_view(1, 2, Transform2D(0.0, Vector2(360.0, 40.0) - at), Vector2(480.0, 180.0))
	for view in 2:
		var left: float = 320.0 * view
		views.set_corners(view, 4)
		var corners: Array[Vector2] = [Vector2(left, 0.0), Vector2(left + 320.0, 0.0), Vector2(left + 320.0, 360.0), Vector2(left, 360.0)]
		for n in 4:
			views.set_corner(view, n, corners[n])
	events.bar_shown.emit(body.id, "One", PackedFloat32Array())
	drawn.step(world.actors.view, views)
	check(_boxes.size() == 1 and _boxes[0].get_center().x > 0.5, "not the higher one at the far side (%s)" % [_boxes])
	world.free_all()


func test_a_pictures_clear_margin_is_not_the_body() -> void:
	var image := Image.create_empty(40, 80, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(10, 60, 20, 20), Color.WHITE)
	var sprite := own(Sprite2D.new()) as Sprite2D
	sprite.texture = ImageTexture.create_from_image(image)
	check_equal(BodyPart.drawn_box(sprite, Transform2D.IDENTITY), Rect2(-10.0, 20.0, 20.0, 20.0), "its opaque pixels alone")
