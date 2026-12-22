extends "res://tests/support/suite.gd"
## What a boss's burial leaves (`BossBurial.leaves`, Flow's `Graves`), on the real autoloads: a test boss of
## a pinned one-room biome dies, its grave is told clear of what the room lays out, and a stone rises there
## once it is due and nobody stands in its way; it is a prop as any other and stays. A snapshot in between
## goes on the same.

const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const BOSS_ID: StringName = &"test_buried_boss"
const LAIR: StringName = &"test_grave_lair"
const STONE: StringName = &"tombstone_mourner"
const AFTER: float = 1.2
const DT: float = 1.0 / 60.0

var flow: FlowScript
var tick: TickScript
var input: Node
var events: EventBus
var registry: Node
var _buried: Array[Array] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	events = EventBus.of(root)
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_buried.clear()
	events.boss_buried.connect(_on_buried)
	if registry.call("get_resource", &"bosses", BOSS_ID) == null:
		registry.call("add", &"bosses", _make_boss())
	SessionRules.machine().boss_intros = 0


func after_each() -> void:
	events.boss_buried.disconnect(_on_buried)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	for seat in 4:
		input.leave(seat)
	await commands_applied()
	tick.begin_run()


func _on_buried(actor: int, at: Vector2) -> void:
	_buried.append([actor, at])


func _make_boss() -> EnemyBase:
	var data: EnemyBase = (registry.call("get_resource", &"enemies", &"ember_imp") as EnemyBase).duplicate() as EnemyBase
	data.id = BOSS_ID
	data.boss = true
	data.biomes = [LAIR] as Array[StringName]
	data.contact_damage = 0
	data.staffs = [] as Array[StaffCards]
	data.phases = [] as Array[EnemyPhase]
	data.burial = BossBurial.new()
	data.burial.seconds = 1.0
	data.burial.leaves = STONE
	data.burial.leaves_after = AFTER
	return data


## The boss killed at `at` (INF: where it stands), its wizard far off; its actor id and where it died.
func _kill(at: Vector2 = Vector2.INF) -> Actor:
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_BOSS)
	input.add_virtual_device(0)
	events.emit_signal("play_requested", 0)
	var boss: Actor = null
	for enemy: Node in flow.get(&"_enemies"):
		if (enemy as Actor).data.id == BOSS_ID:
			boss = enemy as Actor
	check(boss != null, "it is in the room")
	if boss == null:
		return null
	tick.run(DT)
	var here: Vector2 = boss.place() if at == Vector2.INF else at
	(flow.get_wizard(0) as Actor).set_place(_grid().nearest_ground(here + Vector2(-120.0, 0.0), 8.0))
	while boss.is_spawning():
		tick.run(DT)
	boss.set_place(here)
	boss.combat.call("hit", (flow.get_wizard(0) as Actor).id, boss, 1.0e6, Vector2.RIGHT)
	return boss


func _grid() -> RoomGrid:
	return root.get_node("Projectiles").call("grid") as RoomGrid


func _stones() -> Array[Actor]:
	var found: Array[Actor] = []
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == STONE:
			found.append(prop)
	return found


func _run(seconds: float) -> void:
	for i in ceili(seconds / DT):
		tick.run(DT)


func test_a_stone_rises_on_its_grave_once_nobody_is_in_the_way() -> void:
	var boss: Actor = _kill()
	if boss == null:
		return
	_run(0.1)
	check_equal(_buried.size(), 1, "its grave is told, once")
	var grave: Vector2 = _buried[0][1]
	var wizard := flow.get_wizard(0) as Actor
	wizard.set_place(grave)
	_run(AFTER + 0.5)
	check(_stones().is_empty(), "it waits while someone stands there")
	check(wizard.place().distance_to(grave) < 1.0, "and moves nobody")
	wizard.set_place(grave + Vector2(-24.0, 0.0))
	_run(0.05)
	var stones: Array[Actor] = _stones()
	check_equal(stones.size(), 1, "it rises as they are gone")
	if stones.is_empty():
		return
	check_equal(stones[0].place(), grave, "where the boss lies")
	check(_grid().footprint_of(stones[0].id).has_area(), "solid from the start, so nobody is under it")
	_run(3.0)
	check(not stones[0].is_spawning() and _stones().size() == 1 and flow.graves.rooms.is_empty(), "it stands, one, and stays")
	stones[0].combat.call("hit", wizard.id, stones[0], 1.0e6, Vector2.RIGHT)
	_run(0.1)
	check_equal(stones[0].state_triggers.state_id(), &"rubble", "breaks as any other")
	check(not _grid().footprint_of(stones[0].id).has_area(), "and is walked over then")


## Regression (review): rubble counted as somebody in the way, for good.
func test_rubble_on_the_grave_does_not_keep_it_down() -> void:
	if _kill() == null:
		return
	_run(0.1)
	var data := registry.call("get_resource", RoomContents.PROP_FOLDER, &"tombstone_round") as PropBase
	var old := flow.contents.stand_prop(flow.world, data, flow.graves.places[0]) as Actor
	old.combat.call("hit", (flow.get_wizard(0) as Actor).id, old, 1.0e6, Vector2.RIGHT)
	_run(AFTER + 0.2)
	check_equal(old.state_triggers.state_id(), &"rubble", "broken there")
	check_equal(_stones().size(), 1, "the stone rises all the same")


## Something solid stood on the grave since it was dug keeps the stone down till it is broken.
func test_a_solid_prop_on_the_grave_keeps_it_down() -> void:
	if _kill() == null:
		return
	_run(0.1)
	var data := registry.call("get_resource", RoomContents.PROP_FOLDER, &"tombstone_round") as PropBase
	var other := flow.contents.stand_prop(flow.world, data, flow.graves.places[0]) as Actor
	_run(AFTER + 0.2)
	check(_stones().is_empty(), "it waits")
	other.combat.call("hit", (flow.get_wizard(0) as Actor).id, other, 1.0e6, Vector2.RIGHT)
	_run(0.2)
	check_equal(_stones().size(), 1, "and rises once that is rubble")


## A small stone inside the room asked for is seen, where the grid's own look at a big circle's rim misses it.
func test_a_small_stone_near_leaves_no_slot() -> void:
	if _kill() == null:
		return
	var grid: RoomGrid = _grid()
	var at: Vector2 = Vector2.INF
	for n in 200:
		var there: Vector2 = grid.bounds().position + grid.bounds().size * Vector2(fmod(float(n) * 0.137, 1.0), fmod(float(n) * 0.391, 1.0))
		if Graves.room_round(there.floor(), grid):
			at = there.floor()
			break
	check(at != Vector2.INF, "an open place")
	var missed: int = 0
	for turn in 24:
		var off: Vector2 = Vector2.from_angle(TAU * float(turn) / 24.0) * 17.0
		grid.set_footprint(200, at + off, Vector2(24.0, 10.0), 0.0)
		check(not Graves.room_round(at, grid), "seen at %s" % off)
		missed += 0 if grid.circle_blocked(at, Graves.ROOM, true) else 1
	grid.set_footprint(200, Vector2.ZERO, Vector2.ZERO, 0.0)
	check(missed > 0, "some the rim alone misses")


## Never in a way's mouth, over a hole or up against a wall or another stone: there is room round it.
func test_it_can_be_walked_round_wherever_it_died() -> void:
	var boss: Actor = _kill()
	if boss == null:
		return
	var room: Rect2 = flow.biome.room_rect(boss.room)
	var number: int = boss.room
	_run(0.1)
	var burial: BossBurial = boss.data.burial if is_instance_valid(boss) else _make_boss().burial
	# As a real boss's room: rewards and the way home come in it.
	var kind := flow.call(&"_kind_of", number) as RoomKind
	kind.rewards = &"boss"
	flow.gates.homes[number] = 1
	var stood: int = 0
	var boxes: int = 0
	var tall: float = (registry.call("get_resource", RoomContents.PROP_FOLDER, STONE) as PropBase).extent().size.y
	for i in 60:
		var at: Vector2 = room.position + room.size * Vector2(fmod(float(i) * 0.137, 1.0), fmod(float(i) * 0.391, 1.0))
		if _grid().circle_blocked(at, 6.0, true):
			continue
		flow.graves.clear()
		var body := Actor.new()
		# It lies there as a walking body does: no solid ground of its own.
		var feet := Footprint.new()
		feet.solid = false
		body.add_child(feet)
		body.data = EnemyBase.new()
		body.data.burial = burial
		body.position = at
		body.room = number
		flow.world.add_child(body)
		flow.call(&"_dig_grave", body)
		body.free()
		var grave: Vector2 = flow.graves.places[0]
		if flow.graves.props[0] == &"":
			continue
		stood += 1
		check(not _grid().circle_blocked(grave, Graves.ROOM, true), "%s: room all round" % at)
		for box: Rect2 in flow.call(&"_laid_out", number) as Array[Rect2]:
			boxes += 1
			check(not box.grow_side(SIDE_BOTTOM, tall).has_point(grave), "%s: clear of what the room lays out, which it would cover from below" % at)
		var drops: Vector2 = BossBurial.beside(_make_boss(), at, _grid())
		check(absf(drops.x - grave.x) >= 24.0 or absf(drops.y - grave.y) >= 24.0, "%s: clear of what it drops" % at)
	kind.rewards = &""
	flow.gates.homes[number] = 0
	check(boxes >= stood * 2, "the room lays something out (%d)" % boxes)
	check(stood >= 20, "most graves have a stone (%d)" % stood)


func test_a_snapshot_before_it_is_due_goes_on_the_same() -> void:
	if _kill() == null:
		return
	_run(0.5)
	var areas: Dictionary = tick.call(&"state_areas")
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken without problems")
	_run(AFTER + 0.5)
	var hashes: Dictionary = SimHash.areas(tick.call(&"state_areas"), StateWalk.new())
	check_equal(_stones().size(), 1, "it stands")
	check_equal(snapshot.restore(tick.call(&"state_areas"), root), PackedStringArray(), "restored without problems")
	check(_stones().is_empty() and flow.graves.rooms.size() == 1, "still to come")
	_run(AFTER + 0.5)
	check_equal(SimHash.areas(tick.call(&"state_areas"), StateWalk.new()), hashes, "every area as it was the first time")


func test_a_run_ended_leaves_no_grave() -> void:
	if _kill() == null:
		return
	_run(0.1)
	flow.stop_run()
	check(flow.graves.rooms.is_empty(), "none in the next one")


func test_the_place_is_the_nearest_clear_one() -> void:
	var here := Vector2(100.0, 100.0)
	check_equal(Graves.spot(here, func(_at: Vector2) -> bool: return true), here, "where it died")
	check_equal(Graves.spot(here, func(at: Vector2) -> bool: return at.x >= 124.0), Vector2(124.0, 100.0), "else the nearest")
	check_equal(Graves.spot(here, func(_at: Vector2) -> bool: return false), Vector2.INF, "none")
	var ground := Rect2(88.0, 90.0, 24.0, 10.0)
	check(not Graves.out_of_the_way(Vector2(118.0, 95.0), 6.0, ground) and Graves.out_of_the_way(Vector2(121.0, 95.0), 6.0, ground), "its body's own width")


## Every boss's burial that leaves something names a prop and a style of the game.
func test_what_the_games_burials_leave_is_there() -> void:
	for id: StringName in registry.call("get_ids", &"bosses"):
		var burial: BossBurial = (registry.call("get_resource", &"bosses", id) as EnemyBase).burial
		if burial == null or burial.leaves == &"":
			continue
		check(registry.call("get_resource", RoomContents.PROP_FOLDER, burial.leaves) is PropBase, "%s: its prop" % id)
		check(registry.call("get_resource", SpawnStyle.FOLDER, burial.leaves_style) is SpawnStyle, "%s: its style" % id)
