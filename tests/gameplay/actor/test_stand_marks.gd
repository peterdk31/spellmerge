extends "res://tests/support/suite.gd"
## The light on the floor where a planted staff casts (`StandMarks`): its middle is the place the shots come from,
## there is one a spot for as long as any staff stands there, and none goes out at once.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const KING: Shader = preload("res://content/bosses/favourite/curl_mark.gdshader")
const DATA: Dictionary[String, EnemyBase] = {
	"favourite": preload("res://content/bosses/favourite/favourite.tres"),
	"wizard": preload("res://content/bosses/wizard/wizard.tres"),
}
const SPOT := Vector2(120.0, 100.0)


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


## A body in the small world of the AI's tests, with its marks; its staffs are planted and lifted by hand.
func _marked(fx: Fixture) -> StandMarks:
	var body: Actor = fx.imp(Vector2(200.0, 160.0))
	var marks := StandMarks.new()
	marks.shader = KING
	body.add_child(marks)
	return marks


func _shown_at(marks: StandMarks, spot: Vector2) -> float:
	var most: float = 0.0
	for at in marks._lights.size():
		if marks._lights[at].visible and marks._lights[at].position.distance_to(spot) < StandMarks.ONE_SPOT:
			most = maxf(most, marks._shown[at])
	return most


## The Favourite plants every figure in the one hole: the next is planted before the last is over.
func test_a_spot_stays_lit_while_any_staff_stands_there() -> void:
	var fx := Fixture.new(root, 1)
	var marks: StandMarks = _marked(fx)
	var spells: Node = marks._actor.spells
	var by: int = marks._actor.id
	for order: Array in [[0, 1], [1, 0]]:
		spells.call(&"stand_staff", by, order[0], SPOT, Vector2.RIGHT)
		marks._process(0.1)
		check(_shown_at(marks, SPOT) > 0.0 and _shown_at(marks, SPOT) < 1.0, "it grows")
		marks._process(1.0)
		spells.call(&"stand_staff", by, order[1], SPOT, Vector2.LEFT)
		marks._process(0.1)
		spells.call(&"lift_stand", by, order[0])
		for n in 10:
			marks._process(0.1)
			check_equal(_shown_at(marks, SPOT), 1.0, "whole while the other stands on")
			check_equal(marks._lights.filter(func(light: Sprite2D) -> bool: return light.visible).size(), 1, "and one light")
		spells.call(&"lift_stand", by, order[1])
		marks._process(0.1)
		check(_shown_at(marks, SPOT) > 0.0 and _shown_at(marks, SPOT) < 1.0, "it shrinks")
		marks._process(1.0)
		check_equal(_shown_at(marks, SPOT), 0.0, "and is gone")
	fx.free_all()


func test_each_spot_has_a_light_of_its_own() -> void:
	var fx := Fixture.new(root, 1)
	var marks: StandMarks = _marked(fx)
	var spells: Node = marks._actor.spells
	for hand in SpellLimits.STAFFS:
		spells.call(&"stand_staff", marks._actor.id, hand, SPOT + Vector2(50.0 * hand, 0.0), Vector2.RIGHT)
	marks._process(1.0)
	marks._actor.set_local_place(Vector2(40.0, 40.0))
	marks._process(1.0)
	for hand in SpellLimits.STAFFS:
		check_equal(_shown_at(marks, SPOT + Vector2(50.0 * hand, 0.0)), 1.0, "staff %d's, where it stands and not where its body went" % hand)
	fx.free_all()


func test_its_lights_go_out_by_themselves_as_the_body_dies() -> void:
	var fx := Fixture.new(root, 1)
	var marks: StandMarks = _marked(fx)
	var body: Actor = marks._actor
	var parent: Node = body.get_parent()
	body.spells.call(&"stand_staff", body.id, 0, SPOT, Vector2.RIGHT)
	marks._process(1.0)
	body.die(-1)
	var left: StandMarks.Left = null
	for n in 5:
		await process_frame
		for child: Node in parent.get_children():
			left = child as StandMarks.Left if child is StandMarks.Left else left
		if left != null:
			break
	check(left != null and not is_instance_valid(body), "it is left as its body is gone")
	if left != null:
		var light := left.get_child(0) as Sprite2D
		check_equal(light.global_position, SPOT, "where it was")
		check(left._shown[0] > 0.8, "nearly whole yet")
		left._process(1.0)
		await process_frame
		check(not is_instance_valid(left), "and is gone once it is out")
	fx.free_all()


func test_the_king_and_the_wizard_have_their_own() -> void:
	for id: String in DATA:
		var scene: PackedScene = DATA[id].scene
		var body: Node = own(scene.instantiate())
		var marks := body.get_node_or_null("Marks") as StandMarks
		check(marks != null and marks.shader != null, "%s plants staffs that cast on: a light shows where" % id)
		check(marks != null and (marks.shader == KING) == (id == "favourite"), "in a look of its own")
