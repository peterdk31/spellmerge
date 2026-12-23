extends "res://tests/support/suite.gd"
## A chamber run on the real autoloads (docs/milestones/chamber-runs.md, CH1a and CH1b), before it has
## doors: Flow begins and lays it, only the party's room is laid, and only the next once a wizard is put
## there by hand; the map is state that comes back through a snapshot; its foes drop no cards; and both
## levels' bosses down earn the world's unlock.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ChamberMaps := preload("res://tests/support/chamber_maps.gd")
const DT: float = 1.0 / 60.0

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


## The rooms laid now.
func _laid() -> PackedInt32Array:
	var out := PackedInt32Array()
	var laid: PackedByteArray = flow.biome.laid_set()
	for piece in laid.size():
		if laid[piece] != 0:
			out.append(piece)
	return out


## The wizard put into room `room` as the game's own moves do it: only once the room is laid
## (`Flow._ready_to_move`; before, its first foe would be stood on the nearest ground laid, a room off).
func _put(room: int, ticks: int) -> void:
	var at: Vector2 = ChamberMaps.arrival(flow.biome, registry, room)
	for _at in PieceLaying.UNLAY_TICKS:
		if flow.call(&"_ready_to_move", at):
			break
		tick.run(DT)
	check(flow.biome.is_laid(room), "room %d is laid before the wizard comes" % room)
	(flow.get_wizard(0) as Actor).set_local_place(at)
	for _at in ticks:
		tick.run(DT)


func _hash() -> int:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.whole(SimHash.areas(tick.state_areas(), walk))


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
	var to: int = map.leads_to(0)[0]
	_put(to, 1)
	check_equal(_laid(), PackedInt32Array([0, to]), "the room it is moved to is laid beside the one it left")
	for _at in PieceLaying.UNLAY_TICKS + PieceLaying.SPREAD_TICKS * 4 + 60:
		tick.run(DT)
	check_equal(_laid(), PackedInt32Array([to]), "and soon only that")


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
	_put(map.leads_to(0)[0], 5)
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
	_put(1, 3)
	check(flow.life.has(1, RoomLife.SEALED), "the fight begins as the party arrives, and seals")
	check(not flow.life.has(2, RoomLife.SEALED), "the other room's does not")


func test_both_bosses_down_earn_the_worlds_unlock() -> void:
	if not _start():
		return
	var map := run.get(&"map") as ChamberMap
	var bosses := PackedInt32Array([map.first_room(1) - 1, map.rooms() - 1])
	check_equal(run.get(&"unlock_bosses"), bosses, "each level's boss is watched")
	events.room_cleared.emit(map.room_templates[bosses[0]], bosses[0])
	check_equal(_flags, [] as Array[StringName], "one down: not yet")
	events.room_cleared.emit(map.room_templates[bosses[1]], bosses[1])
	check_equal(_flags, [&"world_lower_vaults"] as Array[StringName], "both down: the unlock")
