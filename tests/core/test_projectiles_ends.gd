extends "res://tests/support/suite.gd"
## Tests for what core/projectiles gives the spell runtime (M2 part 6): the `shot_ended`
## signal for every way a shot can end, `remove_by_tag`, each event's `shot` and the per-slot
## readers, and `exclude`. The manager is stepped by hand.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

const DT: float = 1.0 / 60.0
const TAG: int = 300

var _bus: EventsScript
var _mgr: ManagerScript
## Every tag shot_ended was sent with.
var _ended: Array[int] = []
## The `shot` each projectile_hit and projectile_expired event named.
var _seen_slots: Array[int] = []
var _hits: int = 0


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_mgr = own(ManagerScript.new()) as ManagerScript
	_mgr.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	_mgr.events = _bus
	_mgr.set_cap(16)
	_ended.clear()
	_seen_slots.clear()
	_hits = 0
	_mgr.shot_ended.connect(func(tag: int) -> void: _ended.append(tag))
	_bus.projectile_hit.connect(func(_p: int, _t: Node, _at: Vector2, _tag: int, shot: int) -> void:
		_hits += 1
		_seen_slots.append(shot))
	_bus.projectile_expired.connect(func(_p: int, _at: Vector2, _tag: int, shot: int) -> void: _seen_slots.append(shot))


func _target(position: Vector2, radius: float = 10.0) -> Node2D:
	var node := Node2D.new()
	root.add_child(node)
	node.global_position = position
	own(node)
	_mgr.add_target(node, radius, ManagerScript.LAYER_ENEMY)
	return node


func _step(count: int) -> void:
	for i in count:
		_mgr.step(DT)


func test_a_spent_hit_ends_the_shot_once_after_the_handlers() -> void:
	_target(Vector2(30, 0))
	_mgr.spawn(0, Vector2.ZERO, Vector2(300, 0), 2.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	var order: Array[String] = []
	_bus.projectile_hit.connect(func(_p: int, _t: Node, _at: Vector2, _tag: int, _shot: int) -> void: order.append("hit:%d" % _ended.size()))
	_step(20)
	check_equal(_ended, [TAG] as Array[int], "one end, with the shot's tag")
	check_equal(order, ["hit:0"] as Array[String], "the handler ran before the end was announced")


func test_a_piercing_shot_ends_only_when_spent() -> void:
	_target(Vector2(30, 0))
	_target(Vector2(60, 0))
	_mgr.spawn(0, Vector2.ZERO, Vector2(300, 0), 2.0, 4.0, ManagerScript.LAYER_ENEMY, 1, TAG)
	_step(8)
	check_equal(_hits, 1, "the first target was hit")
	check(_ended.is_empty(), "a shot that pierced is still flying")
	_step(12)
	check_equal(_hits, 2, "and then the second")
	check_equal(_ended.size(), 1, "now it ended, once")


func test_life_walls_bounds_the_cap_and_clear_all_end_a_shot() -> void:
	_mgr.spawn(0, Vector2.ZERO, Vector2(100, 0), 0.05, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	_step(5)
	check_equal(_ended.size(), 1, "life running out ends it")
	check_equal(_seen_slots[0], 0, "and the expiry event names the slot")
	_ended.clear()
	var walls: Array[Rect2] = [Rect2(50, -20, 20, 40)]
	_mgr.set_walls(walls)
	_mgr.spawn(0, Vector2.ZERO, Vector2(600, 0), 2.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG + 1)
	_step(10)
	check_equal(_ended, [TAG + 1] as Array[int], "a wall ends it")
	_mgr.clear_walls()
	_ended.clear()
	_mgr.set_bounds(Rect2(-10, -10, 20, 20))
	_mgr.spawn(0, Vector2.ZERO, Vector2(6000, 0), 2.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG + 2)
	_step(2)
	check_equal(_ended, [TAG + 2] as Array[int], "leaving the bounds ends it")
	_ended.clear()
	_mgr.set_bounds(Rect2(-1024, -1024, 2048, 2048))
	_mgr.set_cap(2)
	_mgr.spawn(0, Vector2.ZERO, Vector2(1, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG + 3)
	_mgr.spawn(0, Vector2.ZERO, Vector2(1, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG + 4)
	_mgr.spawn(0, Vector2.ZERO, Vector2(1, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG + 5)
	check_equal(_ended, [TAG + 3] as Array[int], "the cap dropping the oldest ends it")
	_ended.clear()
	_mgr.clear()
	check_equal(_ended.size(), 2, "clear ends every live shot")


func test_shots_without_a_tag_send_nothing() -> void:
	_mgr.spawn(0, Vector2.ZERO, Vector2(100, 0), 0.05, 4.0)
	_step(5)
	_mgr.spawn(0, Vector2.ZERO, Vector2(100, 0), 5.0)
	_mgr.clear()
	check(_ended.is_empty(), "a tag of 0 is not announced")


func test_remove_by_tag_is_quiet_and_exact() -> void:
	_mgr.spawn(0, Vector2.ZERO, Vector2(10, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	_mgr.spawn(1, Vector2.ZERO, Vector2(10, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	_mgr.spawn(2, Vector2.ZERO, Vector2(10, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG + 1)
	check_equal(_mgr.remove_by_tag(TAG), 2, "both shots of the tag, of any caster")
	check_equal(_mgr.get_count(), 1, "the other tag stays")
	check_equal(_mgr.get_count_for(0), 0, "the owner's count follows")
	check(_ended.is_empty() and _seen_slots.is_empty(), "no end and no event")
	check_equal(_mgr.remove_by_tag(TAG), 0, "nothing left to remove")
	_mgr.spawn(0, Vector2.ZERO, Vector2(10, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	check_equal(_mgr.get_count(), 2, "the freed rows can be used again")


func test_every_event_names_its_shot() -> void:
	_target(Vector2(30, 0))
	var slot: int = _mgr.spawn(0, Vector2.ZERO, Vector2(300, 0), 2.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	_step(20)
	check_equal(_seen_slots, [slot] as Array[int], "the hit named the shot's slot")
	_target(Vector2(100, 100))
	_seen_slots.clear()
	_mgr.ray(0, Vector2(0, 100), Vector2.RIGHT, 200.0, 0, ManagerScript.LAYER_ENEMY, TAG)
	check_equal(_seen_slots, [-1] as Array[int], "a ray has no slot")


func test_a_ray_inside_a_handler_does_not_inherit_its_slot() -> void:
	_target(Vector2(30, 0))
	_target(Vector2(100, 100))
	var inner: Array[int] = []
	_bus.projectile_hit.connect(func(_p: int, _t: Node, at: Vector2, tag: int, shot: int) -> void:
		if tag == TAG:
			_mgr.ray(0, Vector2(0, 100), Vector2.RIGHT, 200.0, 0, ManagerScript.LAYER_ENEMY, TAG + 1)
			inner.append(shot)
		elif tag == TAG + 1:
			inner.append(shot))
	_mgr.spawn(0, Vector2.ZERO, Vector2(300, 0), 2.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	_step(20)
	check_equal(inner, [-1, 0] as Array[int], "the ray's hit named -1, the outer hit its own shot, 0")


func test_a_block_by_no_shot_inside_a_handler_does_not_name_the_handlers_shot() -> void:
	# A swing, beam or decoy blocks with `block_shot` (an on-hit beam with shield, say): the blocker
	# is no shot, so its `shot_blocked` names none, not the shot whose hit is being sent.
	_target(Vector2(30, 0))
	var blocked: Array[int] = []
	_bus.shot_blocked.connect(func(_c: int, _at: Vector2, _tag: int, shot: int) -> void: blocked.append(shot))
	var victim: int = _mgr.spawn(1, Vector2(200, 200), Vector2.ZERO, 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 0)
	_bus.projectile_hit.connect(func(_p: int, _t: Node, _at: Vector2, tag: int, _shot: int) -> void:
		if tag == TAG:
			check(_mgr.block_shot(victim, 0, TAG + 1, &"beam"), "the beam's shield stops the shot"))
	_mgr.spawn(0, Vector2.ZERO, Vector2(300, 0), 2.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	_step(20)
	check_equal(blocked, [-1] as Array[int], "the block names no shot")


func test_the_readers_follow_a_slot() -> void:
	var slot: int = _mgr.spawn(0, Vector2(5, 5), Vector2(10, 20), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	var seq: int = _mgr.get_seq_of(slot)
	check_equal(_mgr.get_tag_of(slot), TAG, "tag")
	check_equal(_mgr.get_velocity_of(slot), Vector2(10, 20), "velocity")
	_mgr.remove_by_tag(TAG)
	var again: int = _mgr.spawn(0, Vector2.ZERO, Vector2.ZERO, 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	check_equal(again, slot, "the slot is reused")
	check(_mgr.get_seq_of(slot) != seq, "but its spawn number is new")
	check_equal(_mgr.get_seq_of(-1), -1, "a bad slot is -1")
	check_equal(_mgr.get_anchor(0), Vector2.INF, "no anchor yet")
	_mgr.set_anchor(0, Vector2(1, 2))
	check_equal(_mgr.get_anchor(0), Vector2(1, 2), "the anchor")


func test_exclude_holds_while_the_shot_stays_on_its_source() -> void:
	var node: Node2D = _target(Vector2(0, 0))
	var slot: int = _mgr.spawn(0, Vector2(-5, 0), Vector2.ZERO, 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG, ManagerScript.MOTION_STILL)
	_mgr.exclude(slot, node)
	_step(60)
	check_equal(_hits, 0, "a still shot on its source never hits it, however long")
	node.position = Vector2(100, 0)
	_step(2)
	node.position = Vector2(0, 0)
	_step(2)
	check_equal(_hits, 1, "once the body has left it and come back, it is hit")


## Regression (BACKLOG, casting part 10; owner, 2026-11-06): the exclusion was a 0.1 s timer, so a
## slow shot born on its source (`on hit · bolt · slow · nova`) was still on it when the time ran
## out and hit it. Now it holds until the shot is clear.
func test_a_slow_excluded_shot_never_hits_its_source_as_it_crawls_out() -> void:
	var node: Node2D = _target(Vector2(0, 0))
	var slot: int = _mgr.spawn(0, Vector2(0, 0), Vector2(20, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	_mgr.exclude(slot, node)
	_step(60)
	check_equal(_hits, 0, "it crawled out without hitting it")


## A shot that has been clear of its source hits it when they meet again (a return, a bounce, or
## the body stepping into its way).
func test_a_shot_clear_of_its_source_hits_it_when_they_meet_again() -> void:
	var node: Node2D = _target(Vector2(0, 0))
	var slot: int = _mgr.spawn(0, Vector2(0, 0), Vector2(300, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	_mgr.exclude(slot, node)
	_step(12)
	check_equal(_hits, 0, "it left without hitting it")
	node.position = _mgr.get_position_of(slot) + Vector2(40, 0)
	_step(12)
	check_equal(_hits, 1, "and hits it once the body steps into its way")


## A payload that starts off its source is clear at once: aimed at it, it hits it.
func test_a_shot_that_starts_off_its_source_hits_it() -> void:
	var node: Node2D = _target(Vector2(0, 0))
	var slot: int = _mgr.spawn(0, Vector2(-60, 0), Vector2(300, 0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG)
	_mgr.exclude(slot, node)
	_step(20)
	check_equal(_hits, 1, "it hits the body it was kept off")


## `touches_target` (a payload is kept off its source only while it starts touching it,
## SpellRuntime._launch): the circle overlaps the body's hit circle where the body stands now.
func test_touches_target_is_an_overlap_with_the_body_where_it_stands() -> void:
	var node: Node2D = _target(Vector2(0, 0))
	var reach: float = 10.0 + 4.0
	check(_mgr.touches_target(node, Vector2(reach - 0.5, 0), 4.0), "a circle just overlapping touches")
	check(not _mgr.touches_target(node, Vector2(reach + 0.5, 0), 4.0), "one just clear does not")
	node.position = Vector2(100, 0)
	check(_mgr.touches_target(node, Vector2(100, 0), 0.0), "it reads where the body is now")
	var stray := Node2D.new()
	own(stray)
	check(not _mgr.touches_target(stray, Vector2.ZERO, 50.0), "a body not registered touches nothing")


func test_exclude_is_cleared_when_the_slot_is_reused() -> void:
	var node: Node2D = _target(Vector2(0, 0))
	var slot: int = _mgr.spawn(0, Vector2(-5, 0), Vector2.ZERO, 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG, ManagerScript.MOTION_STILL)
	_mgr.exclude(slot, node)
	_mgr.remove_by_tag(TAG)
	_mgr.spawn(0, Vector2(-5, 0), Vector2.ZERO, 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, TAG, ManagerScript.MOTION_STILL)
	_step(2)
	check_equal(_hits, 1, "the new shot in the old slot hits it")


## The two signals the steps send are an object's that is no Node (`ProjectileManager.Signals`, perf plan
## T4-11): no Node in the tree, listeners heard in the order they connected, and a freed manager
## frees its holder.
func test_the_steps_signals_are_no_nodes_and_die_with_the_manager() -> void:
	var order: Array[int] = []
	var made: ManagerScript = ManagerScript.new()
	var holder: Object = made.shot_ended.get_object()
	check(holder is RefCounted and not holder is Node, "shot_ended's object is no Node")
	check(made.wall_met.get_object() == holder, "both signals are the one holder's")
	made.shot_ended.connect(func(tag: int) -> void: order.append(tag))
	made.shot_ended.connect(func(tag: int) -> void: order.append(tag * 10))
	made.shot_ended.emit(3)
	check_equal(order, [3, 30] as Array[int], "listeners are heard in connection order")
	var walls: Array[int] = []
	made.wall_met.connect(func(caster: int, _at: Vector2, _heading: Vector2, tag: int, shot: int) -> void: walls.append(caster + tag + shot))
	made.wall_met.emit(1, Vector2.ZERO, Vector2.RIGHT, 20, 300)
	check_equal(walls, [321] as Array[int], "wall_met's arguments arrive through the property")
	var ref: WeakRef = weakref(holder)
	holder = null
	made.free()
	check(ref.get_ref() == null, "a freed manager frees the holder of its signals")
