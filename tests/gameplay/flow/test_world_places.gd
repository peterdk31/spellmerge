extends "res://tests/support/suite.gd"
## The world run as the game has it (docs/milestones/third-place.md, BJ4; docs/milestones/castle-gardens.md,
## "In the world run"), on the real autoloads: the Vaults, the Sunken Graveyard, the Lost Shore and the
## Castle Gardens in one world.
## - every place is there, once, its own boss in its hall, the Castaway on the shore, the Shears in the
##   gardens; its foes and fight
##   rooms are its own;
## - no last gate stands until every boss is down; it opens where the last fell (test_last_gate.gd);
## - three more players come in while the first still stands in the start room, one after another; one
##   who comes once somebody has left it waits for the run's end;
## - four wizards spread over the four places play on the same after a snapshot (what a machine joining
##   online is sent), and each stands on a piece that is laid.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const DT: float = 1.0 / 60.0
const PLACES: Array[StringName] = [&"crypt", &"graveyard", &"shore", &"gardens"]
## Ticks the spread party plays before and after its snapshot.
const TICKS: int = 60

var flow: FlowScript
var tick: TickScript
var input: Node
var registry: Node


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	input.add_virtual_device(0)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	flow.mode = FlowScript.MODE_RUN


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _ticks(count: int) -> void:
	for _tick in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


## The room of kind `kind` of the world's place number `place`.
func _room(place: int, kind: StringName) -> int:
	var map: BiomeMap = flow.biome.map
	for room in range(map.first_room(place), map.first_room(place + 1)):
		if map.room_kinds[room] == kind:
			return room
	return -1


## The number in the world of the place whose biome is `biome`.
func _place_of(biome: StringName) -> int:
	return (registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition).biomes.find_custom(func(rules: MapRules) -> bool: return rules.biome == biome)


func test_every_run_holds_every_place_with_its_own_boss() -> void:
	check(flow.start_run(0), "the run starts")
	var map: BiomeMap = flow.biome.map
	var bosses: Array[StringName] = []
	for biome: StringName in PLACES:
		var place: int = _place_of(biome)
		check(place >= 0 and map.first_room(place + 1) > map.first_room(place), "%s is in the world" % biome)
		var fights: int = 0
		for room in range(map.first_room(place), map.first_room(place + 1)):
			if map.room_kinds[room] == &"fight":
				fights += 1
				check_equal((registry.call(&"get_resource", &"rooms", map.room_templates[room]) as RoomBase).biome, biome, "room %d: %s's own fight room" % [room, biome])
				for foe: StringName in flow.life.fights[room].enemies:
					var data := registry.call(&"get_resource", &"enemies", foe) as EnemyBase
					check(data != null and data.biomes.has(biome), "room %d: %s is a foe of %s" % [room, foe, biome])
		check(fights > 0, "%s has fights" % biome)
		var hall: int = _room(place, &"boss")
		check(hall >= 0 and flow.life.fights[hall].enemies.size() == 1, "%s has its boss in its hall" % biome)
		bosses.append(flow.life.fights[hall].enemies[0])
	check_equal(bosses[2], &"castaway", "the Castaway on the shore")
	check_equal(bosses[3], &"shears", "the Shears in the gardens")
	for boss: StringName in bosses:
		check_equal(bosses.count(boss), 1, "each place its own boss: %s" % [bosses])
	for biome: StringName in PLACES.slice(1):
		check(_room(_place_of(biome), &"rest") >= 0, "a rest room to come into %s by" % biome)


## A fourth place leaves the first three as hard as they were and goes on by the same steps
## (docs/milestones/castle-gardens.md, "In the world run").
func test_the_places_get_harder_by_even_steps() -> void:
	var rules: WorldRules = (registry.call("get_resource", &"runs", &"crypt") as RunDefinition).world
	for before in PLACES.size():
		check_equal(WorldRules.biome_scale(before, before, rules.depth_step, rules.boss_step), 1.0 + 0.25 * before, "%d joins deep, every boss before it down" % before)


## In a run with no wizard's castle: past one the run ends there, by its own ending (test_last_place_door.gd).
func test_the_last_gate_opens_with_the_last_boss() -> void:
	var run: RunDefinition = (registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition).copied()
	run.id = &"crypt_without_the_castle"
	run.world.biomes_held = PLACES.size()
	registry.call(&"add", &"runs", run)
	flow.run_id_to_play = run.id
	check(flow.start_run(0), "the run starts")
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	registry.call(&"remove", &"runs", run.id)
	check_equal(flow.biome.map.last_place, -1, "it has no last place")
	var told: Dictionary[int, int] = {}
	var picks := PackedInt32Array()
	var on_place: Callable = func(room: int, place: int) -> void: told[room] = place
	var on_pick: Callable = func(room: int, _spots: PackedVector2Array) -> void: picks.append(room)
	EventBus.of(root).run_place_told.connect(on_place)
	EventBus.of(root).room_staffs_due.connect(on_pick)
	for place in PLACES.size():
		check(flow.gates.portal_room == GatherDoors.NONE, "%d bosses down: no last gate" % place)
		var hall: int = _room(place, &"boss")
		flow.life.fights[hall] = RoomFight.new()
		flow.call(&"_enter_biome_room", hall)
		check(flow.life.has(hall, RoomLife.CLEARED), "the boss of place %d is down" % place)
		check_equal(told.get(hall, 0), place + 1, "its room told as of the run's place %d" % (place + 1))
	EventBus.of(root).run_place_told.disconnect(on_place)
	EventBus.of(root).room_staffs_due.disconnect(on_pick)
	check_equal(picks, PackedInt32Array([_room(0, &"boss"), _room(1, &"boss"), _room(2, &"boss")]), "each boss leaves a pick of staffs, but the last: the run ends there")
	check(flow.gates.portal_room == _room(PLACES.size() - 1, &"boss"), "the last boss down opens it, where it fell")


func test_three_more_players_join_wherever_the_party_is() -> void:
	check(flow.start_run(0), "the run starts")
	_ticks(20)
	for seat: int in [1, 2]:
		input.add_virtual_device(seat)
		_ticks(20)
		check(_wizard(seat) != null, "seat %d came in" % seat)
		check_equal(_wizard(seat).room, 0, "seat %d stands in the start room" % seat)
		check(flow.laying.ready_at(_wizard(seat).local_place(), flow.biome.laid_set()), "on a piece laid")
	_wizard(0).set_local_place(flow.biome.room_rect(_room(_place_of(&"shore"), &"rest")).get_center())
	_ticks(20)
	input.add_virtual_device(3)
	_ticks(20)
	check(_wizard(3) != null and _wizard(3).room == _wizard(0).room, "seat 3 comes in beside the first, far from the start room")


func test_four_players_in_four_places_play_on_the_same_after_a_snapshot() -> void:
	for seat: int in [1, 2, 3]:
		input.add_virtual_device(seat)
	check(flow.start_run(0), "the run starts for four")
	var spots: Array[int] = [0, _room(_place_of(&"graveyard"), &"rest"), _room(_place_of(&"shore"), &"fight"), _room(_place_of(&"gardens"), &"rest")]
	for seat in 4:
		_wizard(seat).set_local_place(flow.biome.room_rect(spots[seat]).get_center())
	_ticks(TICKS)
	for seat in 4:
		check_equal(_wizard(seat).room, spots[seat], "seat %d is where it was put" % seat)
		check(flow.laying.ready_at(_wizard(seat).local_place(), flow.biome.laid_set()), "seat %d stands on a piece laid" % seat)
	var areas: Dictionary = tick.state_areas()
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	var played := PackedInt64Array()
	for at in TICKS:
		tick.run(DT)
		played.append(_hash())
	check_equal(snapshot.restore(areas, root), PackedStringArray(), "restored")
	for at in TICKS:
		tick.run(DT)
		if _hash() != played[at]:
			check(false, "tick %d after the restore: another state" % at)
			return


func _hash() -> int:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.whole(SimHash.areas(tick.state_areas(), walk))
