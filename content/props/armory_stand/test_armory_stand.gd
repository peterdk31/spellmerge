extends "res://tests/support/suite.gd"
## The Armory's stand (run loop RL8, content/props/armory_stand): a plinth with a rack, drawn among the
## bodies, that nobody bumps into and no hit lands on, in one state. What it is to the game is its role
## (`Armory.ROLE_STAND`), read by Flow's Armory; standing in front of it is its area.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const STAND: PropBase = preload("res://content/props/armory_stand/armory_stand.tres")

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func test_it_is_walked_up_to_and_never_hit() -> void:
	check_equal(STAND.problems(), PackedStringArray(), "its data")
	var body: Actor = _world.add(PropBody.make(STAND), Vector2(200, 200))
	check(body.is_still(), "it stands still, never stepped")
	check(not body.hurtbox.is_on(), "no hit lands on it")
	check(not body.footprint.solid, "nobody bumps into it")
	check(body.health.invincible, "invincible all the same")
	check_equal(STAND.states.list.size(), 1, "one state")
	var sprite := body.get_node("Sprite") as Sprite2D
	check_equal(sprite.texture, STAND.looks[0].layers[0].texture, "its plinth drawn")
	check_equal(sprite.z_index, 0, "among the bodies")


func test_its_role_is_the_armorys_and_its_area_is_in_front() -> void:
	check_equal(STAND.role, Armory.ROLE_STAND, "a stand to the Armory")
	var area: Rect2 = STAND.area_rect()
	check(area.has_point(Vector2(0, 16)), "standing just in front of it counts")
	check(area.has_point(Vector2(0, -8)), "and on its plinth")
	check(not area.has_point(Vector2(0, 40)) and not area.has_point(Vector2(40, 0)), "a step away does not")
