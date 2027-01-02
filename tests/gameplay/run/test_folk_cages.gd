extends "res://tests/support/suite.gd"
## The folk's cage in a run (meta progression MP8, docs/milestones/meta-progression.md, "Hub folk and
## islets"), on the real autoloads: as a crypt run begins, the run area cages the first folk the run's
## meta has not rescued (`FolkBase.next_caged`) in one room (`FolkCages`): the Wright in the first
## biome's boss room, a later folk in a treasure, secret or challenge room, none once every folk is
## rescued; the room is the same for the same seed and told to Flow once (`run_prop_placed`). Only a
## seat's hit on the cage breaks it (asked open, the folk freed once); a foe's hit or a heal never does.

const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const CAGE: PropBase = preload("res://content/props/folk_cage/folk_cage_wright.tres")
const SPECIAL: Array[StringName] = [&"treasure", &"secret", &"challenge"]

var run: Node
var flow: FlowScript
var events: EventBus
var tick: TickScript
var _placed: Array[Array] = []
var _freed: Array[Array] = []
var _asked: Array[Array] = []


func before_each() -> void:
	run = root.get_node("Run")
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	_placed.clear()
	_freed.clear()
	_asked.clear()
	events.run_prop_placed.connect(_on_placed)
	events.folk_freed.connect(_on_freed)
	events.prop_state_requested.connect(_on_asked)


func after_each() -> void:
	events.run_prop_placed.disconnect(_on_placed)
	events.folk_freed.disconnect(_on_freed)
	events.prop_state_requested.disconnect(_on_asked)
	flow.stop_run()
	tick.begin_run()


func _on_placed(room: int, prop: StringName) -> void:
	_placed.append([room, prop])


func _on_freed(seat: int, folk: StringName, at: Vector2) -> void:
	_freed.append([seat, folk, at])


func _on_asked(actor: int, state: StringName) -> void:
	_asked.append([actor, state])


## The cages of the run begun, each [room, folk, guarded].
func _cages() -> Array:
	return (run.get(&"cages") as Array[CagedFolk]).map(func(cage: CagedFolk) -> Array: return [cage.room, cage.folk, cage.guarded])


## A run of `run_id` begun on `seed_value` for one player with the run's meta `meta`.
func _begin(seed_value: int, meta: RunMeta, run_id: StringName = &"crypt") -> BiomeMap:
	tick.begin_run()
	tick.sim.run_seed = seed_value
	tick.sim.meta = meta
	events.run_begun.emit(run_id, 1)
	return run.get(&"map") as BiomeMap


func _rescued(ids: Array[StringName]) -> RunMeta:
	var meta := RunMeta.new()
	for id: StringName in ids:
		meta.add(RunMeta.FOLK, id)
	return meta


func test_the_five_folk_are_caged_in_order() -> void:
	var folk: Array[FolkBase] = FolkBase.all_of(root.get_node("Registry"))
	var ids: Array[StringName] = []
	for one: FolkBase in folk:
		ids.append(one.id)
	check_equal(ids, [&"wright", &"scribe", &"binder", &"archivist", &"steward"] as Array[StringName], "the five, the Wright first")
	check_equal(FolkBase.next_caged(folk, RunMeta.new()).id, &"wright", "a new save: the Wright")
	check_equal(FolkBase.next_caged(folk, _rescued([&"wright"])).id, &"scribe", "then the Scribe")
	check_equal(FolkBase.next_caged(folk, _rescued([&"wright", &"binder"])).id, &"scribe", "the first not rescued, by order")
	var full := RunMeta.new()
	for one: FolkBase in folk:
		full.add(RunMeta.FOLK, one.id)
	check(FolkBase.next_caged(folk, full) == null, "every folk rescued: none")


func test_the_wright_waits_in_the_first_boss_room() -> void:
	for seed_value: int in [41, 7, 123]:
		_placed.clear()
		var map: BiomeMap = _begin(seed_value, RunMeta.new())
		check(map != null, "a run begun on %d" % seed_value)
		if map == null:
			return
		check_equal(_cages().size(), 1, "one cage")
		var room: int = _cages()[0][0]
		check_equal(_cages(), [[room, &"wright", false]], "the Wright caged, nobody guarding")
		check_equal(map.room_kinds[room], &"boss", "in a boss room")
		check_equal(map.biome_of(room), 0, "of the first biome")
		check_equal(_placed, [[room, FolkBase.cage_of(&"wright")]], "told to Flow once")


func test_a_later_folk_waits_in_a_special_room_rolled_by_the_seed() -> void:
	var meta: RunMeta = _rescued([&"wright"])
	var map: BiomeMap = _begin(41, meta)
	if map == null:
		check(false, "a run begun")
		return
	check_equal(_cages().size(), 1, "one cage")
	var room: int = _cages()[0][0]
	check_equal(_cages()[0][1], &"scribe", "the Scribe caged")
	check(SPECIAL.has(map.room_kinds[room]), "in a treasure, secret or challenge room (%s)" % map.room_kinds[room])
	check(map.biome_of(room) < map.world_biomes(), "never in a pocket")
	_begin(41, meta)
	check_equal(_cages()[0][0], room, "the same seed, the same room")


## A chamber run frees one in its rescue room, before the first mini boss, and the Wright with the first boss; the Wright
## in the rescue room once the others are home (docs/milestones/rescue-room.md).
func test_a_chamber_runs_cages() -> void:
	var rows: Array[Array] = [
		[[] as Array[StringName], &"scribe", true],
		[[&"scribe"] as Array[StringName], &"binder", true],
		[[&"wright"] as Array[StringName], &"scribe", false],
		[[&"wright", &"scribe", &"binder"] as Array[StringName], &"archivist", false],
		[[&"scribe", &"binder", &"archivist", &"steward"] as Array[StringName], &"wright", false],
	]
	for seed_value: int in [41, 7, 123]:
		for row: Array in rows:
			_placed.clear()
			var map := _begin(seed_value, _rescued(row[0]), &"chambers") as ChamberMap
			check(map != null, "a chamber run begun on %d" % seed_value)
			if map == null:
				return
			var room: int = map.room_kinds.find(&"rescue")
			check(room > 0 and map.room_kinds.count(&"rescue") == 1, "one rescue room")
			check(map.depths[room] >= 2 and map.depths[room] <= 3, "in row 2 or 3 (%d)" % map.depths[room])
			var wanted: Array = [[room, row[1], true]]
			if row[2]:
				wanted.append([map.first_room(1) - 1, &"wright", true])
			check_equal(_cages(), wanted, "%s home: who waits where, guarded" % [row[0]])
			check_equal(_placed, wanted.map(func(cage: Array) -> Array: return [cage[0], FolkBase.cage_of(cage[1] as StringName)]), "told to Flow")
			for cage: Array in wanted:
				run.call(&"_on_room_cleared", &"", cage[0])
				check(not (_cages().filter(func(one: Array) -> bool: return one[0] == cage[0])[0][2] as bool), "its room cleared: no longer guarded")
	_placed.clear()
	var last := _begin(41, _rescued([&"wright", &"scribe", &"binder", &"archivist", &"steward"]), &"chambers") as ChamberMap
	check(_placed.is_empty() and _cages().is_empty(), "every folk home: no cage")
	check(not last.room_kinds.has(&"rescue"), "and no rescue room")


func test_a_full_save_cages_nobody() -> void:
	_begin(41, _rescued([&"wright", &"scribe", &"binder", &"archivist", &"steward"]))
	check(_cages().is_empty(), "every folk rescued: nobody caged")
	check(_placed.is_empty(), "nothing told")
	# Tests', bots' and a game with no save's meta (everything unlocked): nothing could keep a rescue.
	_begin(41, RunMeta.everything())
	check(_cages().is_empty(), "a meta of everything: no cage")
	check(_placed.is_empty(), "nothing told")


func test_the_rooms_a_cage_may_stand_in() -> void:
	var map: BiomeMap = _begin(41, RunMeta.everything())
	if map == null:
		check(false, "a run begun")
		return
	var wright: FolkBase = load("res://content/folk/wright/wright.tres") as FolkBase
	var scribe: FolkBase = load("res://content/folk/scribe/scribe.tres") as FolkBase
	var bosses: PackedInt32Array = FolkCages.rooms_for(wright, map)
	check_equal(bosses.size(), 1, "the first biome's boss room only")
	for room: int in FolkCages.rooms_for(scribe, map):
		check(SPECIAL.has(map.room_kinds[room]) and room != 0, "room %d is special" % room)
	check(FolkCages.rooms_for(null, map).is_empty() and FolkCages.rooms_for(scribe, null).is_empty(), "nothing for none")


func test_only_a_seats_hit_breaks_the_cage_once() -> void:
	var table: ActorsScript = own(ActorSeats.table(2, 3)) as ActorsScript
	var kept: ActorsScript = run.get(&"actors") as ActorsScript
	run.set(&"actors", table)
	var caged := CagedFolk.of(3, &"wright", true)
	run.set(&"cages", [caged] as Array[CagedFolk])
	var cage: Actor = own(PropBody.make(CAGE)) as Actor
	cage.room = 3
	var foe: int = 0
	var wizard: int = table.home_of_seat(1)
	events.hit_landed.emit(foe, cage, 10.0, Vector2.ZERO, &"shot", -1, &"bolt")
	check(_freed.is_empty() and _asked.is_empty(), "a foe's hit: still caged")
	events.hit_landed.emit(wizard, cage, 5.0, Vector2.ZERO, &"heal", -1, &"")
	check(_freed.is_empty(), "a heal: still caged")
	events.hit_landed.emit(wizard, own(Node2D.new()) as Node, 10.0, Vector2.ZERO, &"shot", -1, &"bolt")
	check(_freed.is_empty(), "a hit on anything else: still caged")
	events.hit_landed.emit(wizard, cage, 10.0, Vector2.ZERO, &"shot", -1, &"bolt")
	check(_freed.is_empty(), "while its room is guarded: still caged")
	caged.guarded = false
	events.hit_landed.emit(wizard, cage, 10.0, Vector2.ZERO, &"shot", -1, &"bolt")
	check_equal(_freed.size(), 1, "a seat's hit frees it")
	if _freed.size() == 1:
		check_equal([_freed[0][0], _freed[0][1]], [1, &"wright"], "by that seat, the folk caged")
	check_equal(_asked, [[cage.id, FolkBase.CAGE_OPEN]], "the cage asked open")
	check_equal(tick.sim.gifts, [&"wright"] as Array[StringName], "its gift is the run's")
	events.hit_landed.emit(wizard, cage, 10.0, Vector2.ZERO, &"shot", -1, &"bolt")
	check_equal(_freed.size(), 1, "once a run")
	run.set(&"actors", kept)


func test_any_spell_cast_at_the_cage_from_close_by_breaks_it() -> void:
	var table: ActorsScript = own(ActorSeats.table(2, 3)) as ActorsScript
	var kept: ActorsScript = run.get(&"actors") as ActorsScript
	run.set(&"actors", table)
	var caged := CagedFolk.of(3, &"wright", true)
	run.set(&"cages", [caged] as Array[CagedFolk])
	var cage: Actor = own(PropBody.make(CAGE)) as Actor
	root.add_child(cage)
	cage.room = 3
	table.set_node(1, cage)
	var near: Vector2 = cage.place() + Vector2(0.0, 40.0)
	events.staff_cast.emit(1, 0, near, Vector2.UP)
	check(_freed.is_empty(), "while its room is guarded: still caged")
	caged.guarded = false
	events.staff_cast.emit(1, 0, near, Vector2.DOWN)
	check(_freed.is_empty(), "cast away from it: still caged")
	events.staff_cast.emit(1, 0, cage.place() + Vector2(0.0, 120.0), Vector2.UP)
	check(_freed.is_empty(), "cast from afar: what it hits tells")
	events.staff_cast.emit(1, 0, near, Vector2.UP)
	check_equal(_freed.size(), 1, "a dash or a shield at its bars frees who is in it")
	events.staff_cast.emit(1, 0, near, Vector2.UP)
	check_equal(_freed.size(), 1, "once")
	run.set(&"actors", kept)
	# It closes its id before the next run begins (`after_each`).
	cage.free()


func test_a_new_run_forgets_the_last_runs_cage() -> void:
	_begin(41, RunMeta.new())
	check_equal(_cages().size(), 1, "the Wright caged")
	_begin(41, RunMeta.everything())
	check(_cages().is_empty(), "the next run, caging nobody, holds no cage of the last")
