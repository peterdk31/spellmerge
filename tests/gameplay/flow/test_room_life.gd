extends "res://tests/support/suite.gd"
## Room life (connected biomes CB3, docs/milestones/connected-biomes.md, "Room state", "A room is
## awake"), on the real autoloads: a biome started by Flow (`start_biome`, the split test map: the
## nave the start room, the antechamber west and the ossuary court east, tests/support/biome_maps.gd).
## Its start room is entered as it starts; a fight starts as a wizard's own body steps past a mouth
## onto its room and seals it one way (nobody inside leaves, a teammate walks in); it is cleared with
## its last enemy and opens. A swap or a portal never takes a body out of a sealed fight, and a
## teleport crosses an open doorway but not a seal. A possessed enemy leaves its room, which is
## cleared without it, and fights for the room it ends in. A room nobody is in sleeps; a shot wakes
## it; a sleeping room waits as if no time had passed (its burning pillar against one that never
## slept). A downed wizard crawls in a biome.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const DT: float = 1.0 / 60.0
const IMP: StringName = &"ember_imp"
const NativeScript := preload("res://core/native/native.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var frames: Node
var registry: Node
var projectiles: Node
var combat: Node
var actors: Node
var entered: Array[int] = []
var cleared: Array[int] = []
var built: Array[int] = []
var _sources: Array[Walk] = []


## A seat's frames: it walks `move`, nothing else.
class Walk:
	extends FrameSource
	var move: Vector2 = Vector2.ZERO

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move(move)


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	frames = root.get_node("Frames")
	registry = root.get_node("Registry")
	projectiles = root.get_node("Projectiles")
	combat = root.get_node("Combat")
	actors = root.get_node("Actors")
	entered.clear()
	cleared.clear()
	built.clear()
	_sources.clear()
	events.connect("room_entered", _on_entered)
	events.connect("room_cleared", _on_cleared)
	events.connect("room_built", _on_built)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.disconnect("room_entered", _on_entered)
	events.disconnect("room_cleared", _on_cleared)
	events.disconnect("room_built", _on_built)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		frames.call("set_source", seat, null)
		input.leave(seat)
	tick.begin_run()


func _on_entered(_room_id: StringName, room: int) -> void:
	entered.append(room)


func _on_cleared(_room_id: StringName, room: int) -> void:
	cleared.append(room)


func _on_built(_room_id: StringName, room: int, _layout: Node) -> void:
	built.append(room)


## The split map started with `players` seats, the antechamber's and the court's fights `west` and
## `east` (enemy ids).
func _start(players: int, west: Array[StringName], east: Array[StringName]) -> BiomeMap:
	var map: BiomeMap = BiomeMaps.split(registry)
	for seat in players:
		input.add_virtual_device(seat)
		var walk := Walk.new()
		_sources.append(walk)
		frames.call("set_source", seat, walk)
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of(west), RoomFight.of(east)]
	check(flow.start_biome(0, map, fights), "the biome starts")
	return map


func _ticks(count: int) -> void:
	for _i in count:
		tick.run(DT)


func _wizard(seat: int) -> Actor:
	return flow.get_wizard(seat) as Actor


func _grid() -> RoomGrid:
	return projectiles.call(&"grid") as RoomGrid


## A point of room `room` `inside` pixels in from its socket facing `facing`, on the socket's line.
func _by_socket(map: BiomeMap, room: int, facing: int, inside: float) -> Vector2:
	return BiomeMaps.socket_point(registry, map, room, facing) - RoomSocket.way(facing) * inside


## Every enemy of the fight in `room` down and gone.
func _beat(room: int) -> void:
	for enemy: Node in flow.get(&"_enemies").duplicate():
		var body := enemy as Actor
		if body != null and body.room == room:
			events.emit_signal("enemy_died", 0, body, body.position, -1)
			body.get_parent().remove_child(body)
			body.free()


func test_the_start_room_is_entered_and_every_piece_built_and_placed() -> void:
	var map: BiomeMap = _start(1, [IMP], [IMP])
	check_equal(flow.mode, FlowScript.MODE_RUN, "a biome's run")
	check_equal(built, [0, 1, 2, 3, 4] as Array[int], "every room and then every bridge is built, in order")
	check_equal(entered, [0] as Array[int], "the start room is entered as the biome starts")
	check_equal(cleared, [0] as Array[int], "and, with no fight, cleared")
	check_equal(_grid().places(), 5, "the grid knows every piece as a place")
	check(map.room_places[0] == flow.biome.map.room_places[0], "the start room is the map's room 0")
	check_equal(_wizard(0).room, 0, "the wizard stands in the start room")
	var camera: Camera2D = flow.world.find_children("*", "Camera2D", true, false)[0] as Camera2D
	check_equal(camera.limit_right, ceili(flow.biome.area().end.x), "the camera's limits are the biome's pieces'")
	check(flow.biome.area().end.x < (projectiles.call(&"bounds") as Rect2).end.x, "the shots' bounds reach past them")
	check(float(projectiles.call(&"room_size")) < (projectiles.call(&"bounds") as Rect2).size.x, "a growing shot grows to a room's side, not the biome's")


func test_every_piece_is_announced_so_a_mirrored_one_is_drawn_mirrored() -> void:
	var ground: Node = root.get_node("Feel").get_node_or_null("Ground")
	if ground == null or not NativeScript.loaded():
		push_warning("SKIP: the ground is drawn at layout by the native module only")
		return
	var map: BiomeMap = BiomeMaps.split(registry, [0, PieceShape.MIRROR_X | PieceShape.MIRROR_Y, 0] as Array[int])
	check_equal(map.problems(BiomeMaps.shapes(registry, map)), PackedStringArray(), "the nave mirrored both ways makes a sound map")
	var before: int = int(ground.get(&"drawn"))
	var laid: Array[Node] = []
	var hear: Callable = func(_room_id: StringName, _room: int, layout: Node) -> void: laid.append(layout)
	events.connect("room_built", hear)
	input.add_virtual_device(0)
	check(flow.start_biome(0, map, [] as Array[RoomFight]), "the biome starts")
	events.disconnect("room_built", hear)
	# A far piece's drawing waits for its frame (gameplay/feel/laid_looks.gd); every one drawn now.
	root.get_node("Feel").call("laid_looks").call("finish")
	# Every piece is announced (`room_built`), so Feel's ground hears each one as it is laid.
	check_equal(laid.size(), map.rooms() + map.bridges(), "every room and bridge is announced as it is laid")
	# Each mirrored piece is drawn mirrored; an unmirrored one keeps its baked art, which is the
	# drawing as shown (test_ground_drawing.gd), so it is not drawn again (#972).
	var mirrored: int = 0
	for layout: Node in laid:
		var floor_sprite := layout.get_node("Floor") as Sprite2D
		if layout.get_meta(PieceShape.GROUND_MIRROR_META, Vector2i.ZERO) != Vector2i.ZERO:
			mirrored += 1
			check(floor_sprite.texture is ImageTexture, "%s: mirrored, its floor is the one drawn mirrored" % layout.name)
		else:
			check(not (floor_sprite.texture is ImageTexture), "%s: unmirrored, its floor is its baked art" % layout.name)
	check(mirrored >= 1, "the map lays a mirrored piece")
	check_equal(int(ground.get(&"drawn")) - before, mirrored, "every mirrored piece's ground is drawn once laid, and only those")
	var nave: Node = flow.biome.room_layout(0)
	check_equal(nave.get_meta(PieceShape.GROUND_MIRROR_META), Vector2i(1, 1), "the nave says it is mirrored")
	check((nave.get_node("Floor") as Sprite2D).texture is ImageTexture, "and its floor is the one drawn mirrored")


func test_a_fight_starts_past_a_mouth_and_seals_one_way() -> void:
	var map: BiomeMap = _start(2, [IMP], [])
	_ticks(1)
	var one: Actor = _wizard(0)
	var two: Actor = _wizard(1)
	# Seat 0 just inside the antechamber from its bridge; seat 1 on that bridge, outside.
	one.set_place(_by_socket(map, 1, RoomSocket.Facing.EAST, 24.0))
	two.set_place(_by_socket(map, 1, RoomSocket.Facing.EAST, -48.0))
	_ticks(1)
	check(entered.has(1), "the antechamber is entered as a wizard stands on it")
	check(flow.life.has(1, RoomLife.SEALED) and _grid().is_sealed(1), "its fight starts and seals it")
	check_equal(flow.enemies_left(), 1, "its imp is the fight's")
	_sources[0].move = Vector2.RIGHT
	_sources[1].move = Vector2.LEFT
	_ticks(90)
	var room: Rect2 = flow.biome.room_rect(1)
	check(room.has_point(one.global_position), "the wizard inside does not leave it: %s" % one.global_position)
	check(room.has_point(two.global_position), "the teammate outside walks in: %s" % two.global_position)
	_beat(1)
	_ticks(1)
	check(cleared.has(1) and not _grid().is_sealed(1), "cleared, it opens")
	_ticks(90)
	check(not room.has_point(one.global_position), "and the wizard walks out: %s" % one.global_position)


func test_a_swap_or_a_portal_never_takes_a_body_out_of_a_sealed_fight() -> void:
	var map: BiomeMap = _start(2, [IMP], [])
	var one: Actor = _wizard(0)
	var two: Actor = _wizard(1)
	one.set_place(_by_socket(map, 1, RoomSocket.Facing.EAST, 24.0))
	_ticks(1)
	check(_grid().is_sealed(1), "the antechamber is sealed")
	var inside: Vector2 = one.global_position
	var outside: Vector2 = two.global_position
	check(not CarrierSwap.may_trade(_grid(), inside, outside), "a swap across the seal fizzles")
	check(not CarrierSwap.may_trade(_grid(), outside, inside), "either way")
	events.emit_signal("target_move_requested", -1, one, outside)
	check_equal(one.global_position, inside, "a body inside is not moved out")
	var door: Vector2 = _by_socket(map, 1, RoomSocket.Facing.EAST, 40.0)
	events.emit_signal("target_move_requested", -1, two, door)
	check_equal(two.global_position, door, "a body outside is moved in")
	check(CarrierSwap.may_trade(_grid(), door, inside), "a swap within the sealed room trades")
	check(not CarrierSwap.may_trade(_grid(), _by_socket(map, 0, RoomSocket.Facing.EAST, 24.0), _by_socket(map, 2, RoomSocket.Facing.WEST, 24.0)) or _grid().walk_way_clear(_by_socket(map, 0, RoomSocket.Facing.EAST, 24.0), _by_socket(map, 2, RoomSocket.Facing.WEST, 24.0)), "across open rooms a swap goes only along a way a body could walk")


func test_a_teleport_crosses_an_open_doorway_but_not_a_seal() -> void:
	var map: BiomeMap = _start(1, [IMP], [])
	var one: Actor = _wizard(0)
	# East out of the nave, across its open mouth onto the bridge to the court (no fight there yet).
	one.set_place(_by_socket(map, 0, RoomSocket.Facing.EAST, 24.0))
	one.mover.call(&"_teleport", Vector2(96.0, 0.0), 0)
	check(not flow.biome.room_rect(0).has_point(one.global_position), "the teleport crossed the nave's open mouth: %s" % one.global_position)
	# Into the sealed antechamber, then east again: the seal stops it inside.
	one.set_place(_by_socket(map, 1, RoomSocket.Facing.EAST, 24.0))
	_ticks(1)
	check(_grid().is_sealed(1), "the antechamber is sealed")
	one.mover.call(&"_teleport", Vector2(96.0, 0.0), 0)
	check(flow.biome.room_rect(1).has_point(one.global_position), "a teleport never leaves a sealed fight: %s" % one.global_position)


func test_a_possessed_enemy_leaves_its_room_cleared_without_it() -> void:
	var map: BiomeMap = _start(1, [IMP], [])
	var one: Actor = _wizard(0)
	one.set_place(_by_socket(map, 1, RoomSocket.Facing.EAST, 24.0))
	_ticks(1)
	var imp := flow.get(&"_enemies")[0] as Actor
	for _i in 240:
		if not imp.is_spawning():
			break
		_ticks(1)
	imp.drive(one.home_controller)
	_ticks(1)
	check(cleared.has(1) and not _grid().is_sealed(1), "a possessed enemy is no one's fight: its room is cleared without it")
	imp.set_place(_by_socket(map, 0, RoomSocket.Facing.WEST, 24.0))
	imp.release()
	_ticks(2)
	check_equal(imp.room, 0, "released in the start room, it belongs there")
	check(flow.life.has(0, RoomLife.CLEARED) and not _grid().is_sealed(0), "a cleared room never seals again")
	check(flow.life.is_awake(0), "and it keeps its new room awake")


func test_a_room_nobody_is_in_sleeps_and_a_shot_wakes_it() -> void:
	var map: BiomeMap = _start(1, [], [])
	_ticks(2)
	check(flow.life.is_awake(0), "the start room is awake")
	check(not flow.life.is_awake(2), "the court sleeps")
	var pillar: Actor = _pillar_in(2)
	check(pillar != null and actors.asleep[pillar.id] != 0, "and its pillar with it")
	var middle: Vector2 = flow.biome.room_rect(2).get_center()
	projectiles.call(&"spawn", -1, middle, Vector2.ZERO, 1.0)
	_ticks(1)
	check(flow.life.is_awake(2), "a shot flying there wakes it")
	check_equal(actors.asleep[pillar.id], 0, "and its pillar")
	_ticks(70)
	check(not flow.life.is_awake(2), "gone, it sleeps again")
	check(map != null, "the map was laid")


func test_a_sleeping_room_waits_as_if_no_time_had_passed() -> void:
	# Slept: the pillar's burn put on as the court sleeps, 60 ticks asleep, then a wizard in it.
	var map: BiomeMap = _start(1, [], [])
	_ticks(2)
	var pillar: Actor = _pillar_in(2)
	events.emit_signal("status_requested", -1, pillar, &"burn", 2.0, 1.0)
	var left: float = combat.call(&"status_left", pillar, &"burn")
	_ticks(60)
	check_equal(combat.call(&"status_left", pillar, &"burn"), left, "asleep, its burn waits")
	_wizard(0).set_place(flow.biome.room_rect(2).get_center())
	# The tick it is woken on (Flow wakes it after the bodies and Combat stepped).
	_ticks(1)
	_ticks(30)
	var slept: Array = [combat.call(&"status_left", pillar, &"burn"), pillar.health.health if pillar.health != null else -1.0]
	flow.stop_run()
	tick.begin_run()
	# Never slept: a wizard in the court from the start, the same burn, the same 30 ticks.
	map = _start(1, [], [])
	_wizard(0).set_place(flow.biome.room_rect(2).get_center())
	_ticks(2)
	pillar = _pillar_in(2)
	events.emit_signal("status_requested", -1, pillar, &"burn", 2.0, 1.0)
	_ticks(30)
	var awake: Array = [combat.call(&"status_left", pillar, &"burn"), pillar.health.health if pillar.health != null else -1.0]
	check_equal(slept, awake, "the room that slept plays on as the one that never did")
	check(float(slept[0]) < left, "and the burn ran while it was awake")


func test_a_downed_wizard_crawls_in_a_biome() -> void:
	_start(1, [], [])
	_ticks(1)
	var one: Actor = _wizard(0)
	one.health.take(one.health.health + 100.0)
	_ticks(1)
	check(one.is_downed(), "downed")
	var from: Vector2 = one.global_position
	_sources[0].move = Vector2.LEFT
	_ticks(30)
	var crawled: float = from.distance_to(one.global_position)
	check(crawled > 1.0, "it crawls: %.1f px" % crawled)
	check(crawled < one.mover.speed * 0.5 * Mover.CRAWL_SHARE * 1.5, "slowly: %.1f px in half a second" % crawled)


func test_a_fight_in_the_start_room_stands_away_from_its_wizards() -> void:
	input.add_virtual_device(0)
	var map: BiomeMap = BiomeMaps.split(registry)
	var fights: Array[RoomFight] = [RoomFight.of([IMP] as Array[StringName])]
	check(flow.start_biome(0, map, fights), "the biome starts")
	check_equal(_wizard(0).room, 0, "its wizard is known to be in the start room as its fight starts")
	check(flow.life.has(0, RoomLife.SEALED), "the start room's fight seals it")
	var imp := flow.get(&"_enemies")[0] as Actor
	check(imp.global_position.distance_to(_wizard(0).global_position) >= RoomSpawning.NEAR, "its imp stands away from the wizard: %s and %s" % [imp.global_position, _wizard(0).global_position])


func test_a_downed_wizard_crawling_in_starts_no_fight() -> void:
	var map: BiomeMap = _start(1, [IMP], [])
	_ticks(1)
	var one: Actor = _wizard(0)
	one.health.take(one.health.health + 100.0)
	_ticks(1)
	one.set_place(_by_socket(map, 1, RoomSocket.Facing.EAST, 24.0))
	_ticks(2)
	check(not entered.has(1) and not flow.life.has(1, RoomLife.SEALED), "a downed wizard in the antechamber starts nothing")


func test_each_fight_stands_at_its_own_scale() -> void:
	var map: BiomeMap = BiomeMaps.split(registry)
	input.add_virtual_device(0)
	input.add_virtual_device(1)
	var west: RoomFight = RoomFight.of([IMP, IMP] as Array[StringName], 1, 0, 0.0, 1.5)
	var east: RoomFight = RoomFight.of([IMP] as Array[StringName], 0, 0, 0.0, 2.0)
	check(flow.start_biome(0, map, [RoomFight.new(), west, east] as Array[RoomFight]), "the biome starts")
	_wizard(0).set_place(_by_socket(map, 1, RoomSocket.Facing.EAST, 24.0))
	_ticks(1)
	_wizard(1).set_place(_by_socket(map, 2, RoomSocket.Facing.WEST, 24.0))
	_ticks(1)
	var first: Actor = null
	for enemy: Node in flow.get(&"_enemies"):
		if (enemy as Actor).room == 1:
			first = enemy as Actor
	check(first != null and is_equal_approx(first.stat_scale, 1.5), "the antechamber's first imp at its scale")
	_beat(1)
	_ticks(2)
	var second: Actor = null
	for enemy: Node in flow.get(&"_enemies"):
		if (enemy as Actor).room == 1:
			second = enemy as Actor
	check(second != null and is_equal_approx(second.stat_scale, 1.5), "its second, standing after the court's fight began, still at its own: %s" % [second.stat_scale if second != null else -1.0])


func test_nothing_of_a_biome_outlives_its_run() -> void:
	_start(1, [], [])
	flow.stop_run()
	check(flow.get(&"_biome_start") == null and (flow.get(&"_biome_fights") as Array).is_empty(), "its map and fights go with it")
	check_equal(_grid().places(), 0, "and the grid's places")


## The first pillar standing in room `room`.
func _pillar_in(room: int) -> Actor:
	for body: Node in flow.room_props():
		var actor := body as Actor
		if actor != null and actor.room == room and actor.prop != null and String(actor.prop.id).contains("pillar"):
			return actor
	return null


## Regression (connected biomes CB8, the four-bot run on the crypt's biome): a room's place reaches
## over its lip past its mouth, and a wizard standing there, on the bridge outside the mouth, was in
## the room: its fight started and sealed with the wizard outside it, who could then pass no mouth.
## The bridge's place holds its rooms' lips past their mouths, so a room is entered only through its
## mouth, and the wizard is sealed in, never out.
func test_a_wizard_outside_a_mouth_is_on_the_bridge_and_enters_only_through_it() -> void:
	var map: BiomeMap = _start(1, [IMP], [] as Array[StringName])
	var socket: Vector2 = BiomeMaps.socket_point(registry, map, 1, RoomSocket.Facing.EAST)
	var outside: Vector2 = socket + RoomSocket.way(RoomSocket.Facing.EAST) * 12.0
	check(flow.biome.room_rect(1).has_point(outside), "the point is on the antechamber's lip, past its mouth")
	_wizard(0).set_place(outside)
	_ticks(1)
	check(_wizard(0).room >= map.rooms(), "there the wizard is on the bridge (%d)" % _wizard(0).room)
	check(not flow.life.has(1, RoomLife.ENTERED), "and the antechamber is not entered")
	_wizard(0).set_place(socket - RoomSocket.way(RoomSocket.Facing.EAST) * 24.0)
	_ticks(1)
	check_equal(_wizard(0).room, 1, "past its mouth the wizard is in the antechamber")
	check(flow.life.has(1, RoomLife.SEALED), "whose fight starts and seals")


## An actor table that counts its lookups (`node_of`).
class CountingActors extends ActorsScript:
	var looked: int = 0

	func node_of(id: int) -> Node:
		looked += 1
		return super(id)


## The performance pass (2026-11-21, round C): a tick's waking looks each open body up once (it
## looked every one up twice, a pass for the places and one for the sleep), and every body of a
## sleeping place is asleep, the rest awake, in one call to the actor table.
func test_waking_looks_each_body_up_once() -> void:
	var table := own(CountingActors.new()) as CountingActors
	var ids := PackedInt32Array()
	for n in 5:
		var body := own(Node2D.new()) as Node2D
		var id: int = table.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY)
		table.set_node(id, body)
		ids.append(id)
	var life := RoomLife.new()
	life.begin(2, 3, [] as Array[RoomFight])
	table.looked = 0
	life.wake(table, null)
	check_equal(table.looked, 5, "each body looked up once")
	for id in ids:
		check_equal(table.asleep[id], 0, "a body in no place is awake")
	var places := PackedInt32Array([0, 1, -1, 2, 7])
	var awake := PackedByteArray([1, 0, 0])
	table.sleep_with_places(ids, 5, places, awake)
	check_equal(table.asleep[ids[0]], 0, "in an awake place: awake")
	check_equal(table.asleep[ids[1]], 1, "in a sleeping one: asleep")
	check_equal(table.asleep[ids[2]], 0, "in none: awake")
	check_equal(table.asleep[ids[3]], 1, "a sleeping bridge: asleep")
	check_equal(table.asleep[ids[4]], 0, "past the places: awake")


## A body at rest is asked where it stands once (`RoomLife._ask_moved`): again as it moves, stops being
## still or the table's dormancy changes (a laying, a restore), and never while none of that happens.
func test_a_body_at_rest_is_asked_once() -> void:
	var table := own(CountingActors.new()) as CountingActors
	var ids := PackedInt32Array()
	for n in 5:
		var id: int = table.open(ActorsScript.TEAM_WORLD, ActorsScript.RAMP_ENEMY)
		table.set_node(id, own(Node2D.new()) as Node2D)
		table.set_still(id, n > 0)
		ids.append(id)
	var life := RoomLife.new()
	life.begin(2, 3, [] as Array[RoomFight])
	var looked := func() -> int:
		table.looked = 0
		life.wake(table, null)
		return table.looked
	check_equal(looked.call(), 5, "every body asked at first")
	check_equal(looked.call(), 1, "the still ones never again while they rest")
	table.places[ids[2]] = Vector2(5.0, 0.0)
	check_equal(looked.call(), 2, "one put elsewhere is asked")
	check_equal(looked.call(), 1, "and rests there")
	table.set_still(ids[3], false)
	check_equal(looked.call(), 2, "one that acts is asked each time")
	table.close(ids[4])
	var other: int = table.open(ActorsScript.TEAM_WORLD, ActorsScript.RAMP_ENEMY)
	table.set_node(other, own(Node2D.new()) as Node2D)
	table.set_still(other, true)
	check_equal(other, ids[4], "a new body under the id of one gone")
	check_equal(looked.call(), 3, "is asked for itself")
	table.set_dormant(ids[1], true)
	check_equal(looked.call(), 4, "a laying: every body in play asked again")


## What a body at rest was found in is dropped by anything that changes where it is found: a move while
## it was not still (back at the same spot after, it is asked), and the grid's places laid again.
func test_a_body_back_where_it_rested_is_found_again() -> void:
	_start(2, [IMP, IMP], [IMP])
	_ticks(30)
	var life: RoomLife = flow.life
	var bounds: Rect2 = projectiles.call(&"bounds")
	var body: Actor = null
	var ids := PackedInt32Array()
	for n in actors.open_ids(ids):
		var one := actors.node_of(ids[n]) as Actor
		if one != null and one.is_still() and one.room >= 0:
			body = one
	check(body != null, "a still body in a room")
	if body == null:
		return
	life.wake(actors, projectiles)
	var stood: Vector2 = body.place()
	var room: int = body.room
	actors.still[body.id] = 0
	body.set_place(bounds.position - Vector2(64.0, 64.0))
	life.wake(actors, projectiles)
	check_equal(body.room, RoomGrid.NO_PLACE, "moved out of every place")
	actors.still[body.id] = 1
	body.set_place(stood)
	life.wake(actors, projectiles)
	check_equal(body.room, room, "back where it rested, in its room again")
	body.room = 55
	life.wake(actors, projectiles)
	check_equal(body.room, 55, "at rest: not asked")
	_grid().places_laid += 1
	life.wake(actors, projectiles)
	check_equal(body.room, room, "the places laid again: asked")


## What `wake` finds passing over the bodies at rest is what it finds asking every one: a biome's bodies,
## a few of them moved, stilled or stirred each round, the laying's counts up here and there.
func test_waking_past_the_bodies_at_rest_finds_the_same() -> void:
	_start(2, [IMP, IMP], [IMP])
	_ticks(30)
	var life: RoomLife = flow.life
	var bounds: Rect2 = projectiles.call(&"bounds")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261224
	var ids := PackedInt32Array()
	var count: int = actors.open_ids(ids)
	var bodies: Array[Actor] = []
	for n in count:
		var body := actors.node_of(ids[n]) as Actor
		if body != null and actors.seat_of(body.id) == ActorsScript.NONE:
			bodies.append(body)
	check(bodies.size() >= 4, "enemies and props in a biome (%d)" % bodies.size())
	var still_kept: PackedByteArray = actors.still.duplicate()
	var kept: Array[Vector2] = []
	for body in bodies:
		kept.append(body.place())
	var counts := PackedInt32Array()
	counts.resize(life.awake.size())
	var passed: int = 0
	for round in 60:
		for body in bodies:
			if rng.randf() < 0.2:
				body.set_place(Vector2(rng.randf_range(bounds.position.x, bounds.end.x), rng.randf_range(bounds.position.y, bounds.end.y)))
			if rng.randf() < 0.2:
				actors.still[body.id] = 1 if rng.randf() < 0.8 else 0
		for place in counts.size():
			counts[place] = PieceLaying.UNLAY_TICKS if rng.randf() < 0.1 else 0
		var seen: Array = []
		for whole in [false, true]:
			if whole:
				life.forget_found()
			var strays: bool = life.wake(actors, projectiles, counts)
			var found: Array[int] = []
			for body in bodies:
				found.append(body.room)
				found.append(actors.asleep[body.id])
			var woken: PackedInt32Array = life.get(&"_woken")
			seen.append([strays, life.awake.duplicate(), woken.slice(0, life.get(&"_woke") as int), found])
			if not whole:
				passed += count - int(life.call(&"_ask_moved", actors, _grid(), count, counts))
		if seen[0] != seen[1]:
			check(false, "round %d: past the bodies at rest %s, asking all %s" % [round, seen[0], seen[1]])
			break
	check(passed >= 60, "bodies at rest were passed over (%d)" % passed)
	for at in bodies.size():
		bodies[at].set_place(kept[at])
	actors.still = still_kept
	_ticks(1)


## The rooms with a flag as a list (`rooms_with`; the map's teleports ask it for every seat each
## tick): every room of a world, past 63 too (open-world OW11b: no 63-room mask).
func test_the_rooms_with_a_flag_are_listed_past_63() -> void:
	var life := RoomLife.new()
	life.begin(130, 130, [] as Array[RoomFight])
	for room: int in [0, 3, 62, 63, 69, 129]:
		life.set_flag(room, RoomLife.CLEARED, true)
	life.set_flag(5, RoomLife.ENTERED, true)
	check_equal(life.rooms_with(RoomLife.CLEARED), PackedInt32Array([0, 3, 62, 63, 69, 129]), "every cleared room, in order")
	check_equal(life.rooms_with(RoomLife.ENTERED), PackedInt32Array([5]), "another flag its own")


## Every open body's place made current in one native call (sim-native SN2, `RoomGrid.find_places`,
## `BodyKernel.places`) gives the rooms and the places of its twin (`RoomLife.gd_find_places`, each
## body's `find_room`): the biome's bodies scattered over its rooms, bridges and the void, a third
## of them on whole cells and the places' edges, every body's `room` and the pass's places alike. A
## body of another manager is left to GDScript, its `room` untouched.
func test_the_native_places_are_the_gdscripts() -> void:
	if not WallSlide.native_on():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	_start(2, [IMP, IMP], [IMP])
	_ticks(30)
	var life: RoomLife = flow.life
	var grid: RoomGrid = _grid()
	var bounds: Rect2 = projectiles.call(&"bounds")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261122
	var ids := PackedInt32Array()
	var count: int = actors.open_ids(ids)
	var bodies: Array[Actor] = []
	for n in count:
		var body := actors.node_of(ids[n]) as Actor
		if body != null:
			bodies.append(body)
	check(bodies.size() >= 6 and grid.places() >= 3, "wizards and enemies in a biome of places (%d bodies, %d places)" % [bodies.size(), grid.places()])
	var native := PackedInt32Array()
	native.resize(count)
	var twin := PackedInt32Array()
	twin.resize(count)
	var placed: Dictionary = {}
	for round in 60:
		for at in bodies.size():
			var point := Vector2(rng.randf_range(bounds.position.x, bounds.end.x), rng.randf_range(bounds.position.y, bounds.end.y))
			if (round + at) % 3 == 0:
				# On whole cells: the places' squares and rectangles' edges met exactly.
				point = (point / 16.0).round() * 16.0
			bodies[at].set_place(point)
		check(grid.find_places(actors.nodes(), ids, count, actors.places, projectiles, native), "the native pass runs")
		var rooms: Array[int] = []
		for body in bodies:
			rooms.append(body.room)
			body.room = 99
		life.gd_find_places(actors, ids, count, twin)
		for n in count:
			if native[n] != twin[n]:
				check(false, "round %d: body %d's place native %d, GDScript %d" % [round, n, native[n], twin[n]])
				return
		for at in bodies.size():
			if rooms[at] != bodies[at].room:
				check(false, "round %d: %s's room native %d, GDScript %d" % [round, bodies[at].name, rooms[at], bodies[at].room])
				return
			placed[bodies[at].room] = true
	check(placed.size() >= 4 and placed.has(RoomGrid.NO_PLACE), "bodies landed in rooms, on bridges and outside every place: %s" % [placed.keys()])
	# Another manager's body: left to GDScript.
	var other := own(preload("res://core/projectiles/projectile_manager.gd").new()) as Node
	var kept: Node = bodies[0].projectiles
	bodies[0].projectiles = other
	bodies[0].room = 77
	check(grid.find_places(actors.nodes(), ids, count, actors.places, projectiles, native), "the native pass runs")
	check_equal(native[ids.find(bodies[0].id)], RoomGrid.ASK_GDSCRIPT, "another manager's body is left to GDScript")
	check_equal(bodies[0].room, 77, "and its room is untouched")
	# Played through `wake` with the module on and off: the same places awake, the same bodies asleep,
	# the same rooms, the other manager's body found by GDScript on both sides.
	for round in 20:
		for at in bodies.size():
			bodies[at].set_place(Vector2(rng.randf_range(bounds.position.x, bounds.end.x), rng.randf_range(bounds.position.y, bounds.end.y)))
		var seen: Array = []
		for on in [true, false]:
			WallSlide.use_native(on)
			for body in bodies:
				body.room = 55
			life.forget_found()
			life.wake(actors, projectiles)
			var rooms: Array[int] = []
			var asleep: Array[int] = []
			for body in bodies:
				rooms.append(body.room)
				asleep.append(actors.asleep[body.id])
			seen.append([life.awake.duplicate(), rooms, asleep])
		WallSlide.use_native(true)
		if seen[0] != seen[1]:
			check(false, "round %d: wake native %s, GDScript %s" % [round, seen[0], seen[1]])
			break
	bodies[0].projectiles = kept
	_ticks(1)


## The second pass of `wake` in native calls (`BodyKernel.wake_bodies`, the run's frame of 2026-12-14)
## wakes the places, lists them in the order it woke them and finds a body that may rest as its twin
## does (`RoomLife._wake_one`), round after round: the bodies scattered, some still, some dying, some
## driven by no seat, the laying's counts up in some places, and a body of another manager handed back
## to GDScript mid-pass.
func test_the_native_wake_is_the_gdscripts() -> void:
	if not WallSlide.native_on():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	_start(2, [IMP, IMP], [IMP])
	_ticks(30)
	var life: RoomLife = flow.life
	var bounds: Rect2 = projectiles.call(&"bounds")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214
	var ids := PackedInt32Array()
	var count: int = actors.open_ids(ids)
	var bodies: Array[Actor] = []
	for n in count:
		var body := actors.node_of(ids[n]) as Actor
		if body != null:
			bodies.append(body)
	var props: int = 0
	for body in bodies:
		if body.own_team() == ActorsScript.TEAM_WORLD:
			props += 1
	check(bodies.size() >= 6 and props >= 1, "wizards, enemies and props in a biome (%d bodies, %d props)" % [bodies.size(), props])
	var other := own(preload("res://core/projectiles/projectile_manager.gd").new()) as Node
	var kept: Node = bodies[0].projectiles
	var still_kept: PackedByteArray = actors.still.duplicate()
	var homes_kept: PackedInt32Array = actors.get(&"_home_seat").duplicate()
	var looks_kept: Array = []
	for body in bodies:
		looks_kept.append([body.place(), body.idle_team, body.home_controller, body.controller])
	var counts := PackedInt32Array()
	counts.resize(life.awake.size())
	var driver := own(ActorController.new()) as ActorController
	driver.team = ActorsScript.TEAM_ENEMIES
	driver.seat = ActorsScript.NONE
	var woke_some: int = 0
	var strayed: int = 0
	for round in 40:
		for at in bodies.size():
			var point := Vector2(rng.randf_range(bounds.position.x, bounds.end.x), rng.randf_range(bounds.position.y, bounds.end.y))
			if rng.randf() < 0.3:
				# Many bodies in one place: only the first that acts wakes it.
				point = bounds.get_center() + Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-40.0, 40.0))
			if round % 2 == 0 and actors.seat_of(bodies[at].id) != ActorsScript.NONE:
				# The wizards out of every place: the enemies and the props alone wake them.
				point = bounds.position - Vector2(64.0, 64.0)
			bodies[at].set_place(point)
			actors.still[bodies[at].id] = 1 if rng.randf() < 0.4 else 0
			bodies[at].set(&"_dying", rng.randf() < 0.15)
			bodies[at].set(&"_leaving", rng.randf() < 0.1)
			if actors.seat_of(bodies[at].id) == ActorsScript.NONE:
				# A body a seat owns but does not drive (a possessed foe's own) never rests.
				var homes: PackedInt32Array = actors.get(&"_home_seat")
				homes[bodies[at].id] = 2 if rng.randf() < 0.2 else ActorsScript.NONE
				actors.set(&"_home_seat", homes)
			if actors.seat_of(bodies[at].id) == ActorsScript.NONE:
				# A prop of no team, one of the enemies by itself, or one an enemy's controller drives.
				var roll: float = rng.randf()
				bodies[at].idle_team = ActorsScript.TEAM_ENEMIES if roll < 0.3 else ActorsScript.TEAM_WORLD
				bodies[at].home_controller = driver if roll >= 0.3 and roll < 0.5 else null
				bodies[at].controller = driver if roll >= 0.3 and roll < 0.5 else null
		for place in counts.size():
			counts[place] = rng.randi_range(PieceLaying.UNLAY_TICKS - 2, PieceLaying.UNLAY_TICKS + 1)
		# Every third round a body of another manager: its place is GDScript's, mid-pass.
		bodies[0].projectiles = other if round % 3 == 0 else kept
		var seen: Array = []
		for on in [true, false]:
			WallSlide.use_native(on)
			for body in bodies:
				body.room = 55
			life.forget_found()
			var strays: bool = life.wake(actors, projectiles, counts)
			var woken: PackedInt32Array = life.get(&"_woken")
			var woke: int = life.get(&"_woke")
			var asleep: Array[int] = []
			var rooms: Array[int] = []
			for body in bodies:
				asleep.append(actors.asleep[body.id])
				rooms.append(body.room)
			seen.append([life.awake.duplicate(), woken.slice(0, woke), strays, asleep, rooms])
		WallSlide.use_native(true)
		if seen[0] != seen[1]:
			check(false, "round %d: wake native %s, GDScript %s" % [round, seen[0], seen[1]])
			break
		woke_some += (seen[0][1] as PackedInt32Array).size()
		strayed += 1 if seen[0][2] else 0
	check(woke_some >= 60 and strayed > 0 and strayed < 40, "places woken (%d) and bodies that may rest found in some rounds (%d of 40)" % [woke_some, strayed])
	for at in bodies.size():
		var body: Actor = bodies[at]
		body.set(&"_dying", false)
		body.set(&"_leaving", false)
		body.set_place(looks_kept[at][0])
		body.idle_team = looks_kept[at][1]
		body.home_controller = looks_kept[at][2]
		body.controller = looks_kept[at][3]
	bodies[0].projectiles = kept
	actors.still = still_kept
	actors.set(&"_home_seat", homes_kept)
	_ticks(1)


## The party's points in one native call (`BodyKernel.party_points`, the run's frame of 2026-12-14) are
## its twin's (`Flow.gd_gather_party`) to the bit, round after round: the bodies' places scattered off
## whole pixels, carried by a turned, scaled and moved world, the bodies' flags, seats, home seats and
## teams changed, so each is counted or left out by each of its rules.
func test_the_native_party_points_are_the_gdscripts() -> void:
	if not WallSlide.native_on():
		check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	_start(2, [IMP, IMP], [IMP])
	_ticks(30)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214
	var ids := PackedInt32Array()
	var count: int = actors.open_ids(ids)
	check(count >= 6, "bodies open (%d)" % count)
	var kept_inv: Transform2D = flow.get(&"_world_inv")
	var kept_places: PackedVector2Array = actors.places.duplicate()
	var kept_flags: PackedByteArray = actors.body_flags.duplicate()
	var kept_seats: PackedInt32Array = actors.get(&"_seat").duplicate()
	var kept_homes: PackedInt32Array = actors.get(&"_home_seat").duplicate()
	var kept_teams: PackedInt32Array = actors.get(&"_team").duplicate()
	var counted: int = 0
	for round in 40:
		flow.set(&"_world_inv", Transform2D(rng.randf_range(-PI, PI), Vector2(rng.randf_range(0.5, 2.0), rng.randf_range(0.5, 2.0)), rng.randf_range(-0.3, 0.3), Vector2(rng.randf_range(-900.0, 900.0), rng.randf_range(-900.0, 900.0))))
		var seats: PackedInt32Array = actors.get(&"_seat")
		var homes: PackedInt32Array = actors.get(&"_home_seat")
		var teams: PackedInt32Array = actors.get(&"_team")
		for n in count:
			var id: int = ids[n]
			actors.places[id] = Vector2(rng.randf_range(-3000.0, 3000.0), rng.randf_range(-3000.0, 3000.0))
			actors.body_flags[id] = (actors.body_flags[id] & ~ActorsScript.FLAG_BODY) | (ActorsScript.FLAG_BODY if rng.randf() < 0.8 else 0)
			seats[id] = rng.randi_range(0, 3) if rng.randf() < 0.2 else ActorsScript.NONE
			homes[id] = rng.randi_range(0, 3) if rng.randf() < 0.2 else ActorsScript.NONE
			teams[id] = rng.randi_range(0, 2)
		actors.set(&"_seat", seats)
		actors.set(&"_home_seat", homes)
		actors.set(&"_team", teams)
		var seen: Array = []
		for on in [true, false]:
			WallSlide.use_native(on)
			var found: int = flow.call(&"_gather_party")
			var points: PackedVector2Array = flow.get(&"_party_points")
			seen.append(points.slice(0, found))
		WallSlide.use_native(true)
		if seen[0] != seen[1]:
			check(false, "round %d: points native %s, GDScript %s" % [round, seen[0], seen[1]])
			break
		counted += (seen[0] as PackedVector2Array).size()
	check(counted > 40 and counted < 40 * count, "some bodies counted, some left out (%d of %d)" % [counted, 40 * count])
	flow.set(&"_world_inv", kept_inv)
	actors.places = kept_places
	actors.body_flags = kept_flags
	actors.set(&"_seat", kept_seats)
	actors.set(&"_home_seat", kept_homes)
	actors.set(&"_team", kept_teams)
	_ticks(1)
