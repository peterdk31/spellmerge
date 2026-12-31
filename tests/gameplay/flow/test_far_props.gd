extends "res://tests/support/suite.gd"
## The far props with no actor id (`FarProps`, docs/milestones/prop-ids.md, D), on the real autoloads:
## - a world run with three places starts with every plain prop of the rooms not laid without an id, the
##   same ids and births on two runs;
## - a room come to has every prop its layout says, where and as it says, with the birth it had (so what it
##   drops), and one left again gives the ids back: the world's state is as it was;
## - a prop hit, wet, moved, in another state or awaited by a call keeps its id, and comes back as it was;
## - a few take or give an id a tick, all at once where a body is near; a table nearly full leaves the rest out;
## - a snapshot brings them back, over the same world and over another, also between two turns, and a rejoin in a world
##   of three places plays on as the host does.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")
const DT: float = 1.0 / 60.0
const SEED: int = 3
## The room props are put in a bad way in, and how many plain props it has at least.
const PROPS: int = 6
const FOE: StringName = &"ember_imp"

var flow: FlowScript
var tick: TickScript
var actors: ActorsScript
var combat: CombatScript
var input: Node
var walk: WorldWalk


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	actors = root.get_node("Actors") as ActorsScript
	combat = root.get_node("Combat") as CombatScript
	input = root.get_node("PlayerInput")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	input.add_virtual_device(0)


func after_each() -> void:
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _start(places: int = 1, seed_value: int = SEED) -> void:
	walk = WorldWalk.new(root)
	check(walk.begin(seed_value, places), "the world starts")


## The plain props of room `room`, by slot: every placement that may go without an id.
func _slots_of(room: int) -> Array[int]:
	var out: Array[int] = []
	var places: RoomPlaces = flow.biome.room_places(room)
	for number in places.placed.size():
		if FarProps.may_keep(places, number):
			out.append(flow.contents.starts[room] + number)
	return out


## The first room not laid with PROPS plain props or more, or -1.
func _far_room() -> int:
	for room in walk.map.rooms():
		if not flow.biome.is_laid(room) and _slots_of(room).size() >= PROPS:
			return room
	check(false, "a room not laid with %d props" % PROPS)
	return -1


func _hashes() -> Dictionary:
	return SimHash.areas(tick.state_areas(), StateWalk.new())


func _set_laid(room: int, on: bool) -> void:
	flow.laying.out_ticks[room] = 0 if on else PieceLaying.UNLAY_TICKS
	flow._lay_pieces()


## The far props' turns until none is left (but those out for want of an id: `short`).
func _settle() -> void:
	var turns: int = 0
	while (flow.far_props.waits or not flow.far_props.due.is_empty()) and turns < 1000:
		flow._lay_far_props()
		turns += 1
	check(turns < 1000, "the turns end")


func _lay(room: int, on: bool) -> void:
	_set_laid(room, on)
	_settle()


## What is wrong with who holds an id: every plain prop of a room not laid none, every other one its own.
func _wrong() -> PackedStringArray:
	var wrong := PackedStringArray()
	for room in walk.map.rooms():
		for slot: int in _slots_of(room):
			var aside: bool = flow.far_props.slots.has(slot)
			var body := flow.contents.bodies[slot] as Actor
			if aside != (not flow.biome.is_laid(room)) or aside == (body != null):
				wrong.append("room %d slot %d: aside %s, laid %s, body %s" % [room, slot, aside, flow.biome.is_laid(room), body])
			elif aside and (flow.far_props.body_of(slot).id != ActorsScript.NONE or flow.far_props.body_of(slot).is_inside_tree()):
				wrong.append("room %d slot %d: holds an id or stands in the tree" % [room, slot])
			elif not aside and (not actors.is_open(body.id) or actors.is_dormant(body.id) or not body.is_inside_tree()):
				wrong.append("room %d slot %d: not in play" % [room, slot])
	return wrong


## Every open id with its birth, and the props with none with theirs.
func _ids() -> Array:
	var out: Array = []
	for id in ActorsScript.ACTORS:
		if actors.is_open(id):
			out.append([id, actors.birth_of(id)])
	return out + [flow.far_props.slots.duplicate(), flow.far_props.births.duplicate()]


func test_a_run_starts_with_ids_only_for_what_is_near() -> void:
	_start(3)
	check_equal(_wrong(), PackedStringArray(), "a prop holds an id where its room is laid")
	check(flow.far_props.slots.size() > actors.open_count(), "most hold none: %d, %d ids open" % [flow.far_props.slots.size(), actors.open_count()])
	var births: Dictionary = {}
	for entry: Variant in _ids():
		if entry is Array:
			births[entry[1]] = true
	for birth: int in flow.far_props.births:
		births[birth] = true
	check_equal(births.size(), actors.open_count() + flow.far_props.slots.size(), "a birth each, none shared")
	check(not births.has(0), "none without")
	var first: Array = _ids()
	var state: int = walk.state_hash()
	flow.stop_run()
	await process_frame
	_start(3)
	check_equal(_ids(), first, "the same ids and births again")
	check_equal(walk.state_hash(), state, "the same state again")


func test_a_room_come_to_and_left_is_as_it_was() -> void:
	_start()
	var room: int = _far_room()
	var before: Dictionary = _hashes()
	var births: Dictionary = {}
	for row in flow.far_props.slots.size():
		births[flow.far_props.slots[row]] = flow.far_props.births[row]
	for time in 2:
		_lay(room, true)
		check_equal(_wrong(), PackedStringArray(), "laid: its props hold ids and are in play")
		var places: RoomPlaces = flow.biome.room_places(room)
		var last: int = -1
		for slot: int in _slots_of(room):
			var number: int = slot - flow.contents.starts[room]
			var body := flow.contents.bodies[slot] as Actor
			check(body.prop == places.placed[number] and body.local_place() == places.placed_at[number], "slot %d: what its layout says, where it says" % slot)
			check_equal(body.room, room, "slot %d: in its room" % slot)
			check_equal(actors.birth_of(body.id), births[slot], "slot %d: the birth it had, so what it drops" % slot)
			check(body.id > last, "slot %d: ids in the order of the slots" % slot)
			last = body.id
		_lay(room, false)
		check_equal(_wrong(), PackedStringArray(), "left: they hold none")
		var after: Dictionary = _hashes()
		if time == 0:
			# A closed id leaves its row in Combat as it was last (any body's does), written over as it opens.
			before.erase("Combat")
			var others: Dictionary = after.duplicate()
			others.erase("Combat")
			check_equal(others, before, "every area as it was")
			before = after
		check_equal(after, before, "visit %d: every area as after the first" % time)


## What a prop drops is rolled by its birth: another id each time a player comes by changes nothing.
func test_what_a_prop_drops_does_not_hang_on_its_id() -> void:
	_start()
	var rewards: Node = root.get_node("Rewards")
	var room: int = _far_room()
	var ids: Array = [[], []]
	var keys: Array = [[], []]
	var others: Array[int] = []
	for time in 2:
		if time == 1:
			for _n in 3:
				others.append(actors.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY))
		_lay(room, true)
		for slot: int in _slots_of(room):
			var body := flow.contents.bodies[slot] as Actor
			ids[time].append(body.id)
			keys[time].append(rewards.call(&"_key_of", body))
		_lay(room, false)
	for id: int in others:
		actors.close(id)
	check(ids[0] != ids[1], "other ids the second time")
	check_equal(keys[1], keys[0], "the same rolls")
	check(not keys[0].has(0), "each has a key")


func test_a_prop_in_any_doubt_keeps_its_id() -> void:
	_start()
	var room: int = _far_room()
	_lay(room, true)
	var hit: Actor = null
	var bodies: Array[Actor] = []
	for slot: int in _slots_of(room):
		var body := flow.contents.bodies[slot] as Actor
		if hit == null and body.health != null and not body.health.invincible and body.health.max_health > 1.0:
			hit = body
		else:
			bodies.append(body)
	var touched: Array[Actor] = []
	if hit != null:
		combat.hit(0, hit, 1.0)
		check(hit.health.health < hit.health.max_health, "hit")
		touched.append(hit)
	combat._status_left[bodies[0].id * CombatScript.STATUS_COUNT] = 5.0
	touched.append(bodies[0])
	bodies[1].set_local_place(bodies[1].local_place() + Vector2(1.0, 0.0))
	touched.append(bodies[1])
	bodies[2].state_triggers.clock = 0.5
	touched.append(bodies[2])
	bodies[3].aim = Vector2.UP
	touched.append(bodies[3])
	var keys: Array = []
	for body in touched:
		keys.append([body.id, body.key(), body.local_place(), body.aim, body.health.health if body.health != null else -1.0, combat._status_left[body.id * CombatScript.STATUS_COUNT], body.state_triggers.state, body.state_triggers.clock])
	_lay(room, false)
	for body in touched:
		check(actors.is_dormant(body.id), "%s keeps its id, dormant" % body.name)
		check(flow.contents.bodies.has(body), "and its slot")
	check(actors.is_open(bodies[4].id) == false or bodies[4].id == ActorsScript.NONE, "one beside them, untouched, gave its own back")
	_lay(room, true)
	for at in touched.size():
		var body: Actor = touched[at]
		check_equal([body.id, body.key(), body.local_place(), body.aim, body.health.health if body.health != null else -1.0, combat._status_left[body.id * CombatScript.STATUS_COUNT], body.state_triggers.state, body.state_triggers.clock], keys[at], "%s back as it was" % body.name)


func test_a_flat_prop_and_one_a_list_names_keep_their_ids() -> void:
	_start()
	var room: int = _far_room()
	_lay(room, true)
	var flat: Actor = null
	var named: Actor = null
	for slot: int in _slots_of(room):
		var body := flow.contents.bodies[slot] as Actor
		if flat == null and body.prop.states != null and body.prop.states.list.size() > 1:
			flat = body
		elif named == null:
			named = body
	check(flat != null and named != null, "a prop with two states and another")
	if flat == null or named == null:
		return
	flat.state_triggers.state = 1
	flow.regrowth.actors.append(named.id)
	_set_laid(room, false)
	while flow.far_props.is_busy():
		flow._lay_far_props()
	check(actors.is_dormant(flat.id), "one in another state keeps its id")
	check_equal(flat.state_triggers.state, 1, "and its state")
	check(actors.is_dormant(named.id), "one that is to rise again keeps its id")
	flow.regrowth.actors.clear()


func test_a_few_a_tick_and_all_where_somebody_is_near() -> void:
	_start()
	var room: int = _far_room()
	var many: int = _slots_of(room).size()
	var before: int = actors.open_count()
	_set_laid(room, true)
	check_equal(actors.open_count(), before, "laid with nobody near: none on the laying itself")
	check(flow.far_props.waits, "they wait")
	flow._lay_far_props()
	check_equal(actors.open_count(), before + mini(FarProps.MOST_A_TICK, many), "a few at the next tick")
	_settle()
	check_equal(actors.open_count(), before + many, "all of them in the end")
	_set_laid(room, false)
	check_equal(actors.dormant_count() >= many, true, "left: at rest first, with their ids")
	flow._lay_far_props()
	check_equal(actors.open_count(), before + many - mini(FarProps.MOST_A_TICK, many), "a few give theirs back a tick")
	_settle()
	check_equal(actors.open_count(), before, "all in the end")
	# A laying under a wizard that is there takes them all at once.
	(flow.get_wizard(0) as Actor).set_local_place(flow.biome.room_rect(room).get_center())
	_set_laid(room, true)
	check_equal(_slots_of(room).any(func(slot: int) -> bool: return flow.contents.bodies[slot] == null), false, "a body near: every prop at once")


func test_a_move_waits_for_the_props_where_it_goes_alone() -> void:
	_start()
	var room: int = _far_room()
	var at: Vector2 = flow.biome.room_rect(room).get_center()
	var here: Vector2 = (flow.get_wizard(0) as Actor).local_place()
	flow.laying.want_near(PackedVector2Array([at]))
	flow._lay_pieces()
	check(flow.far_props.waits, "laid, its props still to come")
	check(flow._ready_to_move(here), "a move elsewhere goes")
	check(flow.far_props.waits, "and brings none of them early")
	check(not flow._ready_to_move(at), "a move there waits")
	check(flow._ready_to_move(at), "and goes once they stand")
	check_equal(_slots_of(room).any(func(slot: int) -> bool: return flow.contents.bodies[slot] == null), false, "all of the room's")


func test_laid_again_before_its_turn_a_prop_keeps_its_id() -> void:
	_start()
	var room: int = _far_room()
	_lay(room, true)
	var ids: Array = _ids()
	_set_laid(room, false)
	_set_laid(room, true)
	_settle()
	check_equal(_ids(), ids, "every id as it was")
	check_equal(_wrong(), PackedStringArray(), "all in play")


func test_the_last_ids_are_left_for_foes_and_the_rest_come_in_when_there_is_room() -> void:
	_start()
	var room: int = _far_room()
	var held := PackedInt32Array()
	while actors.open_count() < ActorsScript.ACTORS - FarProps.SPARE - 2:
		held.append(actors.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY))
	_lay(room, true)
	check_equal(actors.open_count(), ActorsScript.ACTORS - FarProps.SPARE, "two came in, and none took an id kept for foes")
	check(not flow.far_props.waits and flow.far_props.short, "no move is held up for the rest")
	# Somebody comes near: a few more ids are theirs, never the last.
	(flow.get_wizard(0) as Actor).set_local_place(flow.biome.room_rect(room).get_center())
	flow._lay_far_props()
	check(actors.open_count() > ActorsScript.ACTORS - FarProps.SPARE, "more come in for who is near")
	check(actors.open_count() <= ActorsScript.ACTORS - FarProps.SPARE_NEAR, "but the last ids stay free")
	for id in held:
		actors.close(id)
	# Within the ticks after, with no piece laid or freed.
	for _at in 60:
		flow._lay_far_props()
	check(not flow.far_props.short, "none is short of an id")
	check_equal(_wrong(), PackedStringArray(), "with room again the rest stand")


func test_the_end_of_the_run_frees_them() -> void:
	_start()
	var kept: Array[Actor] = []
	for slot: int in flow.far_props.slots:
		kept.append(flow.far_props.body_of(slot))
	check(not kept.is_empty(), "props with no id")
	flow.stop_run()
	check_equal(kept.filter(func(body: Variant) -> bool: return is_instance_valid(body)).size(), 0, "all freed")
	check_equal(flow.far_props.slots.size(), 0, "none listed")


func test_a_snapshot_brings_them_back() -> void:
	_start()
	var room: int = _far_room()
	_set_laid(room, true)
	flow._lay_far_props()
	var hashes: Dictionary = SimHash.areas(tick.state_areas(), StateWalk.new())
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken midway through a room's props")
	var snapshot_slots: Array = Array(flow.far_props.slots).filter(func(slot: int) -> bool: return flow.contents.room_of(slot) != room)
	_settle()
	var body := flow.contents.bodies[_slots_of(room)[0]] as Actor
	body.set_local_place(body.local_place() + Vector2(3.0, 0.0))
	# One kept throughout: its node is not made again over the same world.
	var kept_slot: int = snapshot_slots[0]
	var node: Actor = flow.far_props.body_of(kept_slot)
	check(node != null, "a prop with no id all the while")
	for time: String in ["over the same world", "over another"]:
		if time == "over another":
			flow.stop_run()
			await process_frame
			_start(2, SEED + 1)
		check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "%s: restored" % time)
		check_equal(SimHash.areas(tick.state_areas(), StateWalk.new()), hashes, "%s: every area hashes as it did" % time)
		check(flow.far_props.waits, "%s: the rest still wait" % time)
		check_equal(flow.far_props.body_of(kept_slot) == node, time == "over the same world", "%s: the node kept, or a new one" % time)
		for slot: int in flow.far_props.slots:
			var kept: Actor = flow.far_props.body_of(slot)
			var number: int = slot - flow.contents.starts[flow.contents.room_of(slot)]
			if kept == null or kept.prop != flow.biome.room_places(flow.contents.room_of(slot)).placed[number]:
				check(false, "%s: slot %d has its prop" % [time, slot])


## A snapshot taken between two turns, props due to give their ids back and others waiting to take one, plays
## on over another world as the machine that took it: the whole walk after a restore against the lists.
func test_a_joiner_between_two_turns_plays_on_the_same() -> void:
	_start(2)
	var left: int = _far_room()
	_lay(left, true)
	var came: int = -1
	for room in range(left + 1, walk.map.rooms()):
		if came < 0 and not flow.biome.is_laid(room) and _slots_of(room).size() >= PROPS + 2:
			came = room
	check(came >= 0, "another room not laid")
	if came < 0:
		return
	flow.laying.out_ticks[left] = PieceLaying.UNLAY_TICKS
	_set_laid(came, true)
	flow._lay_far_props()
	check(not flow.far_props.due.is_empty() and flow.far_props.waits, "some are due, others wait")
	var snapshot := Snapshot.take(tick.state_areas(), root)
	var host: Array = _play_on()
	flow.stop_run()
	await process_frame
	_start(1, SEED + 1)
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "the joiner restored")
	check(not flow.far_props.due.is_empty() and flow.far_props.waits, "in the middle of the turns")
	var joiner: Array = _play_on()
	for at in host.size():
		check_equal(joiner[at], host[at], "tick %d: the host's ids, births and state" % at)
		if joiner[at] != host[at]:
			break


## Ticks until the turns are over and the far room come to is freed again: each one's ids and state.
func _play_on() -> Array:
	var out: Array = []
	for _at in PieceLaying.UNLAY_TICKS + 60:
		tick.run(DT)
		out.append([hash(_ids()), walk.state_hash() if out.size() % 10 == 0 else 0])
	check(not flow.far_props.is_busy(), "the turns are over")
	return out


## A machine that joins a world of three places plays on as the host: its props with no id are its own nodes.
func test_a_rejoin_in_a_world_of_three_places_plays_on_the_same() -> void:
	walk = WorldWalk.new(root)
	check(walk.start(0, 3), "the world of three places starts")
	for at in 60:
		walk.play(at)
	var snapshot := Snapshot.take(tick.state_areas(), root)
	check_equal(snapshot.problems, PackedStringArray(), "taken")
	var given: int = flow.far_props.slots.size()
	var ends: Array[int] = [220, 380]
	var host: Array = []
	var changed: bool = false
	var at: int = 60
	for end in ends:
		while at < end:
			walk.play(at)
			changed = changed or flow.far_props.slots.size() != given
			at += 1
		host.append([walk.state_hash(), _ids()])
	check(changed, "ids were given back or taken on the way")
	flow.stop_run()
	await process_frame
	# The joiner's own world, of another seed and size.
	var places: PackedVector2Array = walk.places
	_start(1, SEED)
	walk.places = places
	check_equal(snapshot.restore(tick.state_areas(), root), PackedStringArray(), "the joiner restored")
	at = 60
	for i in ends.size():
		while at < ends[i]:
			walk.play(at)
			at += 1
		check_equal(_ids(), host[i][1], "at tick %d: the host's ids and births" % ends[i])
		check_equal(walk.state_hash(), host[i][0], "at tick %d: the host's state" % ends[i])


## A foe called while the table is full waits until an id is free. Stood without one, nobody could hurt it
## and its room would never clear.
func test_with_the_table_full_a_rooms_foes_wait_for_an_id() -> void:
	_start()
	var room: int = 0
	while flow.biome.room_places(room).enemy_spawns.is_empty():
		room += 1
	_lay(room, true)
	var held := PackedInt32Array()
	while actors.open_count() < ActorsScript.ACTORS:
		held.append(actors.open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY))
	var queue: RoomSpawning = flow.life.fights[room].queue
	queue.begin([FOE] as Array[StringName], PackedInt32Array([1]), 0, 0, 0.0)
	flow._call_room_spawning(room, DT)
	check_equal(flow._enemies.size(), 0, "none stands")
	check_equal(queue.left(), 1, "it waits its turn")
	for id in held:
		actors.close(id)
	flow._call_room_spawning(room, DT)
	check(queue.is_done(), "called as soon as an id is free")
	check_equal(flow._enemies.size(), 1, "it stands")
	check((flow._enemies[0] as Actor).id != ActorsScript.NONE, "with an id")
