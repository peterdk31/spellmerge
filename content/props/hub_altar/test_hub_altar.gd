extends "res://tests/support/suite.gd"
## The hub's multiplayer altar (props W8, content/props/hub_altar): a rug on the floor for four, a teapot over it, that nobody
## bumps into and no hit lands on, in one state. Standing on it is Flow's (the hub's zone `altar`).
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ALTAR: PropBase = preload("res://content/props/hub_altar/hub_altar.tres")

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func test_it_is_walked_onto_and_never_hit() -> void:
	var body: Actor = _world.add(PropBody.make(ALTAR), Vector2(200, 200))
	check(body.is_still(), "it stands still, never stepped")
	check(not body.hurtbox.is_on(), "no hit lands on it")
	check(not body.footprint.solid, "nobody bumps into it")
	check(body.health.invincible, "invincible all the same")
	check_equal(ALTAR.states.list.size(), 1, "one state")
	var sprite := body.get_node("Sprite") as Sprite2D
	check_equal(sprite.texture, ALTAR.looks[0].layers[0].texture, "its rug drawn")
	check_equal(sprite.z_index, RoomBase.FLOOR_Z, "on the floor")


## Self-contained (props W8b/W8c): where it is stood on is its own area, a 96×96 box round its
## feet, apart from any ground that blocks (it has none that blocks), and its rug lies on it in
## every state, the teapot over its middle.
func test_it_is_stood_on_where_its_art_lies() -> void:
	var ground: Rect2 = ALTAR.area_rect()
	check_equal(ground, Rect2(-48, -48, 96, 96), "a 96 px box round its feet")
	for state in ALTAR.states.list:
		check(not state.blocks, "%s: nobody bumps into it" % state.state_id)
		var rug: PropLayer = ALTAR.look_of(state.state_id).layers[0]
		var size := Vector2(rug.frame_size())
		check_equal(Rect2(rug.drawn_at() - size * 0.5, size), ground, "%s: its rug on its area" % state.state_id)
		for layer in ALTAR.look_of(state.state_id).layers:
			var box := Rect2(layer.drawn_at() - Vector2(layer.frame_size()) * 0.5, layer.frame_size())
			check(ground.encloses(box), "%s: nothing of it off its area" % state.state_id)
