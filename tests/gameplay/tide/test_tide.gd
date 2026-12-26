extends "res://tests/support/suite.gd"
## The tide area (gameplay/tide, BJ1): when a wave comes and how far, whom it carries and whom it lets
## be, what it does to shots, fire and the floor, and what an AI sees of it.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const TideScript := preload("res://gameplay/tide/tide.gd")
const CoverScript := preload("res://gameplay/cover/cover.gd")
const EventsScript := preload("res://core/events/events.gd")
const FLOOR: CoverKind = preload("res://content/cover/floor/floor.tres")

const DT: float = 1.0 / 60.0
## The room: the sea on its left, the sand from x 32 in.
const ROOM: Rect2 = Rect2(0.0, 0.0, 480.0, 160.0)

var _world: Fixture
var _tide: TideScript
var _cover: CoverScript
var _data: RoomTide
var _layout: Node2D
## Every `tide_told`: [room, reaches, seconds].
var _told: Array = []


func before_each() -> void:
	_world = Fixture.new(root)
	_told = []
	_world.bus.tide_told.connect(func(room: int, _t: RoomTide, _c: Vector2, _i: Vector2, _a: Vector2, reaches: PackedFloat32Array, seconds: float) -> void: _told.append([room, reaches, seconds]))
	_data = RoomTide.new()
	_data.edge = 32.0
	_data.reach = 256.0
	_data.wobble = 32.0
	_data.every = 5.0
	_data.spread = 1.0
	_data.stands = 2.0
	_layout = Node2D.new()
	var field := CoverField.new()
	field.kind = FLOOR.id
	field.offset_right = ROOM.end.x
	field.offset_bottom = ROOM.end.y
	_layout.add_child(field)
	_cover = CoverScript.new()
	_wire(_cover)
	_cover.use_kinds([FLOOR] as Array[CoverKind])
	root.add_child(_cover)
	_tide = TideScript.new()
	_wire(_tide)
	root.add_child(_tide)
	_world.bus.room_built.emit(&"none", 0, _layout)
	_tide.lay_shore(0, TideShore.at(_data, ROOM))
	_world.bus.room_entered.emit(&"none", 0)


func after_each() -> void:
	_tide.free()
	_cover.free()
	_layout.free()
	_world.free_all()


func _wire(area: Node) -> void:
	area.set(&"events", _world.bus)
	area.set(&"actors", _world.table)
	area.set(&"registry", _world.registry)
	area.set(&"projectiles", _world.projectiles)
	area.set(&"sim", Sim.seeded(7))


func _run() -> TideRun:
	return _tide.run_of(0)


## A tick of the whole: the shots, the bodies, the floor, the tide, in the Tick's order.
func _step(count: int = 1) -> void:
	for i in count:
		_world.projectiles.step(DT)
		_world.combat.step(DT)
		for body in _world.actors:
			if is_instance_valid(body) and not body.is_dying():
				body.step(DT)
				if body.mover != null:
					body.move(DT)
		_cover.step(DT)
		_tide.step(DT)


## Steps until the foam sets out, then until the wave breaks (`broken`).
func _until(broken: bool) -> void:
	for i in 60 * 10:
		if _run().phase == TideRun.Phase.COMING and (not broken or _run().is_breaking()):
			return
		_step()
	check(false, "a wave came within ten seconds")


## Steps the wave coming in to its end.
func _through() -> void:
	_until(true)
	for i in 60 * 5:
		if _run().phase == TideRun.Phase.REST:
			return
		_step()
	check(false, "the wave ended within five seconds")


func _walker(at: Vector2) -> Actor:
	return _world.actor(at, [&"health", &"hurtbox", &"mover"] as Array[StringName], Fixture.Scripted.new())


func test_a_wave_comes_after_its_wait_and_is_warned_of() -> void:
	check(_run().wait >= 4.0 and _run().wait <= 6.0, "the wait is the data's, give or take its spread: %s" % _run().wait)
	var ticks: int = 0
	while _run().phase == TideRun.Phase.REST:
		_step()
		ticks += 1
	check(absf(float(ticks) * DT - _tide.sim.chance_range(TideScript.WAIT, 0, 0, 4.0, 6.0)) < 2.0 * DT, "the foam sets out when the wait is over")
	check_equal(_told.size(), 1, "told once")
	ticks = 0
	while not _run().is_breaking():
		_step()
		ticks += 1
	check(absf(float(ticks) * DT - _data.warn) < 2.0 * DT, "the wave breaks two seconds after its foam: %d ticks" % ticks)
	_through()
	check_equal(_told.size(), 1, "one word tells the whole wave")


func test_its_lanes_bend_within_the_data() -> void:
	_until(false)
	var reaches: PackedFloat32Array = _told[0][1]
	check_equal(reaches.size(), 10, "a lane every cell of the shore")
	var least: float = INF
	var most: float = 0.0
	for reach in reaches:
		least = minf(least, reach)
		most = maxf(most, reach)
	check(least >= 224.0 and most <= 256.0 and most > least, "from %s to %s" % [least, most])


func test_a_lane_stops_at_a_wall() -> void:
	_world.projectiles.grid().add_wall(Rect2(128.0, 32.0, 16.0, 32.0))
	_until(false)
	var reaches: PackedFloat32Array = _told[0][1]
	check(absf(reaches[2] - 96.0) < 9.0, "up to the wall: %s" % reaches[2])
	check(reaches[6] > 200.0, "the lanes beside it run on")


func test_it_carries_everyone_it_meets_a_few_steps_inland() -> void:
	var near: Actor = _walker(Vector2(80.0, 40.0))
	var also: Actor = _walker(Vector2(120.0, 120.0))
	var beyond: Actor = _walker(Vector2(400.0, 80.0))
	_through()
	_step(30)
	for body: Actor in [near, also]:
		var far: float = body.place().x - (80.0 if body == near else 120.0)
		check(far > 64.0 and far < 160.0, "carried %s px" % far)
	check_equal(beyond.place(), Vector2(400.0, 80.0), "past its reach, nobody moves")
	check_equal(near.health.health, near.health.max_health, "it hurts nobody")


func test_it_never_stacks_its_push() -> void:
	var body: Actor = _walker(Vector2(80.0, 40.0))
	_until(true)
	for i in 120:
		_step()
		check(_world.combat.knockback_of(body).length() <= _data.push + 0.01, "never faster than its push")


func test_nobody_is_carried_into_a_hole() -> void:
	_world.projectiles.grid().set_holes([Rect2(160.0, 0.0, 48.0, 160.0)] as Array[Rect2])
	var bodies: Array[Actor] = []
	for i in 7:
		bodies.append(_walker(Vector2(48.0 + float(i) * 16.0, 16.0 + float(i) * 18.0)))
	_until(true)
	for i in 200:
		_step()
		for body in bodies:
			check(not _world.projectiles.grid().is_hole(body.place()), "over the floor at %s" % body.place())
	check(bodies[0].place().x > 60.0, "it was carried up to it")


func test_nobody_is_carried_into_a_wall_or_a_prop() -> void:
	_world.projectiles.grid().add_wall(Rect2(160.0, 0.0, 16.0, 80.0))
	_world.prop(Vector2(160.0, 130.0))
	var by_wall: Actor = _walker(Vector2(120.0, 40.0))
	var by_prop: Actor = _walker(Vector2(120.0, 122.0))
	_through()
	_step(30)
	for body: Actor in [by_wall, by_prop]:
		check(not _world.projectiles.grid().circle_blocked(body.place(), 4.0), "it stands clear at %s" % body.place())


func test_it_lets_be_who_is_down() -> void:
	var down: Actor = _walker(Vector2(80.0, 40.0))
	down.set_down(true)
	_through()
	check_equal(down.place(), Vector2(80.0, 40.0), "down: it lies where it lay")


func test_it_lets_be_who_is_in_the_air() -> void:
	var up: Actor = _walker(Vector2(80.0, 40.0))
	var washed: Array[Node] = []
	_world.bus.body_washed.connect(func(target: Node, _way: Vector2, _speed: float) -> void: washed.append(target))
	_until(true)
	_world.table.body_flags[up.id] |= _world.table.FLAG_AIR
	for i in 60:
		_tide.step(DT)
	check(washed.is_empty(), "in the air: over the wave")
	_world.table.body_flags[up.id] &= ~_world.table.FLAG_AIR


## Several shores' waves at once each wash every shot in them, fast ones flying at them too.
func test_three_seas_at_once_leave_no_shot() -> void:
	for number in [1, 2] as Array[int]:
		_tide.lay_shore(number, TideShore.at(_data, Rect2(0.0, 200.0 * number, 480.0, 160.0)))
	_until(false)
	for number in 3:
		var run: TideRun = _tide.run_of(number)
		run.clock = run.wait if run.phase == TideRun.Phase.REST else 0.0
	_step()
	for number in 3:
		_tide.run_of(number).clock = _data.warn + 0.4
	var slots: Array[int] = []
	for number in 3:
		for i in 9:
			# Seaward from past the front, far faster than the wave.
			slots.append(_world.projectiles.spawn(0, Vector2(200.0 + float(i) * 4.0, 200.0 * number + 16.0 + float(i) * 14.0), Vector2(-1200.0, 0.0), 20.0))
	_step(6)
	for slot in slots:
		check(not _world.projectiles.is_alive(slot), "shot %d is gone" % slot)


func test_a_restore_tells_the_sea_as_it_is() -> void:
	_tide.rebuild_derived()
	check(_told.size() == 1 and (_told[0][1] as PackedFloat32Array).is_empty(), "at rest: no lanes")
	_until(true)
	_told.clear()
	_tide.rebuild_derived()
	check(_told.size() == 1 and _told[0][2] == _run().clock and not (_told[0][1] as PackedFloat32Array).is_empty(), "coming in: from where it is")


func test_it_washes_the_shots_off_the_sand() -> void:
	_until(true)
	var in_it: Array[int] = []
	for i in 8:
		in_it.append(_world.projectiles.spawn(0, Vector2(60.0 + float(i) * 10.0, 16.0 + float(i) * 16.0), Vector2(-20.0 if i % 2 == 0 else 60.0, 0.0), 20.0))
	var beyond: int = _world.projectiles.spawn(0, Vector2(330.0, 80.0), Vector2(0.0, 1.0), 20.0)
	var rune: int = _world.projectiles.spawn(0, Vector2(100.0, 80.0), Vector2.ZERO, 20.0, 4.0, 2, 0, 0, 1)
	_through()
	for slot in in_it:
		check(not _world.projectiles.is_alive(slot), "a flying shot in it is gone")
	check(_world.projectiles.is_alive(beyond), "one past its reach flies on")
	check(_world.projectiles.is_alive(rune), "what lies on the floor stays")


func _floor_state(at: Vector2) -> StringName:
	return FLOOR.states[_cover.state_at(_cover.layout.cell_of(at))].state_id


func test_it_leaves_the_sand_soaked() -> void:
	_through()
	_step(20)
	check_equal(_floor_state(Vector2(100.0, 80.0)), &"wet", "the floor's own water")
	check_equal(_floor_state(Vector2(400.0, 80.0)), &"dry", "dry past its reach")
	check_equal(_floor_state(Vector2(16.0, 80.0)), &"dry", "the sea itself is no floor of its")
	_world.bus.floor_touched.emit(0, &"lightning", Vector2(100.0, 80.0), 8.0, 0)
	_step(2)
	check_equal(_floor_state(Vector2(100.0, 80.0)), &"live", "lightning runs through it")


func test_the_sea_takes_its_water_back() -> void:
	_data.every = 20.0
	_data.stands = 3.0
	_through()
	_world.bus.floor_touched.emit(0, &"water", Vector2(200.0, 80.0), 4.0, 0)
	_step(60)
	_world.bus.floor_touched.emit(0, &"frost", Vector2(100.0, 40.0), 4.0, 0)
	_step(20)
	check_equal(_floor_state(Vector2(100.0, 80.0)), &"wet", "it stands for a while")
	_step(120)
	check_equal(_floor_state(Vector2(100.0, 80.0)), &"dry", "then the sea has drawn back")
	check_equal(_floor_state(Vector2(200.0, 80.0)), &"wet", "a spell's water since then is not the sea's")
	check_equal(_floor_state(Vector2(100.0, 40.0)), &"ice", "nor is its ice")
	_run().clock = _run().wait
	_through()
	_step(60)
	_world.bus.floor_touched.emit(0, &"lightning", Vector2(100.0, 80.0), 8.0, 0)
	_step(290)
	check_equal(_floor_state(Vector2(100.0, 80.0)), &"dry", "nor does lightning keep the sea's water")
	_data.stands = 0.0
	_run().clock = _run().wait
	_through()
	_step(240)
	check_equal(_floor_state(Vector2(100.0, 80.0)), &"wet", "standing 0 it lasts as long as any water")


func test_the_farthest_water_goes_first() -> void:
	_data.every = 20.0
	_data.stands = 3.0
	_through()
	var near := Vector2(40.0, 80.0)
	var far: Vector2 = near
	while _floor_state(far + Vector2(16.0, 0.0)) == &"wet":
		far.x += 16.0
	check(far.x > near.x + 32.0, "the wave wet several rows (%s)" % far)
	for tick in 400:
		if _floor_state(far) != &"wet":
			break
		_step(1)
	check(_floor_state(far) != &"wet" and _floor_state(near) == &"wet", "inland it goes, by the sea it stands")


func test_the_sea_draws_back_the_way_its_last_wave_came() -> void:
	var caller: Actor = _walker(Vector2(400.0, 20.0))
	caller.room = 0
	var from_right: RoomTide = _called(RoomTide.Shore.RIGHT)
	from_right.element = &"water"
	from_right.reach = 200.0
	from_right.every = 20.0
	from_right.stands = 3.0
	var from_left: RoomTide = _called(RoomTide.Shore.LEFT)
	from_left.every = 20.0
	_world.bus.tides_called.emit(caller.id, [from_right, from_left] as Array[RoomTide])
	_through()
	check(_run().tide == from_left, "the next wave is from the left")
	var wetted := Vector2(400.0, 80.0)
	_step(20)
	check_equal(_floor_state(wetted), &"wet", "the right is soaked")
	_world.bus.enemy_died.emit(EventsScript.NO_PLAYER, caller, caller.place(), -1)
	_step(240)
	check_equal(_floor_state(wetted), &"dry", "and let go, its caller dead since")


func test_a_wave_from_the_right_goes_back_to_the_right() -> void:
	var caller: Actor = _walker(Vector2(400.0, 20.0))
	caller.room = 0
	var called: RoomTide = _called(RoomTide.Shore.RIGHT)
	called.element = &"water"
	called.reach = 200.0
	called.every = 20.0
	called.stands = 3.0
	_world.bus.tides_called.emit(caller.id, [called] as Array[RoomTide])
	var gone: Array[float] = []
	var hear := func(_room: int, _element: StringName, at: PackedVector2Array) -> void: gone.append(at[0].x)
	_world.bus.floor_drained.connect(hear)
	_through()
	_step(400)
	_world.bus.floor_drained.disconnect(hear)
	var sorted: Array[float] = gone.duplicate()
	sorted.sort()
	check(gone.size() > 3 and gone == sorted, "its farthest rows, on the left, go first (%s)" % [gone])


func test_the_sea_takes_its_water_back_while_a_body_calls_the_other_side() -> void:
	_data.every = 20.0
	_data.stands = 3.0
	_through()
	check_equal(_floor_state(Vector2(100.0, 80.0)), &"wet", "the room's own wave left its water")
	var caller: Actor = _walker(Vector2(400.0, 80.0))
	caller.room = 0
	var called: RoomTide = _called(RoomTide.Shore.RIGHT)
	called.every = 20.0
	_world.bus.tides_called.emit(caller.id, [called] as Array[RoomTide])
	_run().wait = 20.0
	_step(240)
	check(_run().phase == TideRun.Phase.REST and _run().tide == called, "the next wave is the caller's")
	check_equal(_floor_state(Vector2(100.0, 80.0)), &"dry", "the water of the wave before it still goes, on its own side")


func test_it_puts_out_fire() -> void:
	_world.bus.floor_touched.emit(0, &"oil", Vector2(140.0, 80.0), 24.0, 0)
	_step(30)
	_world.bus.floor_touched.emit(0, &"fire", Vector2(140.0, 80.0), 8.0, 0)
	_run().clock = _run().wait
	_step(2)
	_run().clock = _data.warn
	var burning: Actor = _walker(Vector2(80.0, 40.0))
	_world.combat.apply_status(0, burning, &"burn", 30.0, 1.0)
	_through()
	_step(60)
	check_equal(_world.combat.status_left(burning, &"burn"), 0.0, "whoever burnt is out")
	check(not FLOOR.states[_cover.state_at(_cover.layout.cell_of(Vector2(140.0, 80.0)))].is_danger(), "nor does the floor burn: %s" % _floor_state(Vector2(140.0, 80.0)))


func _look(at: Vector2) -> CoverSight:
	var sight := CoverSight.new()
	_world.bus.cover_danger_looked.emit(0, at, 64.0, sight)
	return sight


func test_an_ai_sees_the_wave_from_its_foam_until_it_has_passed() -> void:
	check(not _look(Vector2(100.0, 80.0)).harms(Vector2(100.0, 80.0)), "at rest the sand is safe")
	_until(false)
	var sight: CoverSight = _look(Vector2(100.0, 80.0))
	check(sight.harms(Vector2(100.0, 80.0)), "in the foam's reach it is not")
	check(sight.harms(Vector2(70.0, 80.0)), "nor toward the sea")
	check(not sight.harms(Vector2(156.0, 80.0)), "inland is the way out")
	check(not _look(Vector2(400.0, 80.0)).harms(Vector2(400.0, 80.0)), "past its reach it is safe")
	_until(true)
	while _run().front() < 200.0:
		_step()
	check(not _look(Vector2(100.0, 80.0)).harms(Vector2(100.0, 80.0)), "once the wave is by, safe again")


func test_a_mirrored_room_mirrors_its_sea() -> void:
	var plain := TideShore.at(_data, ROOM)
	var turned := TideShore.at(_data, ROOM, PieceShape.MIRROR_X)
	check_equal(plain.point_at(0, 0.0), Vector2(32.0, 8.0), "the sea on the left")
	check_equal(turned.point_at(0, 0.0), Vector2(448.0, 8.0), "on the right")
	check_equal(turned.far_of(Vector2(400.0, 8.0)), 48.0, "running in the other way")
	_data.side = RoomTide.Shore.BOTTOM
	var up := TideShore.at(_data, ROOM)
	check_equal(up.lanes, 30, "a lane a column from below")
	check_equal(up.far_of(Vector2(8.0, 100.0)), 28.0, "running up")


func test_two_machines_run_the_same_waves() -> void:
	_until(false)
	var first: PackedFloat32Array = _run().reaches.duplicate()
	_through()
	var wait: float = _run().wait
	_world.bus.room_entered.emit(&"none", 0)
	_until(false)
	check_equal(_run().reaches, first, "the same bend")
	_through()
	check_equal(_run().wait, wait, "the same wait")


func test_the_data_says_what_is_wrong() -> void:
	_data.stands = 4.0
	check_equal(_data.problems("x").size(), 1, "its water must be gone before the next foam")
	_data.stands = 0.0
	check_equal(_data.problems("room"), PackedStringArray(), "sound")
	_data.push = 300.0
	_data.edge = 20.0
	_data.warn = 0.0
	check_equal(_data.problems("room").size(), 3, "a wave slower than its push, an edge off the cells, no warning")
	_data.warn = 2.0
	_data.spread = _data.every - 1.0
	check_equal(_data.problems("room").size(), 3, "a wave before the last one's water is gone")


func test_a_tide_at_rest_only_counts() -> void:
	_step(10)
	check(_run().reaches.is_empty() and _told.is_empty(), "nothing laid, nothing told")


# --- Called waves (BJ7) ------------------------------------------------------------------

## A wave from `side` that crosses the whole room, a second after the last.
func _called(side: RoomTide.Shore, flattens: StringName = &"") -> RoomTide:
	var tide := RoomTide.new()
	tide.side = side
	tide.edge = 32.0
	tide.reach = 432.0
	tide.wobble = 0.0
	tide.every = 2.0
	tide.spread = 0.0
	tide.warn = 1.0
	tide.push = 60.0
	tide.element = &""
	tide.flattens = flattens
	return tide


func _look_out(at: Vector2) -> TideLook:
	var look := TideLook.new()
	_world.bus.tide_looked.emit(0, at, look)
	return look


func test_a_body_calls_the_waves_from_both_sides_in_turn() -> void:
	var caller: Actor = _walker(Vector2(240.0, 80.0))
	caller.room = 0
	var both: Array[RoomTide] = [_called(RoomTide.Shore.LEFT), _called(RoomTide.Shore.RIGHT)]
	_world.bus.tides_called.emit(caller.id, both)
	check_equal(_run().wait, RoomTide.LEAVE, "the first at once")
	var ways := PackedVector2Array()
	for i in 3:
		_until(false)
		ways.append(_look_out(Vector2(240.0, 80.0)).way)
		_through()
	check_equal(ways, PackedVector2Array([Vector2.RIGHT, Vector2.LEFT, Vector2.RIGHT]), "from the left, the right, the left")
	_world.bus.enemy_died.emit(EventsScript.NO_PLAYER, caller, caller.place(), -1)
	check(_run().tide == _data and _run().caller == -1, "its caller dead, the sea is the room's own")


func test_a_wave_coming_in_as_others_are_called_runs_out_first() -> void:
	var caller: Actor = _walker(Vector2(400.0, 80.0))
	_until(true)
	caller.room = 0
	_world.bus.tides_called.emit(caller.id, [_called(RoomTide.Shore.RIGHT)] as Array[RoomTide])
	check(_run().tide == _data and _run().is_breaking(), "it is the wave it was")
	_through()
	check(_run().tide.side == RoomTide.Shore.RIGHT, "then theirs")


## A called wave that crosses the whole room still comes in as its caller dies: from then on the floor past
## the room's own reach is dry for good (the last gate opens there).
func test_its_caller_dead_the_room_is_washed_by_its_own_waves_alone() -> void:
	var caller: Actor = _walker(Vector2(240.0, 80.0))
	caller.room = 0
	_world.bus.tides_called.emit(caller.id, [_called(RoomTide.Shore.LEFT)] as Array[RoomTide])
	_until(false)
	check(_look_out(Vector2(400.0, 80.0)).washed, "called, the waves reach it")
	_world.bus.enemy_died.emit(EventsScript.NO_PLAYER, caller, caller.place(), -1)
	var look: TideLook = _look_out(Vector2(400.0, 80.0))
	check(not look.washed, "the caller dead, the room's own waves do not")
	check(look.until < INF, "but the one coming in is still looked out for")
	check(_look_out(Vector2(132.0, 80.0)).washed, "the room's own reach is washed as ever")


func test_whoever_looks_out_knows_when_the_wave_is_there() -> void:
	var at := Vector2(132.0, 80.0)
	var look: TideLook = _look_out(at)
	check_equal(look.way, Vector2.RIGHT, "the way it runs")
	var steps: int = 0
	while _run().front() < 100.0:
		_step()
		steps += 1
	check(absf(steps * DT - look.until) < 0.05, "%.2f s, told %.2f" % [steps * DT, look.until])
	check_equal(_look_out(Vector2(470.0, 80.0)).until, INF, "past its reach it never comes")
	check_equal(_look_out(Vector2(900.0, 80.0)).until, INF, "nor in another room")


func test_a_wave_flattens_the_props_it_comes_over() -> void:
	var thicket: PropBase = load("res://content/props/thicket/thicket.tres")
	var near: Actor = _world.add(PropBody.make(thicket), Vector2(100.0, 80.0))
	var other: Actor = _world.prop(Vector2(200.0, 80.0))
	var caller: Actor = _walker(Vector2(300.0, 80.0))
	caller.room = 0
	_world.bus.tides_called.emit(caller.id, [_called(RoomTide.Shore.LEFT, &"flat")] as Array[RoomTide])
	_until(false)
	check_equal(near.state_triggers.state_id(), &"thick", "not by the foam")
	_through()
	check_equal(near.state_triggers.state_id(), &"flat", "it lies flat")
	check(is_instance_valid(other) and not other.is_dying(), "one with no such state stands")
	_step(60 * 5)
	check_equal(near.state_triggers.state_id(), &"flat", "and stays so")


func test_a_boss_that_stands_up_is_told_where_the_sea_lies() -> void:
	var boss: Actor = _world.actor(Vector2(200.0, 80.0), [&"health"] as Array[StringName], Fixture.Scripted.new())
	boss.room = 0
	_told.clear()
	_world.bus.boss_shown.emit(boss.id, "", "", PackedFloat32Array(), false)
	check_equal(_told.size(), 1, "before the first wave")
	check(_told.size() == 1 and (_told[0][1] as PackedFloat32Array).is_empty(), "with no lanes")
	var marks: LineMarks = own(LineMarks.new()) as LineMarks
	var shore: TideShore = _tide.shore_of(0)
	marks.take_tide(shore.tide, shore.corner, shore.inland, shore.along, _told[0][1], _told[0][2])
	check(marks.is_wet(Vector2(10.0, 80.0)) and not marks.is_wet(Vector2(200.0, 80.0)), "the sea is water, the sand is not")


## A cove's line (`RoomTide.coast`): straight between its places, turned over with the room, and never past `longest`.
func test_a_coast_bends_the_lanes_and_turns_with_the_room() -> void:
	var tide := RoomTide.new()
	check_equal(tide.coast_at(0.3), 0.0, "a straight shore")
	tide.side = RoomTide.Shore.BOTTOM
	tide.coast = PackedFloat32Array([-40.0, 0.0, 60.0])
	check_equal([tide.coast_at(0.0), tide.coast_at(0.25), tide.coast_at(1.0)], [-40.0, -20.0, 60.0], "by its places")
	check_equal(tide.longest(), tide.reach + 60.0, "its farthest lane")
	var plain := TideShore.at(tide, Rect2(0.0, 0.0, 640.0, 400.0), 0)
	var turned := TideShore.at(tide, Rect2(0.0, 0.0, 640.0, 400.0), PieceShape.MIRROR_X)
	var upside := TideShore.at(tide, Rect2(0.0, 0.0, 640.0, 400.0), PieceShape.MIRROR_Y)
	for lane in plain.lanes:
		check(absf(turned.coast_of(lane) - plain.coast_of(plain.lanes - 1 - lane)) < 0.01, "lane %d, turned across" % lane)
		check(absf(upside.coast_of(lane) - plain.coast_of(lane)) < 0.01, "lane %d, turned down: the shore runs the same way" % lane)


## A wave runs as far as its coast says, lane by lane, and so whoever looks out is told, at rest and as it comes.
func test_a_wave_comes_in_as_its_cove() -> void:
	_data.wobble = 0.0
	_data.coast = PackedFloat32Array([-64.0, 64.0, -64.0])
	for mirror: int in [0, PieceShape.MIRROR_X, PieceShape.MIRROR_Y]:
		_tide.lay_shore(0, TideShore.at(_data, ROOM, mirror))
		var shore: TideShore = _tide.shore_of(0)
		var middle: int = shore.lanes / 2
		var only_there: float = _data.reach + 24.0
		check(_look_out(shore.point_at(middle, only_there)).until < INF, "mirror %d: the cove's bottom waits for it" % mirror)
		check_equal(_look_out(shore.point_at(0, only_there)).until, INF, "mirror %d: its arm does not" % mirror)
		_until(false)
		for lane in shore.lanes:
			check(absf(_run().reaches[lane] - _data.reach - shore.coast_of(lane)) < 1.0, "mirror %d: lane %d runs %.1f" % [mirror, lane, _run().reaches[lane]])
		check(_run().reaches[middle] > _run().reaches[0] + 80.0, "mirror %d: farthest in the middle" % mirror)
		_through()


func test_a_coast_that_ends_in_the_sea_is_wrong() -> void:
	var tide := RoomTide.new()
	tide.coast = PackedFloat32Array([0.0, -tide.reach])
	check(not tide.problems("x").is_empty(), "no lane ends in the sea")
