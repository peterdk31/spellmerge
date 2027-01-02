extends "res://tests/support/suite.gd"
## A chamber run on the real autoloads (docs/milestones/chamber-runs.md, CH1a and CH1b), before it has
## doors: Flow begins and lays it, only the party's room is laid, and only the next once it went there; the map is state that comes back through a snapshot; its foes drop no cards; and every
## level's boss down earns nothing.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const DT: float = 1.0 / 60.0
## The castle alone, as a chamber run's one level.
const CASTLE: StringName = &"test_castle_level"

var flow: FlowScript
var events: EventBus
var tick: TickScript
var run: Node
var registry: Node
## By room: the loot scale its fill was told with.
var _loot: Dictionary = {}
## By room: how many staffs each of its elites was rolled.
var _staffs: Dictionary = {}
var _flags: Array[StringName] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	run = root.get_node("Run")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_loot.clear()
	_staffs.clear()
	_flags.clear()
	events.run_room_filled.connect(_on_filled)
	events.unlock_gained.connect(_on_unlock)


func after_each() -> void:
	events.run_room_filled.disconnect(_on_filled)
	events.unlock_gained.disconnect(_on_unlock)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("PlayerInput").call(&"leave", 0)
	tick.begin_run()


func _on_filled(room: int, _enemies: Array[StringName], _scale: float, _group: int, _refill_at: int, _stagger: float, elites: Array[StringName], staffs: Array, loot_scale: float) -> void:
	_loot[room] = loot_scale
	var counts := PackedInt32Array()
	for at in elites.size():
		if elites[at] != &"":
			counts.append((staffs[at] as Array).size())
	_staffs[room] = counts


func _on_unlock(flag: StringName) -> void:
	_flags.append(flag)


func _start() -> bool:
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	flow.run_id_to_play = ChamberMaps.RUN
	var started: bool = flow.start_run(0)
	check(started, "the chamber run starts")
	tick.run(DT)
	return started


## The party through its room's door to room `to`, as the vote takes it.
func _go(to: int) -> void:
	var doors: ChamberDoors = flow.chamber_doors
	(flow.get_wizard(0) as Actor).set_place(doors.zone_of(_map().door_at(doors.room, _socket_to(to))).get_center())
	for _at in 180:
		if doors.room == to:
			break
		tick.run(DT)
	check_equal(doors.room, to, "the party came to room %d" % to)
	tick.run(DT)


func _map() -> ChamberMap:
	return flow.biome.map as ChamberMap


## The socket of the party's room's door that leads to room `to`.
func _socket_to(to: int) -> int:
	for door: int in flow.chamber_doors.doors_here():
		if _map().door_to(door) == to:
			return _map().door_socket(door)
	return ChamberMap.NONE


## The rooms laid now.
func _laid() -> PackedInt32Array:
	var out := PackedInt32Array()
	var laid: PackedByteArray = flow.biome.laid_set()
	for piece in laid.size():
		if laid[piece] != 0:
			out.append(piece)
	return out


func _hash() -> int:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.whole(SimHash.areas(tick.state_areas(), walk))


func test_the_first_fights_each_leave_a_chest_of_cards() -> void:
	if not _start():
		return
	var map := run.get(&"map") as ChamberMap
	var cleared: int = -1
	for room in map.rooms():
		var early: bool = map.biome_of(room) == 0 and map.row_of(room) >= 1 and map.row_of(room) <= 3
		check_equal(flow.call(&"_early_chest", room, &"chamber_coins"), &"chamber_cards" if early else &"", "room %d: beside its own in the first place's first three rows alone" % room)
		if early and cleared < 0 and map.room_kinds[room] != &"chamber_cards":
			cleared = room
	var due: Array[StringName] = []
	var hear: Callable = func(room: int, table: StringName, spots: PackedVector2Array) -> void:
		if room == cleared and spots.size() == 4:
			due.append(table)
	events.room_rewards_due.connect(hear)
	flow.call(&"_clear_biome_room", cleared)
	events.room_rewards_due.disconnect(hear)
	check(due.size() == 2 and due[0] != &"chamber_cards" and due[1] == &"chamber_cards", "its own chest and one of cards, a spot a seat: %s" % [due])


func test_flow_lays_the_run_and_only_the_partys_room() -> void:
	if not _start():
		return
	var map := run.get(&"map") as ChamberMap
	check(map != null and flow.biome.map is ChamberMap, "Run and Flow each keep a chamber map")
	check(map != flow.biome.map and map.same_as(flow.biome.map), "Flow a copy of its own")
	check_equal(map.room_kinds[0], &"start", "the party starts in the start room")
	check(map.world_steps.is_empty(), "no world's steps on top of the rows")
	check_equal(_loot.size(), map.rooms(), "every room told")
	check(_loot.values().all(func(scale: float) -> bool: return scale == 0.0), "each with no cards for its foes to drop")
	check_equal(_laid(), PackedInt32Array([0]), "only the party's room is laid")
	for _at in PieceLaying.SPREAD_TICKS * 8:
		tick.run(DT)
	check_equal(_laid(), PackedInt32Array([0]), "and none beside it, however near they stand")
	var to: int = map.leads_to(0)[0]
	_go(to)
	check_equal(_laid(), PackedInt32Array([to]), "moved on, only the room it came to")


## Each level is a place of its own (`RunScaling.per_place`): as its rooms are entered, their foes hit by its row.
func test_each_levels_foes_hit_by_its_place() -> void:
	if not _start():
		return
	var map: ChamberMap = _map()
	var scaling: RunScaling = (root.get_node("Registry").call("get_resource", &"runs", ChamberMaps.RUN) as RunDefinition).scaling
	check_equal(map.biome_count(), scaling.per_place.size(), "a row a level")
	var level: int = 0
	for room in map.rooms():
		if map.biome_of(room) != level:
			continue
		flow.world_scaling.fix(level, level, map)
		flow._scale_for(room)
		var told: Vector3 = root.get_node("Difficulty").get(&"place_harm")
		check_equal(told, Vector3(scaling.per_place[level].bosses, scaling.per_place[level].elites, scaling.per_place[level].others), "level %d" % level)
		level += 1
	check_equal(level, 5, "every level")


func test_an_elites_staffs_go_by_its_row_in_the_level() -> void:
	if not _start():
		return
	var map := run.get(&"map") as ChamberMap
	var second: int = 0
	for room: int in _staffs:
		for count: int in _staffs[room]:
			check_equal(count, EliteStaffs.count_at(map.row_of(room)), "room %d, row %d of level %d" % [room, map.row_of(room), map.biome_of(room)])
			second += map.biome_of(room)
	check(second > 0, "the second level has elites to count")


func test_a_chamber_run_comes_back_through_a_snapshot() -> void:
	if not _start():
		return
	var map := (run.get(&"map") as ChamberMap).copy() as ChamberMap
	_go(map.leads_to(0)[0])
	var areas: Dictionary = tick.state_areas()
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	var hashes: Array[int] = []
	for _at in 60:
		tick.run(DT)
		hashes.append(_hash())
	# A world run's map in its place, so the restore makes a chamber map where there is none.
	run.set(&"map", BiomeMap.new())
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored")
	check(run.get(&"map") is ChamberMap and map.same_as(run.get(&"map") as BiomeMap), "Run's map is the chamber map again, its doors too")
	check(flow.biome.map is ChamberMap and map.same_as(flow.biome.map), "and Flow's")
	for at in hashes.size():
		tick.run(DT)
		if _hash() != hashes[at]:
			check(false, "tick %d after the restore differs" % at)
			return
	check(true, "and it plays on the same")


func test_the_hand_made_map_is_laid_and_played() -> void:
	tick.begin_run()
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	var map: ChamberMap = ChamberMaps.three(registry)
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new() if room != 1 else RoomFight.of([&"splinter"] as Array[StringName], 0, 0, 0.0, 1.0, [] as Array[StringName], []))
	check(flow.start_biome(0, map, fights), "three rooms joined by doors alone are laid")
	tick.run(DT)
	check_equal(_laid(), PackedInt32Array([0]), "the start room")
	_go(1)
	for _at in 60:
		tick.run(DT)
	check(flow.life.has(1, RoomLife.SEALED), "the fight begins as the party arrives, and seals")
	check(not flow.life.has(2, RoomLife.SEALED), "the other room's does not")


## The wizard's castle, the last level, walked from its step (docs/milestones/wizards-castle.md, "In the chamber runs"),
## every foe felled as it stands: a door on from every room, its Favourite's fall begins the run's own ending in place of
## the portal home, and a snapshot taken on the way plays on the same.
func test_the_castle_is_walked_to_the_run_s_own_ending() -> void:
	var castle: RunDefinition = (registry.call(&"get_resource", &"runs", ChamberMaps.RUN) as RunDefinition).copied()
	castle.id = CASTLE
	castle.chambers = castle.chambers.slice(-1)
	registry.call(&"add", &"runs", castle)
	var intros: int = SessionRules.machine().boss_intros
	SessionRules.machine().boss_intros = 0
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	flow.run_id_to_play = CASTLE
	check(flow.start_run(0), "the castle starts")
	tick.run(DT)
	var walked: Array[StringName] = []
	var picks: Array[StringName] = []
	var on_pick: Callable = func(room: int, spots: PackedVector2Array) -> void:
		picks.append(_map().room_kinds[room])
		check_equal(spots.size(), 4, "a spot a seat")
	events.room_staffs_due.connect(on_pick)
	while true:
		var here: int = flow.chamber_doors.room
		walked.append(_map().room_kinds[here])
		if not _felled(here):
			check(false, "%s is won" % _map().room_templates[here])
			break
		if _map().is_end(here) or walked.size() == 11:
			break
		if walked.size() == 4:
			_plays_on_after_a_snapshot()
		check(not flow.chamber_doors.doors_here().is_empty() and flow.gates.portal_room == GatherDoors.NONE, "%s leads on, and nobody home" % _map().room_templates[here])
		_go(_map().leads_to(here)[0])
	SessionRules.machine().boss_intros = intros
	events.room_staffs_due.disconnect(on_pick)
	registry.call(&"remove", &"runs", CASTLE)
	check_equal(walked.size(), 11, "its eleven rows")
	if walked.size() < 11:
		return
	check_equal([walked[1], walked[6], walked[8], walked[-1]], [&"boss_first", &"chamber_mini_boss", &"boss_second", &"boss"], "its bosses on the way")
	check_equal(picks, [&"boss_first", &"boss_second"] as Array[StringName], "each leaves the players a pick of staffs, but the last: the run ends there")
	check(flow.ending.opened, "the ending opens")
	check_equal(flow.gates.portal_room, GatherDoors.NONE, "and no portal home")


## Room `room` cleared, each foe felled as it stands (and gone at once: a death lasts as long as its picture, which no
## tick draws).
func _felled(room: int) -> bool:
	(flow.get_wizard(0) as Actor).health.invincible = true
	for _at in 600:
		if flow.life.has(room, RoomLife.CLEARED):
			return true
		flow.stand_all_now()
		for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(foe):
				(foe as Actor).die(-1)
		tick.run(DT)
	return false


func _plays_on_after_a_snapshot() -> void:
	var areas: Dictionary = tick.state_areas()
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "a snapshot in the castle")
	var hashes: Array[int] = []
	for _at in 60:
		tick.run(DT)
		hashes.append(_hash())
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored")
	var again: Array[int] = []
	for _at in 60:
		tick.run(DT)
		again.append(_hash())
	check(hashes == again, "and it plays on the same")


func test_every_boss_down_earns_nothing() -> void:
	if not _start():
		return
	var map := run.get(&"map") as ChamberMap
	check_equal(map.world_biomes(), 5, "the Vaults, the Graveyard, the Lost Shore, the gardens and the castle")
	check_equal(run.get(&"unlock_flag"), &"", "every place is in the first run: nothing is watched")
	for boss: int in [map.first_room(1) - 1, map.first_room(2) - 1, map.first_room(3) - 1, map.rooms() - 1]:
		check_equal(map.room_kinds[boss], &"boss", "room %d ends its level" % boss)
		events.room_cleared.emit(map.room_templates[boss], boss)
	check_equal(_flags, [] as Array[StringName], "and nothing earned")
