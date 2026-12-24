extends "res://tests/support/suite.gd"
## Where a body with a bar is drawn on the screen (gameplay/feel/drawn_bosses.gd), told as it moves.
const DrawnBossesScript := preload("res://gameplay/feel/drawn_bosses.gd")
const EventsScript := preload("res://core/events/events.gd")
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

var _boxes: Array[Rect2] = []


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
