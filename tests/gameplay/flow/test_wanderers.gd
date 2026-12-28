extends "res://tests/support/suite.gd"
## The enemy that belongs to no place (`WanderRule`, `Wanderers`, the Shepherd; the owner, 2026-12-28: "From biome 3 and
## up. A pact let's it spawn from biome 1 and allow more to spawn"): it comes in any place from the third entered on, in
## whatever order, in a world and in chambers; one to a room, or several with the pact; in the place of ordinary foes.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const SHEPHERD: StringName = &"shepherd"
const PACT: PactBase = preload("res://content/pacts/lost_flock/lost_flock.tres")
const WORLD: StringName = &"crypt"
const CHAMBERS: StringName = &"chambers"
const ROLLS: int = 600

var flow: FlowScript
var tick: TickScript
var registry: Node


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("PlayerInput").call(&"leave", 0)
	tick.begin_run()


func _sim(run_seed: int, pact: bool = false) -> Sim:
	var sim := Sim.new()
	sim.run_seed = run_seed
	if pact:
		sim.meta_ruling = MetaRuling.new()
		MetaEffects.apply_all(PACT.effects, 1, sim.meta_ruling)
	return sim


## Six Splinters and an elite of them last.
func _fight() -> RoomFight:
	var ids: Array[StringName] = [&"splinter", &"splinter", &"splinter", &"splinter", &"splinter", &"splinter", &"splinter"]
	return RoomFight.of(ids, 0, 0, 0.0, 0.0, [&"", &"", &"", &"", &"", &"", &"bigger"], [[], [], [], [], [], [], [["rolled"]]])


func _cost(ids: Array[StringName]) -> int:
	var sum: int = 0
	for id in ids:
		sum += (registry.call("get_resource", &"enemies", id) as EnemyBase).cost
	return sum


## How many came in each of ROLLS rooms of the `place`-th place, `players` in play.
func _came(place: int, players: int, pact: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	var sim: Sim = _sim(77, pact)
	for room in ROLLS:
		var fight: RoomFight = _fight()
		Wanderers.join(fight, room, place, players, registry, sim)
		out.append(fight.enemies.count(SHEPHERD))
	return out


func test_from_the_third_place_one_to_a_room() -> void:
	check_equal(_came(0, 4, false).count(0), ROLLS, "none in the first place")
	check_equal(_came(1, 4, false).count(0), ROLLS, "none in the second")
	for place: int in [2, 4]:
		var came: PackedInt32Array = _came(place, 4, false)
		check(came.count(1) > ROLLS / 6 and came.count(1) < ROLLS / 3, "in about a quarter of place %d's rooms (%d of %d)" % [place + 1, came.count(1), ROLLS])
		check_equal(came.count(0) + came.count(1), ROLLS, "never two")


func test_with_the_pact_from_the_first_and_by_several() -> void:
	for players: int in [1, 4]:
		var came: PackedInt32Array = _came(0, players, true)
		var most: int = 3 if players >= WanderRule.CROWD else 2
		check(came.count(0) < ROLLS / 2, "%d players: in most rooms of the first place (%d without)" % [players, came.count(0)])
		check(came.count(2) > 0, "two in some")
		var highest: int = 0
		for count in came:
			highest = maxi(highest, count)
		check(highest <= most, "never more than %d (%d)" % [most, highest])


func test_it_comes_for_ordinary_foes_worth_as_much() -> void:
	var sim: Sim = _sim(5)
	var came: int = 0
	for room in 80:
		var fight: RoomFight = _fight()
		var before: int = _cost(fight.enemies)
		if not Wanderers.join(fight, room, 2, 1, registry, sim):
			check_equal([fight.enemies, fight.elites], [_fight().enemies, _fight().elites], "none came: as it was")
			continue
		came += 1
		check(absi(_cost(fight.enemies) - before) <= 3 * fight.enemies.count(SHEPHERD), "worth %d, was %d" % [_cost(fight.enemies), before])
		var elite: int = fight.elites.find(&"bigger")
		check_equal([fight.enemies[elite], fight.elite_staff_of(elite)], [&"splinter", [["rolled"]]], "the elite is still itself, with its staff")
		check_equal([fight.elites.size(), fight.elite_staffs.size()], [fight.enemies.size(), fight.enemies.size()], "the lists go together")
		check_equal(fight.elite_of(fight.enemies.find(SHEPHERD)), &"", "it is no elite")
	check(came > 10, "it came to %d" % came)
	var alone: RoomFight = RoomFight.of([&"splinter"] as Array[StringName])
	for room in 40:
		Wanderers.join(alone, room, 2, 1, registry, sim)
	check_equal(alone.enemies, [&"splinter"] as Array[StringName], "never the last foe's place")


## With the pact they take nobody's place: they stand in the first group, and the others come at the pace they would without.
func test_the_pacts_come_on_top() -> void:
	var sim: Sim = _sim(5, true)
	var came: int = 0
	for room in 40:
		var fight: RoomFight = _fight()
		fight.group = 4
		fight.refill_at = 2
		Wanderers.join(fight, room, 0, 4, registry, sim)
		var count: int = fight.enemies.count(SHEPHERD)
		came += count
		check_equal([fight.enemies.count(&"splinter"), fight.group, fight.refill_at], [7, 4, 2], "%d came on top" % count)
		if count > 0:
			var costs := PackedInt32Array()
			for id in fight.enemies:
				costs.append(fight.cost_of(registry.call("get_resource", &"enemies", id) as EnemyBase))
			fight.queue.begin(fight.enemies, costs, fight.group, fight.refill_at, 0.0)
			var first: Array[StringName] = []
			while first.size() < 20:
				var id: StringName = fight.queue.next(0.0, 4)
				if id == &"":
					break
				first.append(id)
			check_equal([first.count(SHEPHERD), first.count(&"splinter")], [count, 2], "with the first two Splinters")
		check_equal(fight.elite_of(fight.enemies.size() - 1), &"bigger", "the elite is still itself")
	check(came > 20, "%d came" % came)


## The same seed gives the same rooms, another seed others.
func test_it_is_the_seeds() -> void:
	var told: Array = []
	for run_seed: int in [9, 9, 10]:
		var rooms := PackedInt32Array()
		var sim: Sim = _sim(run_seed)
		for room in 60:
			if Wanderers.join(_fight(), room, 2, 1, registry, sim):
				rooms.append(room)
		told.append(rooms)
	check_equal(told[0], told[1], "one seed, one run")
	check(told[0] != told[2], "another, another")


## The places of a real run count in the order they are entered, whichever they are.
func test_places_count_as_they_are_entered() -> void:
	for id: StringName in [WORLD, CHAMBERS]:
		if not _start(id):
			continue
		var map: BiomeMap = flow.biome.map
		var others: Array[int] = []
		for biome in range(map.biome_count() - 1, 0, -1):
			others.append(biome)
		check(others.size() >= 2, "%s: it has three places and more" % id)
		var first: int = map.biome_of(EventBus.FIRST_ROOM)
		if flow.world_scaling.place_of(first) == WorldScaling.NOT_ENTERED:
			flow.world_scaling.fix(first, 0, map)
		check_equal(flow.world_scaling.place_of(first), 0, "%s: the first" % id)
		for at in others.size():
			check_equal(flow.world_scaling.place_of(others[at]), WorldScaling.NOT_ENTERED, "%s: not entered yet" % id)
			flow.world_scaling.fix(others[at], 0, map)
			check_equal(flow.world_scaling.place_of(others[at]), at + 1, "%s: entered as number %d" % [id, at + 2])
		var came: Dictionary[int, int] = {}
		for room in map.rooms():
			var fight: RoomFight = flow.life.fights[room]
			if not fight.has_enemies():
				continue
			flow.call(&"_let_wanderers_join", room, fight)
			var count: int = fight.enemies.count(SHEPHERD)
			came[flow.world_scaling.place_of(map.biome_of(room))] = came.get(flow.world_scaling.place_of(map.biome_of(room)), 0) + count
			check(count == 0 or _is_plain_fight(map.room_kinds[room]), "%s: only in an ordinary fight's room (%s)" % [id, map.room_kinds[room]])
		check_equal([came.get(0, 0), came.get(1, 0)], [0, 0], "%s: none in the first two (%s)" % [id, came])
		flow.stop_run()


## Flow lets it in: with the pact's rule in the run's own ruling, rooms of the first place get theirs, and each such room's
## new number of foes is told, once, before its fight begins.
func test_flow_lets_it_in_and_tells_the_foes() -> void:
	if not _start(WORLD):
		return
	var events: EventBus = EventBus.of(root)
	var told: Dictionary[int, int] = {}
	var hear: Callable = func(room: int, foes: int) -> void: told[room] = foes
	events.room_foes_changed.connect(hear)
	var ruling: MetaRuling = Sim.found(flow).meta_ruling
	MetaEffects.apply_all(PACT.effects, 1, ruling)
	var map: BiomeMap = flow.biome.map
	flow.world_scaling.fix(map.biome_of(EventBus.FIRST_ROOM), 0, map)
	var came: int = 0
	for room in map.rooms():
		var fight: RoomFight = flow.life.fights[room]
		if not fight.has_enemies() or map.biome_of(room) != map.biome_of(EventBus.FIRST_ROOM):
			continue
		var before: int = fight.enemies.size()
		flow.call(&"_let_wanderers_join", room, fight)
		var count: int = fight.enemies.count(SHEPHERD)
		came += count
		check_equal([fight.enemies.size(), told.get(room, before)], [before + count, before + count], "room %d: on top, and told" % room)
	events.room_foes_changed.disconnect(hear)
	check(came > 0, "some came (%d)" % came)


func _is_plain_fight(kind: StringName) -> bool:
	return (registry.call("get_resource", &"room_kinds", kind) as RoomKind).fill == RoomKind.FILL_ENEMIES


func _start(id: StringName) -> bool:
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	flow.run_id_to_play = id
	var started: bool = flow.start_run(0)
	check(started, "%s starts" % id)
	return started
