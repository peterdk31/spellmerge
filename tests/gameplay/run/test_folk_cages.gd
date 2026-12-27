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
const CAGE: PropBase = preload("res://content/props/folk_cage/folk_cage.tres")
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
		var room: int = run.get(&"cage_room")
		check_equal(run.get(&"cage_folk"), &"wright", "the Wright caged")
		check_equal(map.room_kinds[room], &"boss", "in a boss room")
		check_equal(map.biome_of(room), 0, "of the first biome")
		check_equal(_placed, [[room, FolkBase.CAGE_PROP]], "told to Flow once")


func test_a_later_folk_waits_in_a_special_room_rolled_by_the_seed() -> void:
	var meta: RunMeta = _rescued([&"wright"])
	var map: BiomeMap = _begin(41, meta)
	if map == null:
		check(false, "a run begun")
		return
	var room: int = run.get(&"cage_room")
	check_equal(run.get(&"cage_folk"), &"scribe", "the Scribe caged")
	check(SPECIAL.has(map.room_kinds[room]), "in a treasure, secret or challenge room (%s)" % map.room_kinds[room])
	check(map.biome_of(room) < map.world_biomes(), "never in a pocket")
	_begin(41, meta)
	check_equal(run.get(&"cage_room"), room, "the same seed, the same room")


## A chamber run's party passes only some rooms of a level, so the cage stands in a boss's (docs/milestones/
## chamber-runs.md, CH4), whatever kinds the folk names; the castle, whose last boss's fall begins the ending, cages
## nobody, so it is the gardens'.
func test_a_chamber_run_cages_in_the_boss_rooms() -> void:
	for seed_value: int in [41, 7, 123]:
		for rescued: Array[StringName] in [[] as Array[StringName], [&"wright"] as Array[StringName], [&"wright", &"scribe", &"binder"] as Array[StringName]]:
			_placed.clear()
			var map := _begin(seed_value, _rescued(rescued), &"chambers") as ChamberMap
			check(map != null, "a chamber run begun on %d" % seed_value)
			if map == null:
				return
			var level: int = 0 if rescued.is_empty() else map.world_biomes() - 2
			var boss: int = map.first_room(level + 1) - 1
			check_equal(map.room_kinds[boss], &"boss", "a level's last room is its boss's")
			check_equal(run.get(&"cage_room"), boss, "%d rescued: caged with level %d's boss" % [rescued.size(), level + 1])
			check_equal(_placed, [[boss, FolkBase.CAGE_PROP]], "told to Flow once")
	_placed.clear()
	_begin(41, _rescued([&"wright", &"scribe", &"binder", &"archivist", &"steward"]), &"chambers")
	check(_placed.is_empty() and run.get(&"cage_room") == FolkCages.NONE, "every folk rescued: no cage")


func test_a_full_save_cages_nobody() -> void:
	_begin(41, _rescued([&"wright", &"scribe", &"binder", &"archivist", &"steward"]))
	check_equal(run.get(&"cage_room"), FolkCages.NONE, "every folk rescued: no cage")
	check_equal(run.get(&"cage_folk"), &"", "nobody caged")
	check(_placed.is_empty(), "nothing told")
	# Tests', bots' and a game with no save's meta (everything unlocked): nothing could keep a rescue.
	_begin(41, RunMeta.everything())
	check_equal(run.get(&"cage_room"), FolkCages.NONE, "a meta of everything: no cage")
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
	run.set(&"cage_folk", &"wright")
	var cage: Actor = own(PropBody.make(CAGE)) as Actor
	var foe: int = 0
	var wizard: int = table.home_of_seat(1)
	events.hit_landed.emit(foe, cage, 10.0, Vector2.ZERO, &"shot", -1, &"bolt")
	check(_freed.is_empty() and _asked.is_empty(), "a foe's hit: still caged")
	events.hit_landed.emit(wizard, cage, 5.0, Vector2.ZERO, &"heal", -1, &"")
	check(_freed.is_empty(), "a heal: still caged")
	events.hit_landed.emit(wizard, own(Node2D.new()) as Node, 10.0, Vector2.ZERO, &"shot", -1, &"bolt")
	check(_freed.is_empty(), "a hit on anything else: still caged")
	events.hit_landed.emit(wizard, cage, 10.0, Vector2.ZERO, &"shot", -1, &"bolt")
	check_equal(_freed.size(), 1, "a seat's hit frees it")
	if _freed.size() == 1:
		check_equal([_freed[0][0], _freed[0][1]], [1, &"wright"], "by that seat, the folk caged")
	check_equal(_asked, [[cage.id, FolkBase.CAGE_OPEN]], "the cage asked open")
	events.hit_landed.emit(wizard, cage, 10.0, Vector2.ZERO, &"shot", -1, &"bolt")
	check_equal(_freed.size(), 1, "once a run")
	run.set(&"actors", kept)


func test_a_new_run_forgets_the_last_runs_cage() -> void:
	_begin(41, RunMeta.new())
	check_equal(run.get(&"cage_folk"), &"wright", "the Wright caged")
	_begin(41, RunMeta.everything())
	check_equal([run.get(&"cage_room"), run.get(&"cage_folk")], [FolkCages.NONE, &""], "the next run, caging nobody, holds no cage of the last")
