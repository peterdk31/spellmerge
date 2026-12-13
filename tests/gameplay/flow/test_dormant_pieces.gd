extends "res://tests/support/suite.gd"
## Dormant pieces (gameplay/flow/README.md, "Dormant pieces"), on the real autoloads: a piece not laid
## holds its bodies dormant, out of the tree and out of every loop over the bodies in play
## (`Actors.open_ids`), their ids, nodes and state kept, and back in play, as they were, when the piece
## is laid again:
## - after a crypt biome's start every body of a piece not laid is dormant and out of the tree, every
##   one of a laid piece in play; the bodies in play are only the laid pieces' (the per-frame walks);
## - laying a piece again brings back the same bodies (ids, nodes, parents), and the world's state hash
##   is as it was after it is laid, freed and laid again;
## - a body put into a piece not laid (made there, or put there) rests at the tick's boundary;
## - a snapshot taken with bodies dormant comes back with the same ones dormant, freed and laid since;
## - the run's end frees every dormant body with its world, its id closed.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const DT: float = 1.0 / 60.0
const SEED: int = 3

var flow: FlowScript
var tick: TickScript
var actors: ActorsScript
var input: Node
var registry: Node
var _ids := PackedInt32Array()


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	actors = root.get_node("Actors") as ActorsScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


## A crypt map of seed SEED, seat 0 in its start room, no fights.
func _start_crypt() -> BiomeMap:
	var crypt := registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition
	var map: BiomeMap = BiomeGenerator.generate(crypt, registry.call(&"run_content"), registry.call(&"run_shapes", crypt), Sim.seeded(SEED), 1)
	input.add_virtual_device(0)
	var fights: Array[RoomFight] = []
	for room in map.rooms():
		fights.append(RoomFight.new())
	check(flow.start_biome(0, map, fights), "the crypt's biome starts")
	tick.run(DT)
	return map


func _hash() -> int:
	var walk := StateWalk.new()
	walk.with_paths = false
	return SimHash.whole(SimHash.areas(tick.state_areas(), walk))


## Every open body as [id, node, piece] (all of them, dormant too).
func _bodies() -> Array:
	var out: Array = []
	var count: int = actors.all_ids(_ids)
	for n in count:
		var body := actors.node_of(_ids[n]) as Actor
		if body != null:
			out.append([_ids[n], body, body.room])
	return out


## Every body's dormancy checked against the pieces laid: what is wrong, as text (empty: all right).
func _misplaced() -> PackedStringArray:
	var wrong := PackedStringArray()
	for entry: Array in _bodies():
		var id: int = entry[0]
		var body: Actor = entry[1]
		var piece: int = entry[2]
		var unlaid: bool = piece >= 0 and piece < flow.laying.pieces() and not flow.biome.is_laid(piece)
		if actors.is_dormant(id) != unlaid:
			wrong.append("actor %d (%s) in piece %d: dormant %s, laid %s" % [id, body.name, piece, actors.is_dormant(id), not unlaid])
		if body.is_inside_tree() == actors.is_dormant(id):
			wrong.append("actor %d (%s): in the tree %s, dormant %s" % [id, body.name, body.is_inside_tree(), actors.is_dormant(id)])
	return wrong


## The ids in play (`open_ids`), as an array.
func _in_play() -> Array[int]:
	var out: Array[int] = []
	var count: int = actors.open_ids(_ids)
	for n in count:
		out.append(_ids[n])
	return out


## Piece `piece`'s count set so it is laid (`on`) or freed, and the world laid as the boundary lays.
func _set_laid(piece: int, on: bool) -> void:
	flow.laying.out_ticks[piece] = 0 if on else PieceLaying.UNLAY_TICKS
	if not on:
		for bridge in flow.biome.map.bridges():
			if flow.biome.map.end_room(bridge, 0) == piece or flow.biome.map.end_room(bridge, 1) == piece:
				flow.laying.out_ticks[flow.biome.map.rooms() + bridge] = PieceLaying.UNLAY_TICKS
	flow._lay_pieces()


## A room not laid holding a body, or -1.
func _unlaid_room_with_bodies(map: BiomeMap) -> int:
	for room in map.rooms():
		if flow.biome.is_laid(room):
			continue
		for entry: Array in _bodies():
			if entry[2] == room:
				return room
	return -1


func test_a_piece_not_laid_holds_its_bodies_dormant_and_out_of_play() -> void:
	var map: BiomeMap = _start_crypt()
	check_equal(_misplaced(), PackedStringArray(), "every body of a piece not laid dormant and out of the tree, every other in play")
	check(actors.dormant_count() > 0, "the far rooms' bodies are dormant (%d)" % actors.dormant_count())
	check(_unlaid_room_with_bodies(map) >= 0, "a room not laid holds bodies")
	var in_play: Array[int] = _in_play()
	for entry: Array in _bodies():
		check_equal(in_play.has(entry[0]), not actors.is_dormant(entry[0]), "actor %d walked by the loops over the bodies in play only while not dormant" % entry[0])
		if actors.is_dormant(entry[0]):
			check(actors.is_open(entry[0]), "a dormant id stays open (actor %d): every area's rows by it kept" % entry[0])
			check(not actors.view.is_open(entry[0]) and actors.view.node_of(entry[0]) == null, "the views see no dormant body (actor %d)" % entry[0])
	check_equal(actors.view.open_ids(_ids), in_play.size(), "the views walk the bodies in play alone")
	for _i in 30:
		tick.run(DT)
	check_equal(_misplaced(), PackedStringArray(), "the same after the ticks")


func test_laid_again_its_bodies_come_back_as_they_were() -> void:
	var map: BiomeMap = _start_crypt()
	var room: int = _unlaid_room_with_bodies(map)
	check(room >= 0, "a room not laid holds bodies")
	if room < 0:
		return
	var before: int = _hash()
	var held: Array = []
	for entry: Array in _bodies():
		if entry[2] == room:
			held.append([entry[0], entry[1], (entry[1] as Actor).rest_parent(), (entry[1] as Actor).place()])
	var counts: PackedInt32Array = flow.laying.out_ticks.duplicate()
	_set_laid(room, true)
	check_equal(_misplaced(), PackedStringArray(), "laid: its bodies in play")
	for entry: Array in held:
		var body: Actor = entry[1]
		check(actors.node_of(entry[0]) == body, "actor %d keeps its id and its node" % entry[0])
		check(body.is_inside_tree() and body.get_parent() == entry[2], "actor %d back under its parent" % entry[0])
		check(not actors.is_dormant(entry[0]) and _in_play().has(entry[0]), "actor %d in play" % entry[0])
		check_equal(body.place(), entry[3], "actor %d where it was" % entry[0])
	flow.laying.out_ticks = counts.duplicate()
	flow._lay_pieces()
	check_equal(_misplaced(), PackedStringArray(), "freed again: dormant again")
	check_equal(_hash(), before, "laid, freed and laid again: the world's state as it was")


func test_a_body_put_into_a_piece_not_laid_rests_at_the_boundary() -> void:
	var map: BiomeMap = _start_crypt()
	var room: int = -1
	for at in map.rooms():
		if not flow.biome.is_laid(at):
			room = at
			break
	var moved: Actor = null
	for entry: Array in _bodies():
		var body: Actor = entry[1]
		if not actors.is_dormant(entry[0]) and RoomLife.may_rest(body, actors) and entry[2] >= 0:
			moved = body
			break
	check(room >= 0 and moved != null, "a room not laid, and a body in play no seat drives")
	if room < 0 or moved == null:
		return
	moved.set_place(flow.biome.room_rect(room).get_center())
	tick.run(DT)
	check_equal(moved.room, room, "its place is the room not laid")
	check(actors.is_dormant(moved.id) and not moved.is_inside_tree(), "it rests at the tick's boundary")
	check_equal(_misplaced(), PackedStringArray(), "every body where its piece says")


func test_a_snapshot_with_dormant_bodies_comes_back_with_them() -> void:
	var map: BiomeMap = _start_crypt()
	var room: int = _unlaid_room_with_bodies(map)
	check(room >= 0, "a room not laid holds bodies")
	if room < 0:
		return
	var areas: Dictionary = tick.state_areas()
	var hashes: Dictionary = SimHash.areas(areas, StateWalk.new())
	var dormant: int = actors.dormant_count()
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "taken with bodies dormant")
	_set_laid(room, true)
	check(actors.dormant_count() < dormant, "laid since: fewer dormant")
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "restored")
	check_equal(actors.dormant_count(), dormant, "the same bodies dormant again")
	check_equal(_misplaced(), PackedStringArray(), "each rests or plays as its piece says")
	check_equal(SimHash.areas(tick.state_areas(), StateWalk.new()), hashes, "every area hashes as it did")
	for _i in 10:
		tick.run(DT)
	check_equal(_misplaced(), PackedStringArray(), "and plays on so")


func test_the_run_ending_frees_every_dormant_body() -> void:
	_start_crypt()
	var rested: Array[Actor] = []
	for entry: Array in _bodies():
		if actors.is_dormant(entry[0]):
			rested.append(entry[1])
	check(not rested.is_empty(), "bodies dormant")
	flow.stop_run()
	await process_frame
	check_equal(actors.open_count(), 0, "every id closed, the dormant ones' too")
	var left: int = 0
	for body in rested:
		if is_instance_valid(body):
			left += 1
	check_equal(left, 0, "every dormant body freed with its world")


## The first dormant body, or null.
func _a_dormant_body() -> Actor:
	for entry: Array in _bodies():
		if actors.is_dormant(entry[0]):
			return entry[1]
	return null


func test_a_dormant_body_that_dies_closes_its_id() -> void:
	_start_crypt()
	var body: Actor = _a_dormant_body()
	check(body != null, "a body dormant")
	if body == null:
		return
	var id: int = body.id
	var open: int = actors.open_count()
	body.die(-1)
	tick.run(DT)
	await process_frame
	check(not actors.is_open(id) or actors.node_of(id) != body, "its id closed")
	check_equal(actors.open_count(), open - 1, "one id fewer open")
	check(not is_instance_valid(body), "its node freed")


func test_a_dormant_body_leaving_play_closes_its_id() -> void:
	_start_crypt()
	var body: Actor = _a_dormant_body()
	check(body != null, "a body dormant")
	if body == null:
		return
	var id: int = body.id
	body.leave_play()
	check(not actors.is_open(id), "its id closed as it leaves play")
	check(body.get_parent() == null and not body.is_resting(), "out of the tree, resting no more")
	body.free()


func test_resting_and_waking_tell_no_boss_events() -> void:
	_start_crypt()
	var told: Array[int] = []
	var events: EventBus = EventBus.of(root)
	var on_shown: Callable = func(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null, _e: Variant = null) -> void: told.append(1)
	var on_hidden: Callable = func(_a: Variant = null) -> void: told.append(2)
	events.boss_shown.connect(on_shown)
	events.boss_hidden.connect(on_hidden)
	var body: Actor = null
	for entry: Array in _bodies():
		if not actors.is_dormant(entry[0]) and RoomLife.may_rest(entry[1], actors):
			body = entry[1]
			break
	check(body != null, "a body in play that may rest")
	if body != null:
		var presence := BossPresence.new()
		body.add_child(presence)
		presence.setup(body)
		presence.show_boss()
		var shown_at: int = told.size()
		actors.set_dormant(body.id, true)
		body.rest()
		actors.set_dormant(body.id, false)
		body.unrest()
		check_equal(told.size(), shown_at, "nothing told as it rests and comes back")
		check(presence.is_shown(), "still shown")
		check(body.is_inside_tree() and not body.is_resting(), "back in the tree, resting no more")
	events.boss_shown.disconnect(on_shown)
	events.boss_hidden.disconnect(on_hidden)
