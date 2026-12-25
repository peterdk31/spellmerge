extends "res://tests/support/suite.gd"
## Broken props that rise again while their room's fight lasts (`RoomBase.regrowth`, Flow's `Regrowth`;
## graveyard GY10), on the real autoloads: by the clock and one by one, as an attack calls them up
## (`props_raise_requested`), never under a body, the same through a snapshot; none once the room is cleared.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const LAIR: StringName = &"test_regrowth_lair"
const BOSS_ID: StringName = &"test_regrowth_boss"
const STONE: StringName = &"tombstone_slab"
const AFTER: float = 2.0
const RISE: float = 0.8
const DT: float = 1.0 / 60.0

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus
var registry: Node
var _room: int = 0


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	if registry.call("get_resource", &"bosses", BOSS_ID) == null:
		var data: EnemyBase = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
		data.id = BOSS_ID
		data.boss = true
		data.biomes = [LAIR] as Array[StringName]
		data.contact_damage = 0
		data.move_speed = 0.0
		data.staffs = [] as Array[StaffCards]
		data.phases = [] as Array[EnemyPhase]
		registry.call("add", &"bosses", data)
	SessionRules.machine().boss_intros = 0


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		input.leave(seat)
	await commands_applied()
	tick.begin_run()


## The room's fight on, `count` stones stood in a row across it, 60 px apart, its wizard below the first.
func _begin(count: int, grows: bool = true) -> Array[Actor]:
	var room := ARENA.duplicate() as RoomBase
	room.id = &"test_regrowth_room" if grows else &"test_no_regrowth_room"
	if grows:
		room.regrowth = PropRegrowth.new()
		room.regrowth.props = [STONE] as Array[StringName]
		room.regrowth.after = AFTER
	flow.run_id_to_play = PinnedRun.pin(registry, room, LAIR, RoomKind.FILL_BOSS)
	input.add_virtual_device(0)
	events.emit_signal("play_requested", 0)
	tick.run(DT)
	for enemy: Node in flow.get(&"_enemies"):
		while (enemy as Actor).is_spawning():
			tick.run(DT)
	var wizard := flow.get_wizard(0) as Actor
	wizard.health.invincible = true
	_room = wizard.room
	var middle: Vector2 = flow.biome.room_rect(_room).get_center()
	var data := registry.call("get_resource", RoomContents.PROP_FOLDER, STONE) as PropBase
	var stones: Array[Actor] = []
	for n in count:
		var at: Vector2 = _grid().nearest_ground(middle + Vector2(60.0 * n - 30.0 * (count - 1), 0.0), 16.0).floor()
		stones.append(flow.contents.stand_prop(flow.world, data, at) as Actor)
	wizard.set_place(stones[0].place() + Vector2(0.0, 40.0))
	_run(0.05)
	return stones


func _grid() -> RoomGrid:
	return root.get_node("Projectiles").call("grid") as RoomGrid


func _run(seconds: float) -> void:
	for i in ceili(seconds / DT):
		tick.run(DT)


func _break(stone: Actor) -> void:
	stone.combat.call("hit", (flow.get_wizard(0) as Actor).id, stone, 1.0e6, Vector2.RIGHT)


## The stones as they stand now: [place, the state, whether it rises], the first by the x of their places.
func _stones() -> Array[Array]:
	var found: Array[Array] = []
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == STONE:
			found.append([prop.place(), prop.state_triggers.state_id(), prop.is_spawning()])
	found.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector2).x < (b[0] as Vector2).x)
	return found


func _count(state: StringName, rises: bool) -> int:
	return _stones().filter(func(row: Array) -> bool: return row[1] == state and row[2] == rises).size()


func test_broken_ones_rise_again_one_by_one() -> void:
	var stones: Array[Actor] = _begin(2)
	var places: Array[Vector2] = [stones[0].place(), stones[1].place()]
	_break(stones[0])
	_break(stones[1])
	_run(AFTER - 0.2)
	check_equal(_count(&"rubble", false), 2, "both lie broken till then")
	_run(0.3)
	check_equal(_stones(), [[places[0], &"intact", true], [places[1], &"rubble", false]] as Array[Array], "the first rises where it stood, alone")
	_run(RISE)
	check_equal(_stones(), [[places[0], &"intact", false], [places[1], &"intact", true]] as Array[Array], "it stands and the second rises")
	_run(RISE + 0.1)
	check(_count(&"intact", false) == 2 and flow.regrowth.rooms.is_empty(), "both stand, whole")


## It stops no shot before it stands, and does after; its ground is told to the walkers' grid at once.
func test_it_covers_once_it_stands() -> void:
	var stones: Array[Actor] = _begin(1)
	var at: Vector2 = stones[0].place()
	_break(stones[0])
	_run(0.1)
	check(not _grid().circle_blocked(at + Vector2(0.0, -5.0), 2.0, true), "rubble is walked over")
	_run(AFTER)
	var risen: Actor = _risen()
	check(risen != null and risen.is_spawning(), "it rises")
	if risen == null:
		return
	check(_grid().circle_blocked(at + Vector2(0.0, -5.0), 2.0, true), "nobody walks onto it")
	var health: float = risen.health.health
	risen.combat.call("hit", (flow.get_wizard(0) as Actor).id, risen, 10.0, Vector2.RIGHT)
	check_equal(risen.health.health, health, "nothing hits it yet")
	_run(RISE + 0.1)
	risen.combat.call("hit", (flow.get_wizard(0) as Actor).id, risen, 10.0, Vector2.RIGHT)
	check(risen.health.health < health, "it is hit once it stands")
	_break(risen)
	_run(AFTER + RISE + 0.3)
	check_equal(_count(&"intact", false), 1, "and rises again each time it breaks")


func _risen() -> Actor:
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == STONE and prop.state_triggers.in_first_state():
			return prop
	return null


func test_it_waits_while_somebody_stands_there() -> void:
	var stones: Array[Actor] = _begin(1)
	var at: Vector2 = stones[0].place()
	_break(stones[0])
	_run(0.1)
	var wizard := flow.get_wizard(0) as Actor
	wizard.set_place(at + Vector2(0.0, -5.0))
	_run(AFTER + 0.5)
	check_equal(_count(&"rubble", false), 1, "it waits")
	wizard.set_place(at + Vector2(0.0, 40.0))
	_run(0.1)
	check_equal(_count(&"intact", true), 1, "and rises as they are gone")


## An attack's call: the nearest to the player first, at once and together; the clock's go on after.
func test_an_attack_calls_them_up() -> void:
	var stones: Array[Actor] = _begin(3)
	for stone in stones:
		_break(stone)
	_run(0.1)
	events.props_raise_requested.emit((flow.get_wizard(0) as Actor).id, 2)
	_run(0.05)
	var now: Array[Array] = _stones()
	check(now[0][2] == true and now[1][2] == true and now[2][1] == &"rubble", "the two nearest rise together: %s" % [now])
	events.props_raise_requested.emit((flow.get_wizard(0) as Actor).id, 9)
	_run(0.05)
	check_equal(_count(&"intact", true), 3, "a call for more takes what there is")


func test_a_call_is_dealt_round_the_players() -> void:
	var rows := Regrowth.new()
	var places: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(10.0, 0.0), Vector2(20.0, 0.0), Vector2(300.0, 0.0), Vector2(5.0, 0.0)]
	for n in places.size():
		rows.broke(0 if n < 4 else 1, 100 + n, 5.0)
	rows.broke(0, 100, 5.0)
	check_equal(rows.rooms.size(), 5, "one row a prop")
	var at: Callable = func(row: int) -> Vector2: return places[row]
	rows.call_up(0, 2, PackedVector2Array([Vector2(0.0, 0.0), Vector2(200.0, 0.0)]), at)
	check_equal(rows.called, PackedByteArray([1, 0, 0, 1, 0]), "each player's nearest, none of another room")
	rows.call_up(0, 2, PackedVector2Array(), at)
	check_equal(rows.called, PackedByteArray([1, 0, 0, 1, 0]), "none with nobody standing")


func test_only_while_the_fight_lasts_and_only_where_the_room_says() -> void:
	var stones: Array[Actor] = _begin(1)
	_break(stones[0])
	_run(0.2)
	for enemy: Node in (flow.get(&"_enemies") as Array).duplicate():
		(enemy as Actor).combat.call("hit", (flow.get_wizard(0) as Actor).id, enemy, 1.0e6, Vector2.RIGHT)
	_run(AFTER + 1.0)
	check(_count(&"rubble", false) == 1 and flow.regrowth.rooms.is_empty(), "cleared, it stays broken")


func test_a_room_that_does_not_say_so_keeps_its_rubble() -> void:
	var stones: Array[Actor] = _begin(1, false)
	_break(stones[0])
	events.props_raise_requested.emit((flow.get_wizard(0) as Actor).id, 3)
	_run(AFTER + 1.0)
	check(_count(&"rubble", false) == 1 and flow.regrowth.rooms.is_empty(), "as every room's")


func test_a_snapshot_goes_on_the_same() -> void:
	var stones: Array[Actor] = _begin(2)
	_break(stones[0])
	_break(stones[1])
	_run(0.5)
	var snapshot := Snapshot.take(tick.call(&"state_areas"), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	_run(AFTER)
	var hashes: Dictionary = SimHash.areas(tick.call(&"state_areas"), StateWalk.new())
	check(_count(&"intact", true) + _count(&"intact", false) > 0, "one rose")
	check_equal(snapshot.restore(tick.call(&"state_areas"), root), PackedStringArray(), "restored without problems")
	check_equal(_count(&"rubble", false), 2, "both broken again")
	_run(AFTER)
	check_equal(SimHash.areas(tick.call(&"state_areas"), StateWalk.new()), hashes, "every area as it was the first time")


## Every room whose props rise again names props and a style of the game, and its stones take no status
## (the owner, 2026-12-22: "Being hit once mustn't mean being hit ten times"; a burning or charged stone
## struck whoever took cover by it).
func test_the_games_rooms_name_what_is_there() -> void:
	var rooms: int = 0
	for id: StringName in registry.call("get_ids", &"rooms"):
		var room := registry.call("get_resource", &"rooms", id) as RoomBase
		if room.regrowth == null:
			continue
		rooms += 1
		check_equal(room.regrowth.problems(String(id), func(folder: StringName, name: StringName) -> Resource: return registry.call("get_resource", folder, name)), PackedStringArray(), "%s" % id)
	check(rooms > 0, "the boss's hall at least")
	for id: StringName in [&"tombstone_ring", &"tombstone_round", &"tombstone_slab", &"tombstone_mourner"]:
		var stone := PropBody.make(registry.call("get_resource", &"props", id) as PropBase)
		own(stone)
		for status: StringName in [&"burn", &"chill", &"static"]:
			check_equal(stone.prop.stats.resist_of(status), 1.0, "%s: %s" % [id, status])


func test_it_may_rise_from_more_than_one_state() -> void:
	var rule := PropRegrowth.new()
	rule.props = [STONE] as Array[StringName]
	rule.also_broken = [&"cracked"] as Array[StringName]
	for state: StringName in [&"rubble", &"cracked", &"intact"]:
		check_equal(rule.takes(STONE, state), state != &"intact", "from %s" % state)
	var known: Callable = func(folder: StringName, name: StringName) -> Resource: return root.get_node("Registry").call("get_resource", folder, name)
	check_equal(rule.problems("a room", known), PackedStringArray(), "states its prop has")
	rule.also_broken = [&"nowhere"] as Array[StringName]
	check_equal(rule.problems("a room", known).size(), 1, "one it has not is named")
