extends "res://tests/support/suite.gd"
## `Events.projectile_impact` from core/projectiles: every shot that ends on a wall or pillar
## and every shot that hits a target says where it stopped and which way it flew, so
## `gameplay/feel` can show it. The manager is stepped by hand.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")

const DT: float = 1.0 / 60.0
const NO_ACTOR_SHOT: int = -1

var bus: EventsScript
var mgr: ManagerScript
## Every impact as [caster, target, position, direction], and every hit as the same order of events.
var impacts: Array = []
var order: Array[String] = []
## The manager's `impact_carrier_card` as each impact was sent.
var carrier_cards: Array[StringName] = []


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.events = bus
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	impacts.clear()
	order.clear()
	carrier_cards.clear()
	bus.projectile_impact.connect(func(caster: int, target: Node, position: Vector2, direction: Vector2) -> void:
		carrier_cards.append(mgr.impact_carrier_card)
		impacts.append([caster, target, position, direction])
		order.append("impact"))
	bus.projectile_hit.connect(func(_caster: int, _target: Node, _position: Vector2, _tag: int, _shot: int) -> void: order.append("hit"))


func test_a_shot_that_ends_on_a_wall_says_where_and_which_way() -> void:
	mgr.set_walls([Rect2(96.0, 0.0, 32.0, 200.0)] as Array[Rect2])
	mgr.spawn(2, Vector2(50.0, 100.0), Vector2(120.0, 0.0), 5.0)
	for _i in 60:
		mgr.step(DT)
	check_equal(impacts.size(), 1, "one impact for one shot")
	if impacts.is_empty():
		return
	check_equal(impacts[0][0], 2, "the actor who fired it")
	check(impacts[0][1] == null, "a wall has no target")
	check((impacts[0][2] as Vector2).x >= 88.0 and (impacts[0][2] as Vector2).x <= 100.0, "at the wall's face, not past it")
	check((impacts[0][3] as Vector2).is_equal_approx(Vector2.RIGHT), "flying right")


func test_every_direction_is_reported() -> void:
	mgr.set_walls([Rect2(0.0, 0.0, 640.0, 32.0), Rect2(0.0, 328.0, 640.0, 32.0)] as Array[Rect2])
	mgr.spawn(0, Vector2(300.0, 100.0), Vector2(0.0, -200.0), 5.0)
	mgr.spawn(1, Vector2(300.0, 250.0), Vector2(0.0, 200.0), 5.0)
	for _i in 120:
		mgr.step(DT)
	check_equal(impacts.size(), 2, "both shots ended on a wall")
	var seen: Array[Vector2] = []
	for impact: Array in impacts:
		seen.append(impact[3] as Vector2)
	check(seen.has(Vector2.UP) and seen.has(Vector2.DOWN), "up and down are both reported (%s)" % str(seen))


func test_a_piercing_shot_is_reported_once_on_the_wall() -> void:
	mgr.set_walls([Rect2(300.0, 0.0, 32.0, 200.0)] as Array[Rect2])
	mgr.spawn(0, Vector2(50.0, 100.0), Vector2(600.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 5)
	for _i in 60:
		mgr.step(DT)
	check_equal(impacts.size(), 1, "the shot ends once, so it is reported once")


func test_a_shot_of_no_actor_reports_no_actor() -> void:
	mgr.set_walls([Rect2(96.0, 0.0, 32.0, 200.0)] as Array[Rect2])
	mgr.spawn(EventsScript.NO_PLAYER, Vector2(50.0, 100.0), Vector2(120.0, 0.0), 5.0)
	for _i in 60:
		mgr.step(DT)
	check_equal(impacts.size(), 1, "one impact")
	if not impacts.is_empty():
		check_equal(impacts[0][0], EventsScript.NO_PLAYER, "a shot of no actor names none")


func test_a_shot_born_in_a_wall_shows_no_impact() -> void:
	mgr.set_walls([Rect2(96.0, 0.0, 32.0, 200.0)] as Array[Rect2])
	var slot: int = mgr.spawn(0, Vector2(100.0, 100.0), Vector2(0.0, 200.0), 5.0)
	check_equal(slot, -1, "the shot is refused")
	check_equal(impacts.size(), 0, "no shot existed, so nothing struck")


func test_a_hit_on_a_target_says_which_way_the_shot_flew_before_the_hit() -> void:
	var target: Node2D = own(Node2D.new()) as Node2D
	root.add_child(target)
	target.global_position = Vector2(200.0, 100.0)
	mgr.add_target(target, 10.0, ManagerScript.LAYER_ENEMY)
	mgr.spawn(1, Vector2(100.0, 100.0), Vector2(600.0, 0.0), 5.0)
	for _i in 30:
		mgr.step(DT)
	check_equal(impacts.size(), 1, "one impact for one hit")
	if impacts.is_empty():
		return
	check(impacts[0][1] == target, "the target that was hit")
	check_equal(impacts[0][0], 1, "the shooter")
	check((impacts[0][3] as Vector2).is_equal_approx(Vector2.RIGHT), "flying right")
	check_equal(order, ["impact", "hit"] as Array[String], "the impact comes first, so the damage that follows `projectile_hit` can use it")


func test_each_impact_names_the_carrier_card_of_its_own_shot() -> void:
	mgr.set_walls([Rect2(96.0, 0.0, 32.0, 200.0)] as Array[Rect2])
	var target := own(Node2D.new()) as Node2D
	root.add_child(target)
	target.global_position = Vector2(30.0, 300.0)
	mgr.add_target(target, 10.0, ManagerScript.LAYER_ENEMY)
	mgr.spawn(0, Vector2(50.0, 100.0), Vector2(120.0, 0.0), 5.0)
	mgr.spawn(NO_ACTOR_SHOT, Vector2(50.0, 120.0), Vector2(120.0, 0.0), 5.0)
	mgr.spawn(1, Vector2(30.0, 300.0), Vector2.ZERO, 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 0, ManagerScript.MOTION_STILL)
	mgr.ray(2, Vector2(50.0, 140.0), Vector2.RIGHT, 300.0)
	for _i in 60:
		mgr.step(DT)
	var names: Array[String] = []
	for carrier_card in carrier_cards:
		names.append(String(carrier_card))
	names.sort()
	check_equal(names, ["beam", "bolt", "bolt", "rune"] as Array[String], "a beam, a rune and two bolts (an enemy's shot is drawn as a bolt too since staffs F9b), each its own")
	check_equal(mgr.impact_carrier_card, &"", "no carrier card once the impacts are sent")


func test_a_miss_reports_nothing() -> void:
	mgr.spawn(0, Vector2(100.0, 100.0), Vector2(100.0, 0.0), 0.2)
	for _i in 30:
		mgr.step(DT)
	check(impacts.is_empty(), "a shot that just ends in the air is no impact")


func test_the_views_hear_a_ticks_walls_together() -> void:
	var told: Array = []
	var each: Array = []
	bus.walls_struck.connect(func(points: PackedVector2Array, times: PackedFloat32Array) -> void: told.append([points.duplicate(), times.size()]))
	var view := func(_caster: int, _target: Node, at: Vector2, _way: Vector2) -> void: each.append(at)
	ViewLater.hear_sent(bus.projectile_impact, view, Callable())
	mgr.set_walls([Rect2(96.0, 0.0, 32.0, 200.0)] as Array[Rect2])
	for y: float in [60.0, 90.0, 120.0]:
		mgr.spawn(0, Vector2(50.0, y), Vector2(120.0, 0.0), 5.0)
	ViewLater.holding = true
	for _i in 60:
		mgr.step(DT)
	check_equal([impacts.size(), told.size()], [3, 0], "the simulation hears each, the views none within the steps")
	ViewLater.run()
	ViewLater.holding = false
	check_equal(told, [[PackedVector2Array([impacts[0][2], impacts[1][2], impacts[2][2]]), 3]], "one telling, each wall where it was struck")
	check_equal(each, [], "and not once more by itself")
	check_equal([mgr._walls_at.size(), mgr._walls_when.size()], [0, 0], "nothing is left to tell again")
	bus.projectile_impact.emit(0, null, Vector2.ONE, Vector2.RIGHT)
	check_equal(each, [Vector2.ONE], "one sent by hand is heard as it is")
