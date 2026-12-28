extends "res://tests/support/suite.gd"
## A player's sun as it ends (`gameplay/feel/big_shot_bursts.gd`): a bolt big enough bursts, once, with a sound; nothing else does.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const BurstsScript := preload("res://gameplay/feel/big_shot_bursts.gd")
const BOLT: Shader = preload("res://content/spells/carriers/bolt/bolt.gdshader")
const ROCKET: Shader = preload("res://content/spells/carriers/rocket/rocket.gdshader")
const FOE: int = 5

var mgr: ManagerScript
var bursts: BurstsScript
var heard: int = 0


func before_each() -> void:
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	mgr.set_cap(50)
	root.add_child(mgr)
	bursts = own(BurstsScript.new()) as BurstsScript
	root.add_child(bursts)
	heard = 0
	bursts.play = func(_id: StringName, _at: Vector2) -> void: heard += 1


## One of `caster`'s, `radius` big, drawn by `shader`, lives and ends; then whether a burst is under way.
func _bursts_of(caster: int, radius: float, shader: Shader) -> bool:
	bursts.clear()
	var slot: int = mgr.spawn(caster, Vector2(100.0, 100.0), Vector2(60.0, 0.0), 0.05, radius)
	mgr.set_body(slot, mgr.register_body(shader, ManagerScript.MESH_HEAD))
	for i in 6:
		mgr.step(1.0 / 60.0)
	mgr.update_draw(1.0)
	bursts.step(10.0, mgr)
	return bursts._batch.visible


func test_a_players_big_bolt_bursts() -> void:
	check(_bursts_of(0, 30.0, BOLT), "it does")
	check_equal(heard, 1, "with a sound")
	bursts.step(10.0 + BurstsScript.LASTS * 0.5, mgr)
	check(bursts._batch.visible, "it burns on")
	bursts.step(10.0 + BurstsScript.LASTS + 0.01, mgr)
	check(not bursts._batch.visible, "and is over, with nothing left to draw")


func test_nothing_else_does() -> void:
	check(not _bursts_of(0, 8.0, BOLT), "not a small one")
	check(not _bursts_of(FOE, 30.0, BOLT), "not a foe's")
	check(not _bursts_of(0, 30.0, ROCKET), "not a rocket, whose look is its own")
	check_equal(heard, 0, "and no sound")


func test_a_new_room_has_none_of_the_last() -> void:
	check(_bursts_of(0, 30.0, BOLT), "one is under way")
	bursts.clear()
	bursts.step(10.1, mgr)
	check(not bursts._batch.visible, "no more")
