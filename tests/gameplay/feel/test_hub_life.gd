extends "res://tests/support/suite.gd"
## The hub's small life (docs/milestones/hub-look.md; gameplay/feel/hub_life.gd): the mouse comes out
## and runs home from what falls, what falls lands, lies and is gone after a while, the washing leans,
## the wardrobe stands ajar with nobody near; nothing at all outside the hub, and the hub's scenery has
## the groups it is found by.

const HubLifeScript := preload("res://gameplay/feel/hub_life.gd")
const HUB: PackedScene = preload("res://content/rooms/hub/hub.tscn")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const DT: float = 1.0 / 60.0

var _life: HubLifeScript = null


func before_each() -> void:
	_life = HubLifeScript.new()
	root.add_child(own(_life))


func _step(seconds: float) -> void:
	for i in roundi(seconds / DT):
		_life.step(DT, null)


func _scenery() -> Node2D:
	var hub := HUB.instantiate() as Node2D
	var scenery := hub.get_node("Scenery") as Node2D
	hub.remove_child(scenery)
	scenery.owner = null
	hub.free()
	root.add_child(own(scenery))
	return scenery


func test_the_hubs_scenery_is_found_and_let_go() -> void:
	var scenery: Node2D = _scenery()
	check(scenery.y_sort_enabled, "drawn among the bodies by its feet")
	_life.take(root.get_tree())
	_step(0.1)
	check_equal(_life.mouse_at, (scenery.get_node("Heap") as Node2D).global_position, "the mouse at home in the heap")
	for group: StringName in [HubLifeScript.HEAP_GROUP, HubLifeScript.WASHING_GROUP, HubLifeScript.LANTERN_GROUP, HubLifeScript.WARDROBE_GROUP]:
		check(not root.get_tree().get_nodes_in_group(group).is_empty(), "%s in the hub" % group)
	_life.clear()
	_life.drop(0)
	_step(1.0)
	check_equal(_life.lost_for, 0.0, "nothing goes on once the hub is left")


func test_the_mouse_goes_out_and_home() -> void:
	_scenery()
	_life.take(root.get_tree())
	var seen: Dictionary[int, bool] = {}
	var was: Vector2 = _life.mouse_at
	var most: float = 0.0
	# Its longest wait at home, and what falls first, which keeps it in until it has sunk.
	var fall: float = HubLifeScript.FALL_SECONDS + HubLifeScript.BOUNCE_SECONDS + HubLifeScript.LIE_SECONDS + HubLifeScript.SINK_SECONDS
	for i in roundi((maxf(HubLifeScript.MOUSE_IN.y, HubLifeScript.FIRST_FALL) + fall + 1.0) / DT):
		_step(DT)
		seen[_life.mouse] = true
		most = maxf(most, was.distance_to(_life.mouse_at))
		was = _life.mouse_at
	check(seen.has(HubLifeScript.Mouse.GOING), "it came out")
	check(most < HubLifeScript.MOUSE_RUN * 1.5 * DT + 0.01, "it runs, never jumps (%.2f)" % most)


func test_what_falls_scares_the_mouse_lies_and_is_gone() -> void:
	_scenery()
	_life.take(root.get_tree())
	_life.mouse = HubLifeScript.Mouse.OUT
	_life.mouse_at += Vector2(40.0, 10.0)
	_life.drop(3)
	_step(0.1)
	check_equal(_life.mouse, HubLifeScript.Mouse.HOMING, "the mouse runs home")
	_step(HubLifeScript.FALL_SECONDS + HubLifeScript.BOUNCE_SECONDS + 1.0)
	check_equal(_life.lost, 3, "it lies on the heap")
	_step(HubLifeScript.LIE_SECONDS + HubLifeScript.SINK_SECONDS)
	check_equal(_life.lost, -1, "and is gone in it")


func test_the_washing_leans_and_the_wardrobe_stays_ajar() -> void:
	var scenery: Node2D = _scenery()
	_life.take(root.get_tree())
	var piece := scenery.get_node("WashingLine/Piece1") as Sprite2D
	var most: float = 0.0
	var was: float = piece.skew
	var step: float = 0.0
	for i in 300:
		_step(DT)
		step = maxf(step, absf(piece.skew - was))
		was = piece.skew
		most = maxf(most, absf(was))
	check(most > HubLifeScript.LEAN * 0.8 and most <= HubLifeScript.LEAN + 0.001, "a slow lean (%.3f)" % most)
	check(step < 0.01, "never a jump (%.4f)" % step)
	check_equal((scenery.get_node("Wardrobe") as Sprite2D).frame, 0, "nobody near: a crack open")


## A wizard at `at` in a table of its own, stepped by hand.
func _wizard(table: ActorSeats.ActorsScript, at: Vector2) -> Node2D:
	var body := Node2D.new()
	root.add_child(own(body))
	body.global_position = at
	table.set_node(table.actor_of_seat(0), body)
	return body


func test_a_wizard_near_opens_the_wardrobe_blows_the_washing_and_scares_the_mouse() -> void:
	var scenery: Node2D = _scenery()
	_life.take(root.get_tree())
	var table: ActorSeats.ActorsScript = own(ActorSeats.table(1)) as ActorSeats.ActorsScript
	var wardrobe := scenery.get_node("Wardrobe") as Sprite2D
	var body: Node2D = _wizard(table, wardrobe.global_position + Vector2(0.0, 20.0))
	for i in 60:
		_life.step(DT, table.view)
	check(wardrobe.frame >= HubLifeScript.DOOR_OPEN, "open for one who comes near")
	body.global_position += Vector2(0.0, 400.0)
	for i in 60:
		_life.step(DT, table.view)
	check_equal(wardrobe.frame, 0, "and ajar again behind them")
	var piece := scenery.get_node("WashingLine/Piece1") as Sprite2D
	body.global_position = piece.global_position + Vector2(-30.0, 40.0)
	_life.step(DT, table.view)
	var most: float = 0.0
	for i in 20:
		body.global_position.x += 3.0
		_life.step(DT, table.view)
		most = maxf(most, absf(piece.skew))
	check(most > HubLifeScript.LEAN * 1.5, "it blows as one runs past (%.3f)" % most)
	_life.mouse = HubLifeScript.Mouse.OUT
	_life.mouse_at = (scenery.get_node("Heap") as Node2D).global_position + Vector2(40.0, 10.0)
	body.global_position = _life.mouse_at + Vector2(20.0, 0.0)
	_life.step(DT, table.view)
	check_equal(_life.mouse, HubLifeScript.Mouse.HOMING, "the mouse runs home")
