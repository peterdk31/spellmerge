extends "res://tests/support/continue_suite.gd"
## A saved world run goes on (run saves RS3, docs/milestones/run-saves.md): a run of the world is played from
## room to room, told for a save as each is entered; a fresh game made from the bytes alone has every door,
## key, pocket, prop and thing on the ground as it was, its party where it came in, and is told the same at
## the next room as the run that went on.


func _map() -> BiomeMap:
	return flow.biome.map


func _start(players: int, run_seed: int = 5) -> void:
	_start_run(FlowScript.DEFAULT_RUN_ID, players, run_seed)


## The rooms of the first place in the order a party may walk them: from the start room, the boss's last.
func _way() -> PackedInt32Array:
	var found := PackedInt32Array([0])
	var at: int = 0
	while at < found.size():
		for next: int in _map().neighbours(found[at]):
			if next < _map().first_room(1) and not found.has(next):
				found.append(next)
		at += 1
	var boss: int = flow.world_joins.bosses.rooms[0]
	found.remove_at(found.find(boss))
	found.append(boss)
	return found.slice(1)


## The whole party comes into `room`, whatever shuts it opened first; its fight, if it has one, is won.
func _visit(room: int, players: int, win: bool = true) -> void:
	var grid: RoomGrid = flow.projectiles.grid()
	if flow.locks.rule_of(room) != LockDoors.RULE_NONE:
		flow.locks.open(room, grid)
	if flow.gates.rule_of(room) != GatherDoors.RULE_NONE:
		flow.gates.open(room, grid)
	for seat in players:
		_wizard(seat).health.invincible = true
		events.map_teleport_requested.emit(seat, room)
	var spot: Vector2 = MapTeleport.spot_in(flow.biome.room_places(room), flow.biome.room_rect(room))
	for _at in 120:
		if flow.call(&"_ready_to_move", spot):
			break
		tick.run(DT)
	for seat in players:
		_wizard(seat).set_place(spot + Vector2(20.0 * seat, 0.0))
	for _at in 60:
		if flow.life.has(room, RoomLife.ENTERED):
			break
		tick.run(DT)
	check(flow.life.has(room, RoomLife.ENTERED), "room %d (%s) is entered" % [room, _map().room_kinds[room]])
	if win:
		_win(room)


func _win(room: int) -> void:
	for _at in 900:
		if flow.life.has(room, RoomLife.CLEARED) or not flow.life.has(room, RoomLife.STARTED):
			break
		flow.stand_all_now()
		for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(foe):
				(foe as Actor).die(-1)
		tick.run(DT)
	_ticks(30)


func _check_goes_on(players: int, rooms: int) -> void:
	_start(players)
	_give_things()
	var way: PackedInt32Array = _way()
	for at in rooms:
		_visit(way[at], players)
	check_equal(_told.size(), rooms, "told at each new room: %s" % [_rooms])
	var saved: PackedByteArray = _told[rooms - 2]
	var next: PackedByteArray = _told[rooms - 1]
	_fresh()
	_told.clear()
	_continue(saved, players)
	for seat in players:
		check_equal(_wizard(seat).room, way[rooms - 2], "in the room it was saved in")
	for _at in 60:
		if not _told.is_empty():
			break
		tick.run(DT)
	check_equal(_told.size(), 1, "it is told again as it enters it")
	if _told.size() != 1:
		return
	_check_same(saved, _told[0], "the same as it was saved")
	for seat in players:
		_wizard(seat).health.invincible = true
	_win(way[rooms - 2])
	_visit(way[rooms - 1], players)
	check_equal(_told.size(), 2, "it plays on to the next room")
	_check_same(next, _told[1], "the same as the run that went on")


func test_a_world_goes_on_the_same() -> void:
	_check_goes_on(1, 4)


func test_a_world_of_two_goes_on_the_same() -> void:
	_check_goes_on(2, 3)


## Left in a boss's fight, the run goes on at that fight's start: the gate behind the party open, the boss whole.
func test_a_boss_s_fight_begins_again() -> void:
	_start(1)
	var way: PackedInt32Array = _way()
	var boss_room: int = way[way.size() - 1]
	_visit(way[0], 1)
	_visit(boss_room, 1, false)
	_ticks(60)
	var saved: PackedByteArray = _told[1]
	_fresh()
	_continue(saved, 1)
	_ticks(90)
	check_equal(_wizard(0).room, boss_room, "in the boss's room")
	check(flow.gates.is_open(boss_room), "its gate is open")
	check(flow.life.has(boss_room, RoomLife.STARTED) and flow.life.has(boss_room, RoomLife.SEALED), "the fight has begun and shut the room")
	var whole: bool = false
	for foe: Node in flow.get(&"_enemies"):
		var body := foe as Actor
		whole = whole or (body.data.boss and body.health.health == body.health.max_health)
	check(whole, "the boss stands, whole")
	_win(boss_room)
	check(flow.life.has(boss_room, RoomLife.CLEARED), "and can be beaten")


## The walls and stones of the continued world are what its state says and no more: nothing the run's start laid
## is left in the way.
func test_the_ground_is_laid_once() -> void:
	_start(1)
	_visit(_way()[0], 1)
	_fresh()
	var laid: Array[PackedByteArray] = []
	# As the saved run is put back, before the laying lays any of it again.
	var on_given: Callable = func(_checkpoint: RunCheckpoint) -> void:
		var grid: RoomGrid = flow.projectiles.grid()
		laid.append(_walls_of(grid))
		flow.biome.relay_grid()
		flow.call(&"_retell_grid")
		laid.append(_walls_of(grid))
	events.run_checkpoint_given.connect(on_given)
	_continue(_told[0], 1)
	events.run_checkpoint_given.disconnect(on_given)
	check(laid.size() == 2 and laid[0].size() > 0, "the world is laid")
	var twice: int = 0
	for cell in laid[0].size():
		twice += 1 if laid[0][cell] != laid[1][cell] else 0
	check_equal(twice, 0, "no cell's stones differ from one laying of them")


## The grid's wall cells now, copied for good (the kernel writes into the grid's own, so a shared copy would change
## with them).
func _walls_of(grid: RoomGrid) -> PackedByteArray:
	var cells: PackedByteArray = (grid.get(&"_wall_cells") as PackedByteArray).duplicate()
	cells.append(0)
	return cells


## What a player would look for in a world they come back to: everything they did in it.
func test_what_was_done_in_the_world_is_there() -> void:
	_start(1)
	var way: PackedInt32Array = _way()
	for room: int in way:
		_visit(room, 1)
	var broken: Vector2i = _change_a_prop(&"")
	var lit: Vector2i = _change_a_prop(&"other")
	var shard: int = flow.pockets.free_shard_pocket(_map())
	if shard >= 0:
		_visit_again(way[0])
		events.pocket_open_requested.emit(_wizard(0).id, _wizard(0).place(), ItemKinds.CARD, &"bolt")
		_ticks(2)
		check(flow.pockets.is_open(shard), "a pocket opens")
	events.loot_drop_requested.emit(ItemStack.card(&"bolt", 1, 3), _wizard(0).place() + Vector2(0.0, 40.0), 0)
	_ticks(2)
	var next: int = _next_place_room()
	check(next > 0, "the boss is down, so the way to another place is open")
	flow.graves.dig(-1, way[0], flow.biome.room_rect(way[0]).get_center(), _burial(), false)
	flow.graves.told[0] = 1
	_ticks(2)
	var before: Dictionary = _seen_now()
	_told.clear()
	_visit(next, 1, false)
	check_equal(_told.size(), 1, "told")
	var saved: PackedByteArray = _told[0]
	_fresh()
	_continue(saved, 1)
	var after: Dictionary = _seen_now()
	for what: String in before:
		check_equal(after[what], before[what], what)
	for prop: Vector2i in [broken, lit]:
		check(prop.x >= 0, "a prop of each kind was there to change")
	check_equal([flow.graves.risen_rooms, flow.graves.risen_props], [PackedInt32Array([way[0]]), [_burial().leaves] as Array[StringName]], "what a boss's grave leaves stands")
	check(_body_of(broken) == null, "what was broken is gone")
	check(lit.x < 0 or not _body_of(lit).state_triggers.is_in(flow.biome.room_places(lit.x).starts_in(lit.y)), "what was changed is so again")
	check_equal(_wizard(0).room, next, "in the next place")
	_ticks(60)
	check(flow.life.has(next, RoomLife.ENTERED), "and the room begins")
	_win(next)
	_ticks(60)


func _visit_again(room: int) -> void:
	_wizard(0).set_place(MapTeleport.spot_in(flow.biome.room_places(room), flow.biome.room_rect(room)))
	_ticks(120)


## The burial of the first boss that has one.
func _burial() -> BossBurial:
	for found: Resource in flow.registry.get_all(&"bosses"):
		var boss := found as EnemyBase
		if boss != null and boss.burial != null and boss.burial.leaves != &"":
			return boss.burial
	return null


## A room of another place joined to one of the first by a join that is open.
func _next_place_room() -> int:
	for join in flow.world_joins.joins():
		if flow.world_joins.is_open(join):
			for end in 2:
				var room: int = _map().end_room(flow.world_joins.bridges[join], end)
				if _map().biome_of(room) != 0:
					return room
	return -1


## What of the world a player sees, by what it is.
func _seen_now() -> Dictionary:
	var lying: Array[String] = []
	for row: GroundItem in root.get_node("Items").call(&"lying"):
		lying.append("%s %s %s %d" % [row.stack.kind, row.stack.id, row.at, row.stack.level])
	return {
		"rooms cleared": flow.life.cleared_rooms(),
		"rooms seen": flow.party_map.seen.duplicate(),
		"doors opened": flow.gates.opened.duplicate(),
		"locks opened": flow.locks.opened.duplicate(),
		"keys": [flow.locks.key_drops.duplicate(), flow.locks.key_states.duplicate(), flow.locks.key_at.duplicate()],
		"gates passed": flow.passed_gates.passed.duplicate(),
		"joins": flow.world_joins.open.duplicate(),
		"pockets": [flow.pockets.states.duplicate(), flow.pockets.entries.duplicate(), flow.pockets.exits.duplicate()],
		"puzzles": [flow.puzzles.pieces.duplicate(), flow.puzzles.ways.duplicate(), flow.puzzles.solved.duplicate()],
		"tricks": [flow.tricks.ids.duplicate(), flow.tricks.phases.duplicate()],
		"on the ground": lying,
		"shops": (rewards.altars.item_ids).duplicate(),
		"how hard each place is": flow.world_scaling.scales.duplicate(),
	}


func _body_of(prop: Vector2i) -> Actor:
	var slot: int = flow.contents.starts[prop.x] + prop.y
	return flow.contents.bodies[slot] as Actor if flow.contents.bodies[slot] != null else flow.far_props.body_of(slot)


## A prop standing in a room gone ("") or put in another state than its room places it in: its room and number.
func _change_a_prop(how: StringName) -> Vector2i:
	for room in flow.contents.starts.size():
		var places: RoomPlaces = flow.biome.room_places(room)
		for number in places.placed.size():
			var body: Actor = flow.contents.bodies[flow.contents.starts[room] + number] as Actor if is_instance_valid(flow.contents.bodies[flow.contents.starts[room] + number]) else null
			if body == null or body.prop == null or body.is_dying():
				continue
			if how == &"":
				body.die(-1)
				_ticks(2)
				return Vector2i(room, number)
			if body.state_triggers == null or body.state_triggers.states == null:
				continue
			for state: PropState in body.state_triggers.states.list:
				if state.state_id != &"" and not body.state_triggers.states.keeps_time() and state != body.state_triggers.current():
					body.state_triggers.enter(state.state_id)
					_ticks(2)
					if not body.is_dying() and body.state_triggers.state_id() == state.state_id:
						return Vector2i(room, number)
	return Vector2i(-1, -1)


## A saved run's map alone fills its rooms as the run that made it did: every room's foes, staffs and drops.
func test_the_rooms_are_filled_the_same_from_the_map_alone() -> void:
	var filled: Array[Array] = []
	var on_fill: Callable = func(room: int, enemies: Array[StringName], scale: float, group: int, refill_at: int, stagger: float, elites: Array[StringName], staffs: Array, loot_scale: float) -> void:
		filled.append([room, enemies.duplicate(), scale, group, refill_at, stagger, elites.duplicate(), _told_of(staffs), loot_scale])
	events.run_room_filled.connect(on_fill)
	_start(1)
	var first: Array[Array] = filled.duplicate()
	filled.clear()
	_visit(_way()[0], 1)
	var saved: PackedByteArray = _told[0]
	_fresh()
	events.run_room_filled.connect(on_fill)
	_continue(saved, 1)
	events.run_room_filled.disconnect(on_fill)
	check(first.size() == _map().rooms(), "every room was filled")
	check_equal(filled, first, "and is filled the same")


## `staffs` (an elite's each, a stack or a list of them) as text: which staff, its numbers and its cards.
func _told_of(staffs: Array) -> Array[String]:
	var out: Array[String] = []
	for staff: Variant in staffs:
		if staff is Array:
			out.append_array(_told_of(staff as Array))
		elif staff is ItemStack:
			out.append(JSON.stringify(RunKeep.write(staff as ItemStack)))
		else:
			out.append(str(staff))
	return out


## A save whose world does not fit its map, or with a record that is none, starts nothing.
func test_a_world_that_does_not_fit_starts_nothing() -> void:
	_start(1)
	_visit(_way()[0], 1)
	flow.stop_run()
	var whole: Dictionary = JSON.parse_string(_told[0].get_string_from_ascii())
	var wrong: Dictionary[String, Callable] = {
		"no world": func(records: Dictionary) -> void: records.erase("world"),
		"too few doors": func(records: Dictionary) -> void: (records["world"]["gates"]["opened"] as Array).pop_back(),
		"a key in no room": func(records: Dictionary) -> void:
			records["world"]["locks"]["key_drops"] = [9999]
			records["world"]["locks"]["key_states"] = [0]
			records["world"]["locks"]["key_at"] = [0, 0],
		"a lodger in no room": func(records: Dictionary) -> void: records["world"]["lodger"]["room"] = 9999,
		"places out of order": func(records: Dictionary) -> void: records["map"]["room_biomes"][0] = 3,
		"a pocket of no place": func(records: Dictionary) -> void: records["map"]["pocket_hosts"] = [77],
		"nothing on the ground": func(records: Dictionary) -> void: records["ground"]["_rows"] = [null],
	}
	for what: String in wrong:
		var changed: Dictionary = whole.duplicate(true)
		wrong[what].call(changed["records"])
		var read := RunCheckpoint.new()
		check_equal(read.decode(JSON.stringify(changed).to_ascii_buffer()), "", "%s: read" % what)
		events.run_checkpoint_chosen.emit(read)
		events.run_continue_requested.emit(0)
		check(flow.state == FlowScript.State.IDLE and flow.get_wizard(0) == null, "%s: nothing starts" % what)
		if flow.state != FlowScript.State.IDLE:
			flow.stop_run()


## The party goes on together: whoever was elsewhere arrives by the one who came in, all in the room.
func test_a_party_goes_on_together() -> void:
	_start(2)
	var room: int = _way()[0]
	var spot: Vector2 = MapTeleport.spot_in(flow.biome.room_places(room), flow.biome.room_rect(room))
	_wizard(0).set_place(spot)
	for _at in 60:
		if not _told.is_empty():
			break
		tick.run(DT)
	check(_wizard(1).room != room, "the second is not there yet")
	var saved: PackedByteArray = _told[0]
	_fresh()
	_continue(saved, 2)
	check(_wizard(0).local_place().distance_to(spot) < 2.0, "the first where it came in")
	check_equal([_wizard(0).room, _wizard(1).room], [room, room], "both in the room")
