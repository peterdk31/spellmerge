extends "res://tests/support/suite.gd"
## The two behaviours that send a flying shot off its line: curl (`Projectiles.set_curl`) and a
## second look (`set_second_look`), each alone and with the others, and what `threat` foresees of
## them: where such a shot will be, checked against where it then is. The kernel's passes are held to
## the GDScript ones by test_native_kernel.gd.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const DT: float = 1.0 / 60.0
const WIZ: int = 7
const IMP: int = 2
## A bolt's numbers (its card's): 220 px/s, 1.2 s, the default speed curve.
const SPEED: float = 220.0
const LIFE: float = 1.2
const STOP: float = 0.6
const REACH: float = 280.0

var mgr: ManagerScript


func before_each() -> void:
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.actors = own(ActorSeats.table(4, 7)) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(-1000.0, -1000.0, 2000.0, 2000.0))
	root.add_child(mgr)


func _bolt(heading: Vector2 = Vector2.RIGHT, from: Vector2 = Vector2.ZERO, pierce: int = 0) -> int:
	var slot: int = mgr.spawn(WIZ, from, heading * SPEED, LIFE, 4.0, ManagerScript.ACTOR_LAYERS, pierce)
	mgr.set_speed_curve(slot, SpellLimits.SHOT_SPEED_START, SpellLimits.SHOT_SPEED_END, SpellLimits.SHOT_SPEED_EASE)
	return slot


func _foe(at: Vector2, actor: int = IMP) -> Node2D:
	var node := own(Node2D.new()) as Node2D
	node.position = at
	root.add_child(node)
	mgr.add_target(node, 8.0, ManagerScript.ACTOR_LAYERS, actor)
	return node


func _run(steps: int) -> void:
	for n in steps:
		mgr.step(DT)


## Steps until `slot` hangs still (or `most` steps): the steps it took.
func _run_to_stop(slot: int, most: int = 120) -> int:
	for n in most:
		mgr.step(DT)
		if mgr._hold[slot] > 0.0:
			return n + 1
	return -1


# --- Curl -----------------------------------------------------------------------------------


func test_a_curling_shot_turns_the_same_angle_each_step() -> void:
	var slot: int = _bolt()
	check(mgr.set_curl(slot, 2.0), "a flying shot curls")
	_run(30)
	check(absf(mgr.get_velocity_of(slot).angle() - 1.0) < 0.01, "2 radians a second for half a second: %s" % mgr.get_velocity_of(slot).angle())
	var other: int = _bolt()
	mgr.set_curl(other, -2.0)
	_run(30)
	check(absf(mgr.get_velocity_of(other).angle() + 1.0) < 0.01, "and as far the other way")


func test_a_curling_shot_flies_as_far_as_a_straight_one() -> void:
	var straight: int = _bolt()
	var curling: int = _bolt()
	mgr.set_curl(curling, 2.0)
	var far: Array[float] = [0.0, 0.0]
	for n in 60:
		mgr.step(DT)
		far[0] += mgr.get_prev_of(straight).distance_to(mgr.get_position_of(straight))
		far[1] += mgr.get_prev_of(curling).distance_to(mgr.get_position_of(curling))
	check(absf(far[0] - far[1]) < 0.5, "only its heading changes: %s" % [far])


func test_homing_with_a_target_in_sight_steers_a_curling_shot() -> void:
	_foe(Vector2(120.0, -60.0))
	var slot: int = _bolt()
	mgr.set_curl(slot, 2.0)
	mgr.set_homing(slot, 8.0, 200.0)
	_run(40)
	check(not mgr.is_alive(slot), "it hit the foe its curl leads away from")


func test_a_curling_shot_that_returns_flies_straight_home() -> void:
	mgr.set_anchor(WIZ, Vector2.ZERO)
	var slot: int = _bolt()
	mgr.set_curl(slot, 2.0)
	mgr.set_return(slot)
	_run(45)
	check(mgr.get_velocity_of(slot).normalized().dot(mgr.get_position_of(slot).direction_to(Vector2.ZERO)) > 0.999, "on its way back it heads for its caster")
	_run(200)
	check(not mgr.is_alive(slot), "and gets there")


func test_a_falling_shot_curls_no_further_than_it_falls() -> void:
	var slot: int = mgr.spawn(WIZ, Vector2(0.0, -200.0), Vector2(0.0, SPEED), 3.0, 4.0, ManagerScript.ACTOR_LAYERS)
	mgr.set_floor(slot, 100.0)
	mgr.set_curl(slot, 3.0)
	for n in 150:
		if mgr.is_alive(slot):
			var way: Vector2 = mgr.get_velocity_of(slot)
			check(way.y >= absf(way.x) - 0.01, "it always falls more than it drifts")
			mgr.step(DT)
	check(not mgr.is_alive(slot), "it came to its floor line")


func test_curl_is_refused_where_nothing_can_fly_on() -> void:
	check(not mgr.set_curl(999, 2.0), "no shot")
	var slot: int = _bolt()
	check(not (mgr.set_curl(slot, 0.0) or mgr.set_curl(slot, INF)), "and bad numbers")
	mgr.set_curl(slot, 2.0)
	mgr.set_orbit(slot, 40.0, 0.0, 1.0, Vector2.ZERO)
	check_equal(mgr.get_curl_of(slot), 0.0, "circling takes it off")
	check(not mgr.set_curl(slot, 2.0), "and keeps it off")


# --- Second look ----------------------------------------------------------------------------


func test_a_second_look_stops_half_way_along_the_path() -> void:
	var slot: int = _bolt()
	check(mgr.set_second_look(slot, STOP, REACH), "a flying shot takes it")
	check(_run_to_stop(slot) > 0, "it stops")
	check(absf(mgr.get_position_of(slot).x - SPEED * LIFE * 0.5) < 6.0, "at half its 264 pixels: %s" % mgr.get_position_of(slot))
	_run(15)
	check(absf(mgr.get_position_of(slot).x - SPEED * LIFE * 0.5) < 6.0, "and hangs there")


func test_it_turns_to_the_nearest_foe_and_hits_it() -> void:
	_foe(Vector2(130.0, 250.0))
	var near: Node2D = _foe(Vector2(100.0, -120.0))
	var slot: int = _bolt()
	mgr.set_second_look(slot, STOP, REACH)
	_run_to_stop(slot)
	_run(30)
	check(mgr.get_velocity_of(slot).normalized().dot(mgr.get_position_of(slot).direction_to(near.position)) > 0.999, "it has turned to the nearest")
	_run(60)
	check(not mgr.is_alive(slot), "and hits it")


func test_it_aims_once() -> void:
	var foe: Node2D = _foe(Vector2(132.0, 200.0))
	var slot: int = _bolt()
	mgr.set_second_look(slot, STOP, REACH)
	_run_to_stop(slot)
	_run(30)
	var way: Vector2 = mgr.get_velocity_of(slot).normalized()
	foe.position = Vector2(-300.0, 0.0)
	_run(20)
	check(mgr.get_velocity_of(slot).normalized().dot(way) > 0.9999, "a foe that moves after its look is not followed")


func test_what_it_will_do_shows_before_it_goes() -> void:
	_foe(Vector2(132.0, 200.0))
	var slot: int = _bolt()
	mgr.set_second_look(slot, STOP, REACH)
	_run_to_stop(slot)
	var hung: Vector2 = mgr.get_position_of(slot)
	while mgr._hold[slot] > DT:
		mgr.step(DT)
	var crept: Vector2 = mgr.get_position_of(slot) - hung
	check(crept.y > 4.0 and crept.y < 20.0, "it creeps the way it will go before it is let go: %s" % crept)


func test_with_nobody_in_reach_it_goes_straight_on() -> void:
	_foe(Vector2(132.0, 600.0))
	_foe(Vector2(132.0, 60.0), WIZ + 1)
	var slot: int = _bolt()
	mgr.set_second_look(slot, STOP, REACH)
	_run_to_stop(slot)
	_run(60)
	check(mgr.is_alive(slot) and absf(mgr.get_position_of(slot).y) < 0.01 and mgr.get_position_of(slot).x > 200.0, "past its own team's wizard: %s" % mgr.get_position_of(slot))


func test_an_enemys_shot_looks_for_the_nearest_wizard() -> void:
	_foe(Vector2(132.0, 60.0), IMP + 1)
	_foe(Vector2(132.0, -120.0), WIZ)
	var slot: int = mgr.spawn(IMP, Vector2.ZERO, Vector2(SPEED, 0.0), LIFE, 4.0, ManagerScript.ACTOR_LAYERS)
	mgr.set_second_look(slot, STOP, REACH)
	_run_to_stop(slot)
	_run(30)
	check(mgr.get_velocity_of(slot).y < -100.0, "up to the wizard, not down to its fellow: %s" % mgr.get_velocity_of(slot))


func test_its_second_flight_is_a_whole_one() -> void:
	var slot: int = _bolt()
	mgr.set_second_look(slot, STOP, REACH)
	var last: Vector2 = Vector2.ZERO
	for n in 300:
		mgr.step(DT)
		if not mgr.is_alive(slot):
			break
		last = mgr.get_position_of(slot)
	check(last.x > 380.0 and last.x < 420.0, "half a flight, the creep and a whole one: %s" % last)


func test_it_lingers_longer_with_linger() -> void:
	var slot: int = _bolt()
	mgr.set_linger(slot, 0.5)
	mgr.set_second_look(slot, STOP, REACH)
	_run_to_stop(slot)
	check(mgr._hold[slot] > 1.0, "one stop, of both: %s" % mgr._hold[slot])


func test_a_returning_one_looks_before_it_turns_home() -> void:
	mgr.set_anchor(WIZ, Vector2.ZERO)
	var slot: int = _bolt()
	mgr.set_return(slot)
	mgr.set_second_look(slot, STOP, REACH)
	_run_to_stop(slot)
	_run(50)
	check(mgr.get_velocity_of(slot).x > 0.0, "out again after its stop")
	_run(200)
	check(not mgr.is_alive(slot), "and then home")


func test_a_circling_one_goes_the_way_round_to_its_foe() -> void:
	for side: float in [1.0, -1.0]:
		var foe: Node2D = _foe(Vector2(0.0, 0.0))
		var slot: int = _bolt()
		mgr.set_orbit(slot, 60.0, 0.0, 1.0, Vector2.ZERO)
		mgr.set_second_look(slot, STOP, REACH)
		_run_to_stop(slot)
		var angle: float = mgr.get_position_of(slot).angle()
		foe.position = Vector2.from_angle(angle + side) * 60.0
		_run(38)
		check(angle_difference(angle, mgr.get_position_of(slot).angle()) * side > 0.0, "round by the shorter way (%s)" % side)
		foe.queue_free()
		mgr.remove_target(foe)
		mgr.clear()


func test_a_weaving_one_does_not_jump_as_it_turns() -> void:
	_foe(Vector2(132.0, 200.0))
	var slot: int = _bolt()
	mgr.set_spiral(slot, 24.0)
	mgr.set_second_look(slot, STOP, REACH)
	for n in 110:
		mgr.step(DT)
		if mgr.is_alive(slot):
			check(mgr.get_prev_of(slot).distance_to(mgr.get_position_of(slot)) < 14.0, "step %d: %s to %s" % [n, mgr.get_prev_of(slot), mgr.get_position_of(slot)])


func test_a_curling_one_leads_its_aim() -> void:
	for at: Vector2 in [Vector2(140.0, 120.0), Vector2(80.0, -160.0), Vector2(190.0, 30.0)]:
		var foe: Node2D = _foe(at)
		var slot: int = _bolt(Vector2.RIGHT, Vector2.ZERO, 5)
		mgr.set_curl(slot, deg_to_rad(120.0))
		mgr.set_second_look(slot, STOP, REACH)
		var closest: float = INF
		while mgr.is_alive(slot):
			mgr.step(DT)
			if mgr.is_alive(slot):
				closest = minf(closest, Geometry2D.get_closest_point_to_segment(at, mgr.get_prev_of(slot), mgr.get_position_of(slot)).distance_to(at))
		check(closest < 8.0, "its curve lands on the foe at %s: %s off" % [at, closest])
		mgr.remove_target(foe)
		mgr.clear()


func test_a_fresh_shot_has_neither() -> void:
	var slot: int = _bolt()
	mgr.set_curl(slot, 2.0)
	mgr.set_second_look(slot, STOP, REACH)
	mgr.clear()
	var again: int = _bolt()
	check(again == slot and mgr.get_curl_of(again) == 0.0 and mgr._second[again] == 0.0 and mgr._stop_at[again] == 0.5, "nothing left of the slot's last shot")


# --- What `threat` foresees -------------------------------------------------------------------


## When `slot` first comes within `reach` of `point` from now, by stepping on; -1.0 if never within `most`.
func _comes(slot: int, point: Vector2, reach: float, most: float) -> float:
	var t: float = 0.0
	while t < most and mgr.is_alive(slot):
		mgr.step(DT)
		t += DT
		if mgr.get_position_of(slot).distance_to(point) <= reach + 4.0:
			return t
	return -1.0


func test_a_curling_shot_is_foreseen_along_its_curve() -> void:
	# Where it is in half a second, asked now: not on the line it flies along now.
	for rate: float in [2.0, -2.0, 4.0]:
		var scout: int = _bolt()
		mgr.set_curl(scout, rate)
		_run(36)
		var there: Vector2 = mgr.get_position_of(scout)
		mgr.clear()
		var slot: int = _bolt()
		mgr.set_curl(slot, rate)
		_run(6)
		var foreseen: float = mgr.threat(there, 10.0, ActorsScript.TEAM_ENEMIES, IMP, 0.9)
		check(foreseen > 0.0 and mgr.threat_slot == slot, "rate %s: foreseen at %s (%s)" % [rate, there, foreseen])
		check(absf(mgr.threat_away.length() - 1.0) < 0.001, "with a way off its curve")
		var came: float = _comes(slot, there, 10.0, 0.9)
		check(absf(foreseen - came) < 0.2, "about when it comes: %s, came %s" % [foreseen, came])
		mgr.clear()
	var other: int = _bolt()
	mgr.set_curl(other, 4.0)
	_run(6)
	check_equal(mgr.threat(Vector2(170.0, 0.0), 10.0, ActorsScript.TEAM_ENEMIES, IMP, 0.9), -1.0, "and none straight ahead, where it will not come")


func test_a_second_look_is_foreseen_from_the_moment_it_aims() -> void:
	var foe: Vector2 = Vector2(132.0, 90.0)
	_foe(foe)
	var slot: int = _bolt()
	mgr.set_second_look(slot, STOP, REACH)
	_run(4)
	check_equal(mgr.threat(Vector2(200.0, 0.0), 10.0, ActorsScript.TEAM_ENEMIES, IMP, 0.9), -1.0, "beyond its stop it is no threat")
	check(mgr.threat(Vector2(100.0, 0.0), 10.0, ActorsScript.TEAM_ENEMIES, IMP, 0.9) > 0.0, "before it, it is")
	_run_to_stop(slot)
	_run(4)
	check_equal(mgr.threat(foe, 12.0, ActorsScript.TEAM_ENEMIES, IMP, 0.9), -1.0, "still hanging, it threatens nobody yet")
	while mgr._hold[slot] > SpellLimits.SECOND_LOOK_AIM - DT:
		mgr.step(DT)
	var foreseen: float = mgr.threat(foe, 12.0, ActorsScript.TEAM_ENEMIES, IMP, 0.9)
	check(foreseen > 0.0, "once it has aimed its foe foresees it")
	var came: float = _comes(slot, foe, 12.0, 1.5)
	check(absf(foreseen - came) < 0.15, "about when it comes: %s, came %s" % [foreseen, came])


func test_a_lingering_shot_is_foreseen_with_its_stop() -> void:
	var slot: int = mgr.spawn(WIZ, Vector2.ZERO, Vector2(200.0, 0.0), 1.0, 4.0, ManagerScript.ACTOR_LAYERS)
	mgr.set_linger(slot, 0.3)
	_run(12)
	var point := Vector2(140.0, 0.0)
	var foreseen: float = mgr.threat(point, 10.0, ActorsScript.TEAM_ENEMIES, IMP, 1.2)
	var came: float = _comes(slot, point, 10.0, 1.5)
	check(absf(foreseen - came) < 0.1, "its stop counted: %s, came %s" % [foreseen, came])


func test_a_returning_one_is_foreseen_straight_home() -> void:
	mgr.set_anchor(WIZ, Vector2.ZERO)
	var slot: int = mgr.spawn(WIZ, Vector2.ZERO, Vector2(200.0, 0.0), 1.0, 4.0, ManagerScript.ACTOR_LAYERS)
	mgr.set_curl(slot, 1.0)
	mgr.set_return(slot)
	for step in 45:
		mgr.step(DT)
	var at: Vector2 = mgr.get_position_of(slot)
	check(mgr.get_velocity_of(slot).dot(-at) > 0.0, "it is on its way home")
	var on_way: Vector2 = at + mgr.get_velocity_of(slot) * 0.15
	for native: bool in ([true, false] if mgr.is_native() else [false]) as Array[bool]:
		mgr.native = native
		var when: float = mgr.threat(on_way, 1.0, ActorsScript.TEAM_ENEMIES, IMP, 0.5)
		check(absf(when - 0.15) < 0.03, "it comes straight there (native %s): %s" % [native, when])


func test_a_still_shot_keeps_its_curl_until_it_flies() -> void:
	var slot: int = mgr.spawn(WIZ, Vector2.ZERO, Vector2.ZERO, 2.0, 4.0, ManagerScript.ACTOR_LAYERS, -1, 0, ManagerScript.MOTION_STILL)
	check(mgr.set_curl(slot, -1.0), "a still shot takes it")
	mgr.step(DT)
	check_equal(mgr.get_position_of(slot), Vector2.ZERO, "and stays")
	mgr.set_flying(slot, Vector2(100.0, 0.0))
	for step in 30:
		mgr.step(DT)
	check(absf(mgr.get_velocity_of(slot).angle() + 0.5) < 0.01, "then curls as it was told")


func test_both_languages_foresee_the_same() -> void:
	if not mgr.is_native():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026_12_22
	# Past THREAT_GRID_FROM and with many asks a step, so the grid answers too, not only the one pass.
	for n in 400:
		var slot: int = mgr.spawn(WIZ, Vector2(rng.randf_range(-300.0, 300.0), rng.randf_range(-300.0, 300.0)), Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 400.0), rng.randf_range(0.5, 2.0), 4.0, ManagerScript.ACTOR_LAYERS)
		if n % 2 == 0:
			mgr.set_speed_curve(slot, 2.2, 0.2, 1.5)
		if n % 3 != 0:
			mgr.set_curl(slot, rng.randf_range(-6.0, 6.0))
		if n % 4 == 1:
			mgr.set_linger(slot, 0.3)
		if n % 5 < 3:
			mgr.set_second_look(slot, 0.4, 250.0)
		if n % 7 == 0:
			mgr.set_return(slot)
	_foe(Vector2(50.0, 50.0))
	var found: int = 0
	for step in 60:
		mgr.step(DT)
		for ask in 12:
			var point := Vector2(rng.randf_range(-300.0, 300.0), rng.randf_range(-300.0, 300.0))
			mgr.native = true
			var a: float = mgr.threat(point, 9.0, ActorsScript.TEAM_ENEMIES, IMP, 0.9)
			var slot: int = mgr.threat_slot
			var away: Vector2 = mgr.threat_away
			mgr.native = false
			var b: float = mgr.threat(point, 9.0, ActorsScript.TEAM_ENEMIES, IMP, 0.9)
			found += 1 if a > 0.0 else 0
			if not (a == b and slot == mgr.threat_slot and away == mgr.threat_away):
				check(false, "step %d at %s: kernel %s %d %s, GDScript %s %d %s" % [step, point, a, slot, away, b, mgr.threat_slot, mgr.threat_away])
				return
		mgr.native = true
	check(found > 100, "the asks found shots: %d" % found)
