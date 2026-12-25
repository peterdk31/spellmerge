extends "res://tests/support/suite.gd"
## Bodies kept bright in a dark room (gameplay/feel/body_lift.gd, `RoomBase.body_lift`): every foe and
## wizard is drawn as much brighter as its room says, a prop and a body with a lamp of its own as they
## are; a change eases; a falling body is its fall's; and with nothing to lift no body is written.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const BodyLiftScript := preload("res://gameplay/feel/body_lift.gd")
const FadeLookScript := preload("res://gameplay/feel/fade_look.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const RoomLightsScript := preload("res://gameplay/feel/room_lights.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")

const FRAME: float = 1.0 / 60.0

var _world: Fixture
var _lift: BodyLiftScript
var _lights: RoomLightsScript


func before_each() -> void:
	_world = Fixture.new(root)
	_lift = BodyLiftScript.new()
	_lights = RoomLightsScript.new(RampTableScript.new())
	_lights.one_lift = 1.5


func after_each() -> void:
	_world.free_all()


func _body(at: Vector2) -> Actor:
	return _world.add(Actor.new(), at)


func test_a_body_is_drawn_as_bright_as_its_room_says() -> void:
	var body: Actor = _body(Vector2(100.0, 80.0))
	_lift.step(_world.table, _lights, FRAME)
	check(is_equal_approx(body.modulate.r, 1.5) and is_equal_approx(body.modulate.b, 1.5) and body.modulate.a == 1.0, "from its first frame: %s" % body.modulate)
	check_equal(_lift.lifted, 1, "one body lifted")


func test_a_prop_and_a_body_of_light_stay_as_they_are() -> void:
	var prop: Actor = _world.add(Fixture.prop_body(), Vector2(100.0, 80.0))
	check_equal(_world.table.view.team_of(prop.id), ActorsScript.TEAM_WORLD, "a prop's body")
	var ghost: Actor = _body(Vector2(200.0, 80.0))
	ghost.add_child(BodyLamp.new())
	var lantern: Actor = _body(Vector2(300.0, 80.0))
	var hook := Node2D.new()
	lantern.add_child(hook)
	hook.add_child(BodyLamp.new())
	_lift.step(_world.table, _lights, FRAME)
	check_equal(prop.modulate, Color.WHITE, "the prop is the room's")
	check_equal(ghost.modulate, Color.WHITE, "the ghost has its own light")
	check_equal(lantern.modulate, Color.WHITE, "and so has one whose light hangs on a part of it")


func test_a_change_eases_and_ends_at_nothing_written() -> void:
	var body: Actor = _body(Vector2(100.0, 80.0))
	_lift.step(_world.table, _lights, FRAME)
	var was: float = body.modulate.r
	var frames: int = 0
	while _lift.lifted > 0 and frames < 120:
		_lift.step(_world.table, null, FRAME)
		check(was - body.modulate.r <= FRAME / BodyLiftScript.EASE_SECONDS + 0.001, "frame %d never jumps" % frames)
		was = body.modulate.r
		frames += 1
	check(frames >= 3 and frames < 120, "spell light off takes %d frames" % frames)
	check_equal(body.modulate, Color.WHITE, "and ends as it was drawn")
	body.modulate = Color.RED
	_lift.step(_world.table, null, FRAME)
	check_equal(body.modulate, Color.RED, "with nothing to lift no body is written")


## The lift writes a body's `modulate`, which hands the renderer its alpha too: it comes before the looks
## that fade a body by the renderer alone, or a fade is lost for a frame each time the lift changes.
func test_the_lift_comes_before_the_looks_that_fade_a_body() -> void:
	var feel: Node = root.get_node("Feel")
	var spectacle: Object = feel.call(&"spectacle")
	var lift_was: BodyLiftScript = spectacle.get(&"body_lift")
	var fade_was: FadeLookScript = feel.get(&"_fade_look")
	var order: Array[StringName] = []
	var lift := LiftHeard.new()
	lift.order = order
	var fade := own(FadeHeard.new()) as FadeHeard
	fade.order = order
	spectacle.set(&"body_lift", lift)
	feel.set(&"_fade_look", fade)
	feel.call(&"_process", FRAME)
	spectacle.set(&"body_lift", lift_was)
	feel.set(&"_fade_look", fade_was)
	check_equal(order, [&"lift", &"fade"] as Array[StringName], "once a frame, the lift first")


class LiftHeard extends BodyLiftScript:
	var order: Array[StringName] = []

	func step(_actor_table: ActorsScript, _room_lights: RefCounted, _delta: float) -> void:
		order.append(&"lift")


class FadeHeard extends FadeLookScript:
	var order: Array[StringName] = []

	func step(_actor_table: ActorsScript, _near: NearBodiesScript = null, _delta: float = 0.0) -> void:
		order.append(&"fade")
