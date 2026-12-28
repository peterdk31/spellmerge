extends "res://tests/support/suite.gd"
## The light on the floor where a planted staff casts (`StandMarks`): its middle is the place the shots come from.


func test_a_light_lies_round_the_place_it_is_put() -> void:
	var marks := own(StandMarks.new()) as StandMarks
	marks.size = 72.0
	marks.shader = load("res://content/bosses/wizard/light_mark.gdshader")
	marks._ready()
	check(marks.get_child_count() > 0, "a light for each staff")
	for light: Sprite2D in marks.get_children():
		light.global_position = Vector2(300.0, 200.0)
		var box: Rect2 = light.get_global_transform() * light.get_rect()
		check_equal(box.get_center(), Vector2(300.0, 200.0), "round its place")
		check_equal(box.size, Vector2(72.0, 72.0), "as big as it says")
		check_equal(light.offset, light.offset.round(), "by whole pixels: Godot rounds the rest away")
